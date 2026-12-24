/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_bus.c: I/O registers, DMA / HDMA, joypads and the frame loop
 * ============================================================================ */
#include "snes.h"
#if SN_ESP32
#pragma GCC optimize("O3")
#endif

SN_DRAM SnBus sn_bus;
uint32_t sn_sram_writes;

#define NEVER 0x7FFFFFFF
#ifndef SN_SOUND_LINES
#define SN_SOUND_LINES 16
#endif

static void replan(void)
{
  if (sn_cpu.cyc < 0) { sn_bus.evh += sn_cpu.cyc; sn_cpu.cyc = 0; }
}

SN_INLINE uint8_t *wram_at(uint32_t a) { return (a < 0x2000 ? sn_mem.wram_lo : sn_mem.wram) + a; }

static void sram_write(uint8_t *p, uint8_t v)
{
  const uint32_t o = (uint32_t)(p - sn_mem.sram), n = sn_cart.sram_size;
  if (p < sn_mem.sram || !n || o >= (n < 0x2000 ? 0x2000 : n)) return;
  if (n >= 0x2000) sn_mem.sram[o] = v;
  else for (uint32_t k = o & (n - 1); k < 0x2000; k += n) sn_mem.sram[k] = v;
  sn_sram_writes++;
}

static uint8_t joy_serial(int n)
{
  SnBus *b = &sn_bus;
  if (b->joystrobe) return b->pad[n] >> 15;
  const uint8_t k = b->joyshift[n];
  if (k >= 16) return 1;
  b->joyshift[n] = k + 1;
  return (b->pad[n] >> (15 - k)) & 1;
}

static SN_IRAM uint8_t io_read_cpu(uint32_t r, uint8_t open)
{
  SnBus *b = &sn_bus;
  if (r >= 0x4300) {
    if (r >= 0x4380) return open;
    const SnDma *d = &b->dma[(r >> 4) & 7];
    switch (r & 15) {
      case 0: return d->ctl;
      case 1: return d->bbus;
      case 2: return (uint8_t)d->aaddr;
      case 3: return d->aaddr >> 8;
      case 4: return d->abank;
      case 5: return (uint8_t)d->count;
      case 6: return d->count >> 8;
      case 7: return d->ibank;
      case 8: return (uint8_t)d->table;
      case 9: return d->table >> 8;
      case 10: return d->lines;
      case 11: case 15: return d->unused;
      default: return open;
    }
  }
  switch (r) {
    case 0x4210: { const uint8_t v = b->rdnmi | (open & 0x70) | 2; b->rdnmi = 0; return v; }
    case 0x4211: { const uint8_t v = b->timeup | (open & 0x7F); b->timeup = 0; sn_cpu.irq = 0; return v; }
    case 0x4212: {
      const int32_t h = sn_h(), l = b->line - b->vbl;
      uint8_t v = open & 0x3E;
      if (l >= 0) v |= 0x80;
      if (h < 4 || h >= SN_HBLANK_AT) v |= 0x40;
      if (b->joybusy && l >= 0 && l < 4 && (uint32_t)(l * SN_LINE_CLK + h - 130) < 4224u) v |= 1;
      return v;
    }
    case 0x4213: return b->wrio;
    case 0x4214: return (uint8_t)b->rddiv;
    case 0x4215: return b->rddiv >> 8;
    case 0x4216: return (uint8_t)b->rdmpy;
    case 0x4217: return b->rdmpy >> 8;
    case 0x4218: case 0x421A: case 0x421C: case 0x421E: return (uint8_t)b->joy[(r - 0x4218) >> 1];
    case 0x4219: case 0x421B: case 0x421D: case 0x421F: return b->joy[(r - 0x4218) >> 1] >> 8;
    default: return open;
  }
}

static SN_IRAM void io_write_cpu(uint32_t r, uint8_t v)
{
  SnBus *b = &sn_bus;
  if (r >= 0x4300) {
    if (r >= 0x4380) return;
    SnDma *d = &b->dma[(r >> 4) & 7];
    switch (r & 15) {
      case 0: d->ctl = v; break;
      case 1: d->bbus = v; break;
      case 2: d->aaddr = (d->aaddr & 0xFF00) | v; break;
      case 3: d->aaddr = (d->aaddr & 0x00FF) | v << 8; break;
      case 4: d->abank = v; break;
      case 5: d->count = (d->count & 0xFF00) | v; break;
      case 6: d->count = (d->count & 0x00FF) | v << 8; break;
      case 7: d->ibank = v; break;
      case 8: d->table = (d->table & 0xFF00) | v; break;
      case 9: d->table = (d->table & 0x00FF) | v << 8; break;
      case 10: d->lines = v; break;
      case 11: case 15: d->unused = v; break;
      default: break;
    }
    return;
  }
  switch (r) {
    case 0x4200:
      if (!(b->nmitimen & 0x80) && (v & 0x80) && (b->rdnmi & 0x80)) { sn_cpu.nmi = 1; sn_cpu.stop = 2; }
      if (!(v & 0x30)) { b->timeup = 0; sn_cpu.irq = 0; }
      b->nmitimen = v; replan();
      break;
    case 0x4201:
      if ((b->wrio & 0x80) && !(v & 0x80)) sn_ppu_read(0x37);
      b->wrio = v;
      break;
    case 0x4202: b->wrmpya = v; break;
    case 0x4203: b->rdmpy = (uint16_t)(b->wrmpya * v); b->rddiv = v; break;
    case 0x4204: b->wrdiv = (b->wrdiv & 0xFF00) | v; break;
    case 0x4205: b->wrdiv = (b->wrdiv & 0x00FF) | v << 8; break;
    case 0x4206:
      if (v) { b->rddiv = b->wrdiv / v; b->rdmpy = b->wrdiv % v; }
      else { b->rddiv = 0xFFFF; b->rdmpy = b->wrdiv; }
      break;
    case 0x4207: b->htime = (b->htime & 0x100) | v; replan(); break;
    case 0x4208: b->htime = (b->htime & 0x0FF) | (v & 1) << 8; replan(); break;
    case 0x4209: b->vtime = (b->vtime & 0x100) | v; replan(); break;
    case 0x420A: b->vtime = (b->vtime & 0x0FF) | (v & 1) << 8; replan(); break;
    case 0x420B: if (v) { sn_cpu.dma = v | 0x100; sn_cpu.stop = 1; } break;
    case 0x420C: b->hdmaen = v; break;
    case 0x420D: if ((b->memsel ^ v) & 1) { b->memsel = v; sn_cart_speed(); } break;
    default: break;
  }
}

static SN_IRAM uint8_t bbus_read(uint32_t r, uint8_t open)
{
  if (r < 0x34) return open;
  if (r < 0x40) return sn_ppu_read(r);
  if (r < 0x80) { sn_spc_sync(); return sn_spc.out[r & 3]; }
  if (r == 0x80) { const uint32_t a = sn_bus.wmadd; sn_bus.wmadd = (a + 1) & 0x1FFFF; return *wram_at(a); }
  return open;
}

static SN_IRAM void bbus_write(uint32_t r, uint8_t v)
{
  SnBus *b = &sn_bus;
  if (r < 0x34) { sn_ppu_write(r, v); return; }
  if (r < 0x40) return;
  if (r < 0x80) { sn_spc_sync(); sn_spc.in[r & 3] = v; return; }
  switch (r) {
    case 0x80: { const uint32_t a = b->wmadd; b->wmadd = (a + 1) & 0x1FFFF; *wram_at(a) = v; break; }
    case 0x81: b->wmadd = (b->wmadd & 0x1FF00) | v; break;
    case 0x82: b->wmadd = (b->wmadd & 0x100FF) | v << 8; break;
    case 0x83: b->wmadd = (b->wmadd & 0x0FFFF) | (uint32_t)(v & 1) << 16; break;
    default: break;
  }
}

static SN_NOINLINE uint8_t chip_read(uint32_t a, uint8_t open) { return sn_cart.chip == SN_CHIP_DSP1 ? sn_dsp1_read(a, open) : open; }
static SN_NOINLINE void chip_write(uint32_t a, uint8_t v) { if (sn_cart.chip == SN_CHIP_DSP1) sn_dsp1_write(a, v); }

SN_IRAM uint8_t sn_io_read(uint32_t a)
{
  const uint32_t e = sn_map[a >> 13], lo = a & 0xFFFF;
  const uint8_t open = (uint8_t)(a >> 8);
  int32_t t = (e & SN_MAP_SLOW) ? 8 : 6;
  if (!(e & SN_MAP_R)) { sn_cpu.cyc += t; return *SN_PTR(e, a); }
  uint8_t v = open;
  if ((a & 0x40FE00) == 0x4000) t = 12;
  sn_cpu.cyc += t - 4;
  if (lo >= 0x2000 && lo < 0x6000 && !(a & 0x400000)) {
    if ((lo & 0xFF00) == 0x2100) v = bbus_read(lo & 0xFF, open);
    else if (lo >= 0x4200) v = io_read_cpu(lo, open);
    else if (lo == 0x4016) v = joy_serial(0) | (open & 0xFC);
    else if (lo == 0x4017) v = joy_serial(1) | (open & 0xE0) | 0x1C;
  } else v = chip_read(a, open);
  sn_cpu.cyc += 4;
  return v;
}

SN_IRAM void sn_io_write(uint32_t a, uint8_t v)
{
  const uint32_t e = sn_map[a >> 13], lo = a & 0xFFFF;
  if (!(e & SN_MAP_R)) {
    sn_cpu.cyc += (e & SN_MAP_SLOW) ? 8 : 6;
    if (e & SN_MAP_W) sram_write(SN_PTR(e, a), v); else *SN_PTR(e, a) = v;
    return;
  }
  sn_cpu.cyc += (a & 0x40FE00) == 0x4000 ? 12 : (e & SN_MAP_SLOW) ? 8 : 6;
  if (lo < 0x2000 || lo >= 0x6000 || (a & 0x400000)) { chip_write(a, v); return; }
  if ((lo & 0xFF00) == 0x2100) bbus_write(lo & 0xFF, v);
  else if (lo >= 0x4200) io_write_cpu(lo, v);
  else if (lo == 0x4016) {
    if (v & 1) sn_bus.joystrobe = 1;
    else { if (sn_bus.joystrobe) sn_bus.joyshift[0] = sn_bus.joyshift[1] = 0; sn_bus.joystrobe = 0; }
  }
}

SN_IRAM uint8_t sn_dma_rd(uint32_t a)
{
  const uint32_t e = sn_map[a >> 13];
  if (SN_UNLIKELY(e & SN_MAP_R)) return chip_read(a, 0);
  return *SN_PTR(e, a);
}
void sn_dma_wr(uint32_t a, uint8_t v)
{
  const uint32_t e = sn_map[a >> 13];
  if (e & SN_MAP_R) { chip_write(a, v); return; }
  if (e & SN_MAP_W) sram_write(SN_PTR(e, a), v); else *SN_PTR(e, a) = v;
}

static const SN_DRAM uint8_t dma_reg[8][4] = { {0,0,0,0}, {0,1,0,1}, {0,0,0,0}, {0,0,1,1}, {0,1,2,3}, {0,1,0,1}, {0,0,0,0}, {0,0,1,1} };
static const SN_DRAM uint8_t dma_len[8] = { 1, 2, 2, 4, 4, 4, 2, 4 };

#ifndef SN_PLAIN_DMA
#define SN_PLAIN_DMA 0
#endif

static SN_IRAM void dma_run(void)
{
  SnBus *b = &sn_bus;
  if (sn_cpu.dma & 0x100) {
    sn_cpu.dma &= 0xFF;
    sn_cpu.cyc += 8 + ((0u - sn_clock()) & 7);
    for (int i = 0; i < 8; i++) b->dma[i].xfer &= 1;
  }
  while (sn_cpu.dma) {
    const int c = __builtin_ctz(sn_cpu.dma);
    SnDma *d = &b->dma[c];
    if (!(d->xfer & 2)) { d->xfer |= 2; d->xfer &= ~12; sn_cpu.cyc += 8; }
    if (sn_cpu.cyc >= 0) return;
    uint32_t n = (uint32_t)(-sn_cpu.cyc + 7) >> 3;
    const uint32_t left = d->count ? d->count : 0x10000;
    if (n > left) n = left;
    const uint32_t mode = d->ctl & 7, bank = (uint32_t)d->abank << 16;
    const int step = (d->ctl & 8) ? 0 : (d->ctl & 16) ? -1 : 1;
    uint32_t i = 0, k = (d->xfer >> 2) & 3;
#if !SN_PLAIN_DMA
    if (!(d->ctl & 0x80) && step == 1 && (d->bbus == 0x18 || d->bbus == 0x19) && mode <= 2) {
      while (i < n) {
        const uint32_t a = bank | d->aaddr, e = sn_map[a >> 13];
        uint32_t m = 0x2000 - (a & 0x1FFF);
        if (m > n - i) m = n - i;
        if (e & SN_MAP_R) break;
        if (mode == 1 && (k || m < 2)) break;
        if (mode == 1) m &= ~1u;
        sn_ppu_vram_dma(SN_PTR(e, a), m, mode == 1 && d->bbus == 0x18 ? 2 : mode == 1 ? 3 : d->bbus & 1);
        d->aaddr += m; i += m;
      }
    } else if (!(d->ctl & 0x80) && step == 1 && (mode == 0 || mode == 2) && (d->bbus == 0x04 || d->bbus == 0x22 || d->bbus == 0x80)) {
      while (i < n) {
        const uint32_t a = bank | d->aaddr, e = sn_map[a >> 13];
        uint32_t m = 0x2000 - (a & 0x1FFF);
        if (m > n - i) m = n - i;
        if (e & SN_MAP_R) break;
        const uint8_t *s = SN_PTR(e, a);
        if (d->bbus == 0x04) sn_ppu_oam_dma(s, m);
        else if (d->bbus == 0x22) sn_ppu_cg_dma(s, m);
        else for (uint32_t j = 0; j < m; j++) { const uint32_t w = b->wmadd; b->wmadd = (w + 1) & 0x1FFFF; *wram_at(w) = s[j]; }
        d->aaddr += m; i += m; k = (k + m) & 3;
      }
    }
#endif
    for (; i < n; i++) {
      const uint32_t a = bank | d->aaddr, r = (d->bbus + dma_reg[mode][k]) & 0xFF;
      if (d->ctl & 0x80) sn_dma_wr(a, bbus_read(r, 0));
      else bbus_write(r, sn_dma_rd(a));
      d->aaddr += step; k = (k + 1) & 3;
    }
    d->xfer = (d->xfer & 3) | k << 2;
    d->count -= n;
    sn_cpu.cyc += n * 8;
    if (!d->count) { d->xfer &= 1; sn_cpu.dma &= sn_cpu.dma - 1; }
    else return;
  }
}

static SN_IRAM void hdma_init(void)
{
  SnBus *b = &sn_bus;
  int32_t t = 0;
  for (int c = 0; c < 8; c++) { b->dma[c].active = 1; b->dma[c].xfer &= ~1; }
  for (int c = 0; c < 8; c++) if (b->hdmaen >> c & 1) {
    SnDma *d = &b->dma[c];
    const uint32_t bank = (uint32_t)d->abank << 16;
    d->table = d->aaddr;
    d->lines = sn_dma_rd(bank | d->table); d->table++;
    t += 8;
    if (d->ctl & 0x40) {
      d->count = sn_dma_rd(bank | d->table); d->table++;
      d->count |= sn_dma_rd(bank | d->table) << 8; d->table++;
      t += 16;
    }
    d->active = d->lines != 0;
    d->xfer |= 1;
    if (sn_cpu.dma >> c & 1) { sn_cpu.dma &= ~(1u << c); d->xfer &= 1; }
  }
  if (t) sn_cpu.cyc += t + 18;
}

static SN_IRAM void hdma_line(void)
{
  SnBus *b = &sn_bus;
  int32_t t = 0;
  for (uint32_t on = b->hdmaen; on; on &= on - 1) {
    const int c = __builtin_ctz(on);
    SnDma *d = &b->dma[c];
    if (!d->active) continue;
    const uint32_t bank = (uint32_t)d->abank << 16, ctl = d->ctl;
    uint32_t xfer = d->xfer;
    t += 8;
    if (sn_cpu.dma >> c & 1) { sn_cpu.dma &= ~(1u << c); xfer &= 1; }
    if (xfer & 1) {
      const uint32_t mode = ctl & 7, n = dma_len[mode];
      uint32_t a;
      if (ctl & 0x40) { a = (uint32_t)d->ibank << 16 | d->count; d->count = (uint16_t)(d->count + n); }
      else { a = bank | d->table; d->table = (uint16_t)(d->table + n); }
      const uint32_t e = sn_map[a >> 13];
      if (!SN_PLAIN_DMA && SN_LIKELY(!(ctl & 0x80) && d->bbus < 0x30 && !(e & SN_MAP_R) && (a & 0x1FFF) <= 0x1FFC)) sn_ppu_hdma(d->bbus, mode, SN_PTR(e, a));
      else for (uint32_t k = 0; k < n; k++, a = (a & 0xFF0000) | ((a + 1) & 0xFFFF)) {
        const uint32_t r = (d->bbus + dma_reg[mode][k]) & 0xFF;
        if (ctl & 0x80) sn_dma_wr(a, bbus_read(r, 0));
        else bbus_write(r, sn_dma_rd(a));
      }
      t += n * 8;
    }
    const uint8_t left = (uint8_t)(d->lines - 1);
    d->lines = left;
    xfer = (xfer & ~1u) | left >> 7;
    if (!(left & 0x7F)) {
      d->lines = sn_dma_rd(bank | d->table); d->table++;
      if (ctl & 0x40) {
        d->count = sn_dma_rd(bank | d->table); d->table++;
        d->count |= sn_dma_rd(bank | d->table) << 8; d->table++;
        t += 16;
      }
      d->active = d->lines != 0;
      xfer |= 1;
    }
    d->xfer = (uint8_t)xfer;
  }
  if (t) sn_cpu.cyc += t + 18;
}

static SN_IRAM int32_t irq_at(void)
{
  const SnBus *b = &sn_bus;
  const uint8_t m = b->nmitimen & 0x30;
  if (!m || b->irqdone) return NEVER;
  if ((m & 0x20) && b->line != b->vtime) return NEVER;
  if (!(m & 0x10)) return 10;
  int32_t p = b->htime ? b->htime * 4 + 14 : 10;
  if (b->htime > 339) return NEVER;
  if (p > SN_LINE_CLK - 4) p = SN_LINE_CLK - 4;
  return p < b->evh ? NEVER : p;
}

static SN_IRAM void run_to(int32_t h)
{
  sn_cpu.cyc += sn_bus.evh - h;
  sn_bus.evh = h;
  while (sn_cpu.cyc < 0) {
    if (sn_cpu.dma) dma_run(); else sn_cpu_run();
  }
}

static void interrupt_now(int32_t late) { sn_cpu.stop = late < 8 ? 2 : 1; }

static SN_IRAM void line_now(int draw)
{
  SnBus *b = &sn_bus;
  SnLine *r = &sn_ppu.r;
  const int32_t line = b->line;
  if (line == 1 || line - b->mosat >= b->moslen) { b->mosat = line; b->moslen = (r->mosaic >> 4) + 1; }
  r->line = (uint16_t)line; r->mosy = (uint16_t)(line - b->mosat); r->field = sn_ppu.stat78 >> 7;
  if (draw) sn_line_out();
}

static SN_IRAM void go_to(int32_t at)
{
  SnBus *b = &sn_bus;
  for (;;) {
    const int32_t q = (b->nmitimen & 0x30) ? irq_at() : NEVER, h = q < at ? q : at;
    if (sn_h() < h) run_to(h);
    if (sn_h() < h) continue;
    if (q <= at) {
      b->irqdone = 1; b->timeup = 0x80; sn_cpu.irq = 1; interrupt_now(sn_h() - q);
      if (q < at) continue;
    }
    return;
  }
}

SN_IRAM void sn_run_frame(int draw)
{
  SnBus *b = &sn_bus;
  if (draw) sn_draw_frame();
  b->vbl = (sn_ppu.r.setini & 4) ? 240 : 225;
  for (int32_t line = 0; line < SN_LINES; line++) {
    b->line = line; b->irqdone = 0;
    if (line == 0) {
      b->rdnmi = 0; b->joybusy = 0;
      sn_ppu.stat78 ^= 0x80;
      hdma_init();
    } else if (line == 225) b->vbl = (sn_ppu.r.setini & 4) ? 240 : 225;
    if (line == b->vbl) {
      b->rdnmi = 0x80;
      if (!(sn_ppu.r.inidisp & 0x80)) sn_ppu.oamaddr = (uint32_t)sn_ppu.oamreload << 1;
      if (b->nmitimen & 0x80) { sn_cpu.nmi = 1; interrupt_now(sn_h()); }
      if (b->nmitimen & 1) {
        b->joybusy = 1; b->joy[0] = b->pad[0]; b->joy[1] = b->pad[1]; b->joy[2] = b->joy[3] = 0;
        b->joyshift[0] = b->joyshift[1] = 16;
      }
    }
    go_to(SN_REFRESH_AT);
    sn_cpu.cyc += SN_REFRESH;
    if (line > 0 && line < b->vbl) line_now(draw);
    go_to(SN_HDMA_AT);
    if (line < b->vbl && b->hdmaen) hdma_line();
    go_to(SN_LINE_CLK);
    b->evh -= SN_LINE_CLK;
    b->clk_line += SN_LINE_CLK;
    if ((line & (SN_SOUND_LINES - 1)) == SN_SOUND_LINES - 1) { sn_spc_sync(); sn_dsp_run(sn_spc.clk); }
  }
  sn_spc_sync(); sn_dsp_run(sn_spc.clk);
  b->frame++;
}

void sn_reset(void)
{
  SnBus *b = &sn_bus;
  memset(b, 0, sizeof *b);
  memset(&sn_cpu, 0, sizeof sn_cpu);
  b->wrio = 0xFF; b->vbl = 225;
  b->htime = b->vtime = 0x1FF;
  for (int i = 0; i < 8; i++) { SnDma *d = &b->dma[i]; memset(d, 0xFF, sizeof *d); d->active = 0; d->xfer = 0; }
  sn_cart_map();
  sn_ppu_reset();
  sn_spc_reset();
  sn_dsp_reset();
  sn_dsp1_reset();
  sn_cpu_reset();
}
