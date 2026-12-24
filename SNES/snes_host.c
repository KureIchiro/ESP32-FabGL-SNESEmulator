/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_host.c: drawing on both cores and the way of the sound (see snes_host.h)
 * ============================================================================ */
#include "snes_host.h"
#if SN_ESP32
#pragma GCC optimize("O3")
#endif

static SnLine *ring;
static SnDraw *ctx[2];
static uint8_t **vrows;
static uint8_t other;
static SN_DRAM volatile uint32_t queued, next;
static SN_DRAM volatile uint32_t busyline;
static SN_DRAM volatile uint8_t busy;

SN_DRAM volatile uint8_t sn_rows_shown = SN_ROWS;
static SN_IRAM void draw(SnDraw *d, const SnLine *r)
{
  const int y = r->line - 1 - ((r->setini & 4) ? 7 : 0);
  if ((unsigned)y < sn_rows_shown) sn_draw_render(d, r, vrows[y], y);
}

SN_INLINE int take(uint32_t *line, int me)
{
  for (;;) {
    const uint32_t c = next;
    if (c == queued) return 0;
    if (!me) { busyline = c; busy = 1; }
    if (__sync_bool_compare_and_swap(&next, c, c + 1)) { *line = c; return 1; }
    if (!me) busy = 0;
  }
}

SN_IRAM int sn_host_service(void)
{
  uint32_t c;
  if (!take(&c, 0)) return 0;
  draw(ctx[0], &ring[c % SN_RENDER_RING]);
  busy = 0;
  return 1;
}

static SN_IRAM int help(void)
{
#if SN_RENDER_SHARE
  uint32_t c;
  if (!take(&c, 1)) return 0;
  draw(ctx[1], &ring[c % SN_RENDER_RING]);
  return 1;
#else
  return 0;
#endif
}

SN_IRAM void sn_host_finish(void)
{
  if (!other) return;
  for (;;) {
    if (help()) continue;
    if (next == queued && !busy) break;
  }
  sn_draw_busy = 0;
}

SN_INLINE int room(uint32_t q)
{
  uint32_t oldest = next;
  if (busy) { const uint32_t b = busyline; if ((int32_t)(b - oldest) < 0) oldest = b; }
  return q - oldest < SN_RENDER_RING;
}

SN_IRAM void sn_line_out(void)
{
  if (sn_ppu.oamdirty) { sn_host_finish(); sn_draw_objs(); }
  if (!other) { draw(ctx[0], &sn_ppu.r); return; }
  const uint32_t q = queued;
  if (!room(q)) while (!room(q + 7)) help();
  ring[q % SN_RENDER_RING] = sn_ppu.r;
  queued = q + 1;
  sn_draw_busy = 1;
}

SN_IRAM void sn_draw_wait(void) { sn_host_finish(); }

void sn_draw_frame(void)
{
  sn_host_finish();
  sn_draw_sync(ctx[0], sn_cgq_n);
#if SN_RENDER_SHARE
  if (other) sn_draw_sync(ctx[1], sn_cgq_n);
#endif
}

#define LEVEL 400
static int16_t *snd;
static SN_DRAM volatile uint32_t s_in, s_out;
static SN_DRAM volatile int32_t want, done;
static SN_DRAM volatile uint8_t on;
static SN_DRAM int32_t gain = SN_GAIN;
static SN_DRAM int32_t avg;

static SN_IRAM void audio(const int16_t *lr, int n)
{
  uint32_t w = s_in;
  for (int i = 0; i < n; i++, lr += 2) snd[w++ % SN_SOUND_RING] = (int16_t)((lr[0] + lr[1]) >> 1);
  if (w - s_out <= SN_SOUND_RING - 2) s_in = w;
}

int sn_host_level(void) { return (int)(s_in - s_out); }

void sn_host_tick(void)
{
  static int32_t rest;
  if (!on) { avg = LEVEL << 8; rest = 0; return; }
  avg += (sn_host_level() * 256 - avg) >> 4;
  rest += (avg - (LEVEL << 8)) >> 6;
  const int32_t k = rest >> 8, open = want - done;
  rest &= 255;
  if (open + k <= 8 && open + k >= -8) want += k;
}

SN_IRAM int sn_host_sample(void)
{
  static SN_DRAM int32_t last, err, at, dir;
  const uint32_t r = s_out, n = s_in - r;
  int32_t s;
  if (!on && n >= LEVEL + 100) on = 1;
  if (!on || n < 3) {
    on = 0; at = 0;
    s = last = last - (last + (last < 0 ? 255 : 0)) / 256 - (last > 0) + (last < 0);
  } else {
    s = snd[r % SN_SOUND_RING];
    if (!at && want != done) { dir = want - done > 0 ? 1 : -1; at = 1; }
    if (at) {
      s += (snd[(r + (uint32_t)dir) % SN_SOUND_RING] - s) * at >> 6;
      if (++at == 64) { at = 0; done += dir; s_out = r + 1 + (uint32_t)dir; } else s_out = r + 1;
    } else s_out = r + 1;
    last = s;
  }
  int32_t v = s * gain >> 8;
  if ((uint32_t)(v + 32767) > 65534u) { gain = (32767 << 8) / (s < 0 ? -s : s); v = s < 0 ? -32767 : 32767; }
  v += err;
  int o = (v + 128) >> 8;
  if (o > 127) o = 127; else if (o < -127) o = -127;
  err = v - o * 256;
  if (err > 128) err = 128; else if (err < -128) err = -128;
  return o;
}

int sn_host_init(void *(*get)(size_t, const char *), uint8_t **rows, int other_core)
{
  void *m = get(SN_DRAW_BYTES, "drawing");
  if (!m || sn_draw_init(m, SN_DRAW_BYTES) < 0) return -1;
  vrows = rows; other = (uint8_t)other_core;
  if (!(ctx[0] = (SnDraw *)get(sizeof(SnDraw), "line buffers"))) return -1;
  sn_draw_ctx(ctx[0]);
  if (other) {
    if (!(ring = (SnLine *)get(sizeof(SnLine) * SN_RENDER_RING, "line ring"))) return -1;
#if SN_RENDER_SHARE
    if (!(ctx[1] = (SnDraw *)get(sizeof(SnDraw), "line buffers 2"))) return -1;
    sn_draw_ctx(ctx[1]);
#endif
  }
  if (!(snd = (int16_t *)get(SN_SOUND_RING * 2, "sound ring"))) return -1;
  sn_audio = audio;
  return 0;
}
