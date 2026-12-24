/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_dsp.c: the S-DSP: eight voices, noise, echo
 *
 *  The samples are made when a register is written or read (and at the end of the frame), up to 64 at a time: one voice
 *  after the other. A voice is played in runs in which its level does not change (or falls by the release), so the
 *  envelope is only worked out where something happens. Keys on / off and the first samples of a note are done one by one.
 * ============================================================================ */
#include "snes.h"
#include "snes_parts.h"
#include <math.h>
#include <stddef.h>
#if SN_ESP32
#pragma GCC optimize("O3")
#endif
#ifndef SN_DSP_ATTR
#define SN_DSP_ATTR SN_IRAM
#endif
#ifndef SN_DSP_EXACT
#define SN_DSP_EXACT 0
#endif
#ifndef SN_DSP_ASM
#define SN_DSP_ASM SN_ESP32
#endif
#define BLOCK 64

typedef struct SnVoice {
  int16_t  buf[24];
  int32_t  interp, env, hidden, pos;
  uint32_t addr; int32_t off;
  uint8_t  mode, kdelay, hd, pad_;
} SnVoice;
enum { REL, ATT, DEC, SUS };

typedef struct SnDsp {
  uint8_t  R[128];
  SnVoice  V[8];
  int16_t  hist[2][16];
  int32_t  hpos, noise, counter, every, konreg, kon, koff, echo_off, echo_len, endx;
  uint32_t dclk;
} SnDsp;
static SN_DRAM SnDsp D;
static SN_DRAM int16_t mix[BLOCK * 4], nzs[BLOCK], prv[BLOCK];
#define ech (mix + BLOCK * 2)
static SN_DRAM int16_t gauss[256][4];
void (*sn_audio)(const int16_t *lr, int n);
#define R (D.R)

static const SN_DRAM uint16_t rate[32] = { 30720, 2048, 1536, 1280, 1024, 768, 640, 512, 384, 320, 256, 192, 160, 128, 96, 80, 64, 48, 40, 32, 24, 20, 16, 12, 10, 8, 6, 5, 4, 3, 2, 1 };
static const SN_DRAM uint16_t rofs[32] = { 1, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 0, 0 };
#define COUNT 30720
SN_INLINE uint32_t until(uint32_t c, int r) { return (c + rofs[r]) % rate[r]; }

#if SN_ESP32
SN_INLINE int32_t clamp16(int32_t v) { int32_t r; asm("clamps %0, %1, 15" : "=a"(r) : "a"(v)); return r; }
#else
SN_INLINE int32_t clamp16(int32_t v) { return v < -32768 ? -32768 : v > 32767 ? 32767 : v; }
#endif
SN_INLINE uint32_t rd16(uint32_t a) { return sn_mem.aram[a & 0xFFFF] | (uint32_t)sn_mem.aram[(a + 1) & 0xFFFF] << 8; }

static void make_gauss(void)
{
  static const double pi = 3.14159265358979323846;
  for (int p = 0; p < 128; p++) {
    double v[4]; const int at[4] = { p, p + 256, 511 - p, 255 - p };
    double sum = 0;
    for (int i = 0; i < 4; i++) {
      const double k = 0.5 + (511 - at[i]), s = sin(pi * k * 1.280 / 1024), a = (cos(pi * k * 2.000 / 1023) - 1) * 0.50, b = (cos(pi * k * 4.000 / 1023) - 1) * 0.08;
      v[i] = s * (a + b + 1) / k; sum += v[i];
    }
    const double m = 2048.0 / sum;
    int g[4]; for (int i = 0; i < 4; i++) g[i] = (int)(v[i] * m + 0.5);
    gauss[255 - p][0] = (int16_t)g[0]; gauss[p][3] = (int16_t)g[0];
    gauss[255 - p][1] = (int16_t)g[1]; gauss[p][2] = (int16_t)g[1];
    gauss[p][1] = (int16_t)g[2]; gauss[255 - p][2] = (int16_t)g[2];
    gauss[p][0] = (int16_t)g[3]; gauss[255 - p][3] = (int16_t)g[3];
  }
}

SN_DSP_ATTR static void brr4(SnVoice *v)
{
  const uint8_t *ram = sn_mem.aram;
  const uint32_t hd = v->hd, a = v->addr + (uint32_t)v->off;
  uint32_t w = (uint32_t)ram[a & 0xFFFF] << 24 | (uint32_t)ram[(a + 1) & 0xFFFF] << 16;
  int16_t *b = v->buf + v->pos;
  int32_t p1 = b[11], p2 = b[10] >> 1;
  const int sh = hd >> 4;
#define NYB ({ int32_t s_ = (int32_t)w >> 28; w <<= 4; sh <= 12 ? (int32_t)((uint32_t)s_ << sh) >> 1 : s_ < 0 ? -2048 : 0; })
#define PUT(k, x) { const int32_t t_ = (int16_t)(clamp16(x) * 2); b[k] = b[(k) + 12] = (int16_t)t_; p2 = p1 >> 1; p1 = t_; }
  switch (hd >> 2 & 3) {
    case 0: for (int i = 0; i < 4; i++) { const int32_t s = NYB; PUT(i, s) } break;
    case 1: for (int i = 0; i < 4; i++) { const int32_t s = NYB + (p1 >> 1) + ((-p1) >> 5); PUT(i, s) } break;
    case 2: for (int i = 0; i < 4; i++) { const int32_t s = NYB + p1 - p2 + (p2 >> 4) + ((p1 * -3) >> 6); PUT(i, s) } break;
    default: for (int i = 0; i < 4; i++) { const int32_t s = NYB + p1 - p2 + ((p1 * -13) >> 7) + ((p2 * 3) >> 4); PUT(i, s) } break;
  }
  v->pos = v->pos >= 8 ? 0 : v->pos + 4;
}
SN_DSP_ATTR static int advance(SnVoice *v, int n)
{
  v->off += 2;
  if (v->off < 9) return 0;
  v->off = 1;
  v->addr = (v->addr + 9) & 0xFFFF;
  if (v->hd & 1) { v->addr = rd16((R[0x5D] * 0x100u + R[n * 16 + 4] * 4u) + 2); D.endx |= 1 << n; }
  v->hd = sn_mem.aram[v->addr];
  return (v->hd & 3) == 1;
}

SN_INLINE int32_t interpolate(const int16_t *q, const int16_t *g)
{
  int32_t o = ((q[0] * g[0]) >> 11) + ((q[1] * g[1]) >> 11) + ((q[2] * g[2]) >> 11);
  o = (int16_t)o + ((q[3] * g[3]) >> 11);
  return clamp16(o) & ~1;
}

SN_INLINE int run_(SnVoice *v, int n, int i, int L, int32_t pitch, int32_t env, int32_t step, int32_t vl, int32_t vr, int echo, int32_t *last)
{
  int16_t *m = mix + i * 2, *e = ech + i * 2;
  int32_t ip = v->interp, o = 0;
  const int16_t *b = v->buf + v->pos;
  int k = L;
  do {
    o = interpolate(b + (ip >> 12), gauss[ip >> 4 & 0xFF]);
    o = (o * env) >> 11 & ~1;
    env += step;
    const int32_t l = (o * vl) >> 7, r = (o * vr) >> 7;
    m[0] = (int16_t)clamp16(m[0] + l); m[1] = (int16_t)clamp16(m[1] + r); m += 2;
    if (echo) { e[0] = (int16_t)clamp16(e[0] + l); e[1] = (int16_t)clamp16(e[1] + r); e += 2; }
    k--;
    if (ip >= 0x4000) {
      brr4(v); b = v->buf + v->pos; ip -= 0x4000;
      if (advance(v, n)) { ip += pitch; break; }
    }
    ip += pitch;
  } while (k);
  v->interp = ip; *last = o;
  return L - k;
}
#if SN_DSP_ASM
typedef struct SnRun { int32_t pitch, vl, vr; SnVoice *v; const uint8_t *ram; SnDsp *d; int32_t n, echo; const int16_t (*g)[4]; int32_t last; } SnRun;
int sn_dspx_run(SnRun *x, int16_t *m, int L, int32_t env, int32_t step);
_Static_assert(offsetof(SnDsp, V) == 128 && offsetof(SnDsp, endx) == 836 && offsetof(SnVoice, interp) == 48 && offsetof(SnVoice, addr) == 64 && offsetof(SnVoice, hd) == 74 && BLOCK == 64, "snes_dspx.S");
static SN_DRAM SnRun rx;
#endif
SN_DSP_ATTR static int run_dry(SnVoice *v, int n, int i, int L, int32_t pitch, int32_t env, int32_t step, int32_t vl, int32_t vr, int32_t *last) { return run_(v, n, i, L, pitch, env, step, vl, vr, 0, last); }
SN_DSP_ATTR static int run_wet(SnVoice *v, int n, int i, int L, int32_t pitch, int32_t env, int32_t step, int32_t vl, int32_t vr, int32_t *last) { return run_(v, n, i, L, pitch, env, step, vl, vr, 1, last); }

SN_DSP_ATTR static int run_silent(SnVoice *v, int n, int L, int32_t pitch, int decode)
{
  int done = L;
  if (decode) {
    int32_t ip = v->interp;
    int k = L;
    do { k--; if (ip >= 0x4000) { brr4(v); ip -= 0x4000; if (advance(v, n)) { ip += pitch; break; } } ip += pitch; } while (k);
    v->interp = ip; done = L - k;
  } else {
    uint32_t c = (uint32_t)(v->interp + (L - 1) * pitch) >> 14;
    v->interp += L * pitch - (int32_t)(c << 14);
    for (; c; c--) advance(v, n);
  }
  return done;
}

SN_DSP_ATTR static int envelope(SnVoice *v, const uint8_t *r, int32_t *to)
{
  const uint32_t a = r[5];
  int32_t e = v->env; int q; uint32_t data;
  if (a & 0x80) {
    data = r[6];
    if (v->mode >= DEC) {
      e--; e -= e >> 8; q = data & 0x1F;
      if (v->mode == DEC) q = (a >> 3 & 14) + 16;
    } else { q = (a & 15) * 2 + 1; e += q < 31 ? 0x20 : 0x400; }
  } else {
    data = r[7];
    const uint32_t m = data >> 5;
    if (m < 4) { e = (int32_t)data * 16; q = 31; }
    else {
      q = data & 0x1F;
      if (m == 4) e -= 0x20;
      else if (m < 6) { e--; e -= e >> 8; }
      else { e += 0x20; if (m > 6 && (uint32_t)v->hidden >= 0x600) e += 8 - 0x20; }
    }
  }
  if ((e >> 8) == (int32_t)(data >> 5) && v->mode == DEC) v->mode = SUS;
  v->hidden = e;
  if ((uint32_t)e > 0x7FF) { e = e < 0 ? 0 : 0x7FF; if (v->mode == ATT) v->mode = DEC; }
  *to = e;
  return q;
}

static SN_NOINLINE void voice1(int n, int i, uint32_t c, int keys)
{
  SnVoice *v = &D.V[n];
  uint8_t *r = R + n * 16;
  int32_t pitch = r[2] | (r[3] & 0x3F) << 8;
  if (n && (R[0x2D] >> n & 1)) pitch += ((prv[i] >> 5) * pitch) >> 10;
  v->hd = sn_mem.aram[v->addr];
  uint32_t hd = v->hd;
  if (v->kdelay) {
    if (v->kdelay == 5) { v->addr = rd16(R[0x5D] * 0x100u + r[4] * 4u); v->off = 1; v->pos = 0; hd = 0; v->hd = sn_mem.aram[v->addr]; }
    v->env = 0; v->hidden = 0; v->interp = 0;
    if (--v->kdelay & 3) v->interp = 0x4000;
    pitch = 0;
  }
  int32_t o = (R[0x3D] >> n & 1) ? (int16_t)(nzs[i] * 2) : interpolate(v->buf + v->pos + (v->interp >> 12), gauss[v->interp >> 4 & 0xFF]);
  o = (o * v->env) >> 11 & ~1;
  prv[i] = (int16_t)o;
  r[8] = (uint8_t)(v->env >> 4); r[9] = (uint8_t)(o >> 8);
  if ((R[0x6C] & 0x80) || (hd & 3) == 1) { v->mode = REL; v->env = 0; }
  if (keys & 2) v->mode = REL;
  if (keys & 1) { v->kdelay = 5; v->mode = ATT; }
  if (!v->kdelay) {
    if (v->mode == REL) { v->env = v->env > 8 ? v->env - 8 : 0; }
    else { int32_t e; const int q = envelope(v, r, &e); if (q && !until(c, q)) v->env = e; }
  }
  const int32_t l = (o * (int8_t)r[0]) >> 7, rr = (o * (int8_t)r[1]) >> 7;
  mix[i * 2] = (int16_t)clamp16(mix[i * 2] + l); mix[i * 2 + 1] = (int16_t)clamp16(mix[i * 2 + 1] + rr);
  if (R[0x4D] >> n & 1) { ech[i * 2] = (int16_t)clamp16(ech[i * 2] + l); ech[i * 2 + 1] = (int16_t)clamp16(ech[i * 2 + 1] + rr); }
  if (v->interp >= 0x4000) { brr4(v); advance(v, n); }
  v->interp = (v->interp & 0x3FFF) + pitch;
  if (v->interp > 0x7FFF) v->interp = 0x7FFF;
  if (v->kdelay == 5) D.endx &= ~(1 << n);
}

SN_DSP_ATTR static void voice(int n, int cnt, uint32_t c0)
{
  SnVoice *v = &D.V[n];
  uint8_t *r = R + n * 16;
  int i = 0;
  const int odd = ((R[0x3D] | R[0x2D] | R[0x2D] >> 1) >> n & 1);
  while (i < cnt && (odd || v->kdelay)) { voice1(n, i, c0 - (uint32_t)i, 0); i++; }
  if (i == cnt) return;
  const int32_t pitch = r[2] | (r[3] & 0x3F) << 8, vl = (int8_t)r[0], vr = (int8_t)r[1];
  const int echo = R[0x4D] >> n & 1, reset = R[0x6C] & 0x80;
  int32_t o = 0, lenv = 0;
  v->hd = sn_mem.aram[v->addr];
#if SN_DSP_ASM
  rx.pitch = pitch; rx.vl = vl; rx.vr = vr; rx.v = v; rx.ram = sn_mem.aram; rx.d = &D; rx.n = n; rx.echo = echo; rx.g = gauss;
#define PLAY(L, env, step) (k = sn_dspx_run(&rx, mix + i * 2, L, env, step), o = rx.last)
#else
#define PLAY(L, env, step) (k = echo ? run_wet(v, n, i, L, pitch, env, step, vl, vr, &o) : run_dry(v, n, i, L, pitch, env, step, vl, vr, &o))
#endif
  while (i < cnt) {
    int L = cnt - i, k;
    if (v->mode == REL) {
      int32_t e = v->env;
      const int over = reset || (v->hd & 3) == 1;
      if (!e) { k = run_silent(v, n, L, pitch, SN_DSP_EXACT); o = 0; lenv = 0; i += k; continue; }
      if (over) L = 1; else if (L > (e + 7) >> 3) L = (e + 7) >> 3;
      PLAY(L, e, -8);
      lenv = e - 8 * (k - 1);
      e -= 8 * k; v->env = over || e < 0 ? 0 : e;
      i += k; continue;
    }
    if (reset || (v->hd & 3) == 1) {
      const int32_t e = v->env;
      PLAY(1, e, 0);
      lenv = e; v->mode = REL; v->env = 0; i += k; continue;
    }
    const int m0 = v->mode, h0 = (uint32_t)v->hidden >= 0x600; const int32_t e = v->env;
    int32_t to; int take = 0;
    const int q = envelope(v, r, &to);
    if (v->mode != m0 || ((uint32_t)v->hidden >= 0x600) != h0) { L = 1; take = q && !until(c0 - (uint32_t)i, q); }
    else if (to != e && q) { const int t = (int)until(c0 - (uint32_t)i, q); if (t < L) { L = t + 1; take = 1; } }
    if (!e) { k = run_silent(v, n, L, pitch, 1); o = 0; }
    else PLAY(L, e, 0);
    lenv = e; i += k;
    if (take && k == L) v->env = to;
  }
  r[8] = (uint8_t)(lenv >> 4); r[9] = (uint8_t)(o >> 8);
}

SN_DSP_ATTR static void output(int cnt)
{
  uint8_t *ram = sn_mem.aram;
  const int32_t mvl = (int8_t)R[0x0C], mvr = (int8_t)R[0x1C], evl = (int8_t)R[0x2C], evr = (int8_t)R[0x3C], efb = (int8_t)R[0x0D];
  const uint32_t flg = R[0x6C], esa = R[0x6D] * 0x100u;
  const int wr = !(flg & 0x20), need = (evl | evr) || (wr && efb);
  int32_t cf[7]; int at[7], taps = 0;
  const int32_t c7 = (int8_t)R[0x7F];
  if (need) for (int i = 0; i < 7; i++) { const int32_t c = (int8_t)R[i * 16 + 15]; if (c) { cf[taps] = c; at[taps++] = i; } }
#if SN_DSP_ASM
  if (need) {
    typedef struct SnEcho { int16_t c[8]; int32_t mvl, mvr, evl, evr, efb, wr; int16_t *hist; int32_t hpos; } SnEcho;
    void sn_dspx_echo(SnEcho *x, int16_t *m, uint8_t *p, int n);
    SnEcho x;
    const int on = !(flg & 0x40);
    for (int i = 0; i < 8; i++) x.c[i] = (int8_t)R[i * 16 + 15];
    x.mvl = on ? mvl : 0; x.mvr = on ? mvr : 0; x.evl = on ? evl : 0; x.evr = on ? evr : 0; x.efb = efb; x.wr = wr; x.hist = D.hist[0]; x.hpos = D.hpos;
    int16_t *m = mix;
    while (cnt) {
      if (!D.echo_off) D.echo_len = (R[0x7D] & 15) * 0x800;
      const uint32_t ea = (esa + (uint32_t)D.echo_off) & 0xFFFF;
      int k = (D.echo_len - D.echo_off) >> 2;
      if (k < 1) k = 1;
      if (k > (int)(0x10000 - ea) >> 2) k = (int)(0x10000 - ea) >> 2;
      if (k > cnt) k = cnt;
      sn_dspx_echo(&x, m, ram + ea, k);
      m += k * 2; cnt -= k; D.echo_off += k * 4;
      if (D.echo_off >= D.echo_len) D.echo_off = 0;
    }
    D.hpos = x.hpos;
    return;
  }
#endif
  int hpos = D.hpos;
  const int16_t *e = ech; int16_t *m = mix;
  for (int k = 0; k < cnt; k++, e += 2, m += 2) {
    const uint32_t ea = (esa + (uint32_t)D.echo_off) & 0xFFFF;
    hpos = (hpos + 1) & 7;
    int32_t il = 0, ir = 0;
    if (need || cnt - k <= 8) {
      int16_t *hl = D.hist[0] + hpos, *hr = D.hist[1] + hpos;
      if (SN_LIKELY(ea < 0xFFFC)) { hl[0] = hl[8] = (int16_t)(ram[ea] | ram[ea + 1] << 8) >> 1; hr[0] = hr[8] = (int16_t)(ram[ea + 2] | ram[ea + 3] << 8) >> 1; }
      else { hl[0] = hl[8] = (int16_t)rd16(ea) >> 1; hr[0] = hr[8] = (int16_t)rd16(ea + 2) >> 1; }
      if (need) {
        hl++; hr++;
        for (int i = 0; i < taps; i++) { const int32_t c = cf[i]; const int j = at[i]; il += (hl[j] * c) >> 6; ir += (hr[j] * c) >> 6; }
        il = clamp16((int16_t)il + (int16_t)((hl[7] * c7) >> 6)) & ~1; ir = clamp16((int16_t)ir + (int16_t)((hr[7] * c7) >> 6)) & ~1;
      }
    }
    int32_t ol = (int16_t)((m[0] * mvl) >> 7), or_ = (int16_t)((m[1] * mvr) >> 7);
    if (need) { ol = clamp16(ol + (int16_t)((il * evl) >> 7)); or_ = clamp16(or_ + (int16_t)((ir * evr) >> 7)); }
    if (flg & 0x40) ol = or_ = 0;
    m[0] = (int16_t)ol; m[1] = (int16_t)or_;
    if (wr) {
      int32_t l = e[0], r = e[1];
      if (efb) { l = clamp16(l + (int16_t)((il * efb) >> 7)); r = clamp16(r + (int16_t)((ir * efb) >> 7)); }
      l &= ~1; r &= ~1;
      ram[ea] = (uint8_t)l; ram[(ea + 1) & 0xFFFF] = (uint8_t)(l >> 8); ram[(ea + 2) & 0xFFFF] = (uint8_t)r; ram[(ea + 3) & 0xFFFF] = (uint8_t)(r >> 8);
    }
    if (!D.echo_off) D.echo_len = (R[0x7D] & 15) * 0x800;
    D.echo_off += 4;
    if (D.echo_off >= D.echo_len) D.echo_off = 0;
  }
  D.hpos = hpos;
}

SN_DSP_ATTR static void samples(int cnt)
{
  uint32_t c0 = (uint32_t)(D.counter ? D.counter : COUNT) - 1;
  D.counter = (int32_t)((c0 + COUNT - (uint32_t)(cnt - 1)) % COUNT);
  memset(mix, 0, (size_t)cnt * 4); memset(ech, 0, (size_t)cnt * 4);
  { const int q = R[0x6C] & 0x1F;
    if (q) {
      int32_t z = D.noise;
      int t = (int)until(c0 + COUNT, q), i = 0;
      const int use = R[0x3D];
      while (t < cnt) { if (use) for (; i < t; i++) nzs[i] = (int16_t)z; const int32_t f = (z << 13) ^ (z << 14); z = (f & 0x4000) ^ (z >> 1); t += rate[q]; }
      if (use) for (; i < cnt; i++) nzs[i] = (int16_t)z;
      D.noise = z;
    } else if (R[0x3D]) for (int i = 0; i < cnt; i++) nzs[i] = (int16_t)D.noise;
  }
  c0 += COUNT;
  if (cnt == 1 && (D.konreg | D.kon | (D.koff ^ R[0x5C]))) {
    int kn = 0, kf = 0;
    D.every ^= 1;
    if (D.every) { D.konreg &= ~D.kon; D.kon = D.konreg; D.koff = R[0x5C]; kn = D.kon; kf = D.koff; }
    for (int n = 0; n < 8; n++) voice1(n, 0, c0, (kn >> n & 1) | (kf >> n & 1) << 1);
  } else {
    D.every ^= cnt & 1;
    for (int n = 0; n < 8; n++) voice(n, cnt, c0);
  }
  output(cnt);
  if (sn_audio) sn_audio(mix, cnt);
}

void sn_dsp_run(uint32_t clk)
{
  int n = (int32_t)(((clk >> 5) - D.dclk) << 5) >> 5;
  if (n <= 0) return;
  D.dclk = clk >> 5;
  while (n) {
    const int k = (D.konreg | D.kon | (D.koff ^ R[0x5C])) ? 1 : n < BLOCK ? n : BLOCK;
    samples(k);
    n -= k;
  }
}
void sn_dsp_write(uint32_t clk, uint8_t r, uint8_t v)
{
  if (r == 0x4C ? !(v | D.konreg) : R[r] == v && r != 0x7C && (r & 14) != 8) { R[r] = v; return; }
  sn_dsp_run(clk);
  R[r] = v;
  if (r == 0x4C) D.konreg = v;
  if (r == 0x7C) D.endx = 0;
}
uint8_t sn_dsp_read(uint32_t clk, uint8_t r)
{
  if (r == 0x7C || (r & 14) == 8) sn_dsp_run(clk);
  return r == 0x7C ? (uint8_t)D.endx : R[r];
}

void *sn_dsp_state(uint32_t *bytes) { *bytes = sizeof D; return &D; }

void sn_dsp_reset(void)
{
  if (!gauss[0][3] && !gauss[0][1]) make_gauss();
  memset(&D, 0, sizeof D);
  R[0x6C] = 0xE0; D.noise = 0x4000; D.every = 1;
  for (int i = 0; i < 8; i++) D.V[i].off = 1;
}
