/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_ppu.c: PPU registers, VRAM, CGRAM and OAM as the CPU sees them
 * ============================================================================ */
#include "snes.h"
#if SN_ESP32
#pragma GCC optimize("O3")
#endif

SN_DRAM SnPpu sn_ppu;
SN_DRAM uint32_t sn_cgq[SN_CGQ];
SN_DRAM volatile uint32_t sn_cgq_n;
SN_DRAM volatile uint8_t sn_draw_busy;
#define P (&sn_ppu)

SN_INLINE int vram_open(void)
{
  return (P->r.inidisp & 0x80) || sn_bus.line >= sn_bus.vbl;
}
SN_INLINE void wait_drawn(void) { if (SN_UNLIKELY(sn_draw_busy)) { sn_draw_wait(); P->r.vgen++; } }

static SN_IRAM uint32_t vaddr(void)
{
  uint32_t a = P->vaddr;
  switch (P->vmain >> 2 & 3) {
    case 1: a = (a & 0xFF00) | (a & 0x001F) << 3 | (a >> 5 & 7); break;
    case 2: a = (a & 0xFE00) | (a & 0x003F) << 3 | (a >> 6 & 7); break;
    case 3: a = (a & 0xFC00) | (a & 0x007F) << 3 | (a >> 7 & 7); break;
    default: break;
  }
  return (a & 0x7FFF) << 1;
}
static const SN_DRAM uint8_t vstep[4] = { 1, 32, 128, 128 };
SN_INLINE uint32_t vram16(uint32_t a) { return *(const uint16_t *)(sn_mem.vram + a); }

static SN_IRAM void prefetch(void) { P->vlatch = vram_open() ? (uint16_t)vram16(vaddr()) : 0; }

SN_IRAM void sn_ppu_vram_dma(const uint8_t *s, uint32_t n, int mode)
{
  if (mode == 3) { for (uint32_t i = 0; i < n; i++) sn_ppu_write((i & 1) ? 0x1A : 0x19, s[i]); return; }
  const uint32_t inc = vstep[P->vmain & 3];
  const int high = P->vmain >> 7;
  if (!vram_open()) {
    const uint32_t k = mode == 2 ? n >> 1 : (mode == high) ? n : 0;
    P->vaddr = (uint16_t)(P->vaddr + k * inc);
    return;
  }
  wait_drawn();
  if (mode == 2 && high && !(P->vmain & 0x0F)) {
    uint32_t a = (P->vaddr & 0x7FFF) << 1; const uint32_t w = n >> 1;
    P->vaddr = (uint16_t)(P->vaddr + w);
    while (n) { uint32_t m = 0x10000 - a; if (m > n) m = n; memcpy(sn_mem.vram + a, s, m); s += m; n -= m; a = 0; }
    return;
  }
  if (mode == 2) {
    for (; n >= 2; n -= 2, s += 2) {
      if (high) { *(uint16_t *)(sn_mem.vram + vaddr()) = (uint16_t)(s[0] | s[1] << 8); P->vaddr = (uint16_t)(P->vaddr + inc); }
      else { sn_mem.vram[vaddr()] = s[0]; P->vaddr = (uint16_t)(P->vaddr + inc); sn_mem.vram[vaddr() + 1] = s[1]; }
    }
    return;
  }
  for (; n; n--) { sn_mem.vram[vaddr() + mode] = *s++; if (mode == high) P->vaddr = (uint16_t)(P->vaddr + inc); }
}

static SN_IRAM void cg_set(uint32_t i, uint32_t c)
{
  if (P->cgram[i] == c) return;
  P->cgram[i] = (uint16_t)c;
  const uint32_t n = sn_cgq_n;
  sn_cgq[n % SN_CGQ] = i | c << 16;
  __sync_synchronize();
  sn_cgq_n = n + 1;
  P->r.ncg = n + 1;
  if (((n + 1) & (SN_CGQ / 2 - 1)) == 0) wait_drawn();
}

SN_INLINE void scroll_h(int n, uint8_t v)
{
  P->r.hofs[n] = (uint16_t)((v << 8 | (P->bglatch & ~7) | (P->bghlatch & 7)) & 0x3FF);
  P->bglatch = P->bghlatch = v;
}
SN_INLINE void scroll_v(int n, uint8_t v)
{
  P->r.vofs[n] = (uint16_t)((v << 8 | P->bglatch) & 0x3FF);
  P->bglatch = v;
}
SN_INLINE int16_t m7w(uint8_t v) { const int16_t r = (int16_t)(v << 8 | P->m7latch); P->m7latch = v; return r; }
SN_INLINE int16_t s13(int16_t v) { return (int16_t)((int16_t)(v << 3) >> 3); }
SN_INLINE int32_t mpy(void) { return P->r.m7a * (int8_t)((uint16_t)P->r.m7b >> 8); }

SN_INLINE void coldata(SnLine *r, uint32_t v)
{
  uint32_t c = r->coldata; const uint32_t i = v & 31;
  if (v & 0x20) c = (c & ~0x001Fu) | i;
  if (v & 0x40) c = (c & ~0x03E0u) | i << 5;
  if (v & 0x80) c = (c & ~0x7C00u) | i << 10;
  r->coldata = (uint16_t)c;
}

#define AT(m) (uint8_t)(offsetof(SnLine, m) + 1)
static const SN_DRAM uint8_t stored[64] = {
  [0x00] = AT(inidisp), [0x05] = AT(bgmode), [0x06] = AT(mosaic), [0x07] = AT(bgsc), [0x08] = AT(bgsc) + 1, [0x09] = AT(bgsc) + 2, [0x0A] = AT(bgsc) + 3,
  [0x0B] = AT(nba12), [0x0C] = AT(nba34), [0x1A] = AT(m7sel), [0x23] = AT(w12sel), [0x24] = AT(w34sel), [0x25] = AT(wobjsel),
  [0x26] = AT(wh), [0x27] = AT(wh) + 1, [0x28] = AT(wh) + 2, [0x29] = AT(wh) + 3, [0x2A] = AT(wbglog), [0x2B] = AT(wobjlog),
  [0x2C] = AT(tm), [0x2D] = AT(ts), [0x2E] = AT(tmw), [0x2F] = AT(tsw), [0x30] = AT(cgwsel), [0x31] = AT(cgadsub),
};

SN_IRAM void sn_ppu_write(uint32_t reg, uint8_t v)
{
  SnLine *r = &P->r;
  const uint32_t at = stored[reg];
  if (at) { ((uint8_t *)r)[at - 1] = v; return; }
  switch (reg) {
    case 0x01: r->obsel = v; P->oamdirty = 1; break;
    case 0x02: P->oamreload = (uint16_t)((P->oamreload & 0x100) | v); P->oamaddr = (uint32_t)P->oamreload << 1; goto prio;
    case 0x03: P->oamreload = (uint16_t)((P->oamreload & 0x0FF) | (v & 1) << 8); P->oamprio = v & 0x80; P->oamaddr = (uint32_t)P->oamreload << 1;
    prio: { const uint8_t f = P->oamprio ? (P->oamreload >> 1) & 0x7F : 0; if (f != r->objfirst) { r->objfirst = f; P->oamdirty = 1; } break; }
    case 0x04: {
      const uint32_t a = P->oamaddr;
      P->oamaddr = (a + 1) & 0x3FF;
      if (!(a & 1)) P->oamlatch = v;
      if (a & 0x200) { P->oam[0x200 | (a & 0x1F)] = v; P->oamdirty = 1; }
      else if (a & 1) { P->oam[a - 1] = P->oamlatch; P->oam[a] = v; P->oamdirty = 1; }
      break;
    }
    case 0x0D: r->m7h = s13(m7w(v)); scroll_h(0, v); break;
    case 0x0E: r->m7v = s13(m7w(v)); scroll_v(0, v); break;
    case 0x0F: scroll_h(1, v); break;
    case 0x10: scroll_v(1, v); break;
    case 0x11: scroll_h(2, v); break;
    case 0x12: scroll_v(2, v); break;
    case 0x13: scroll_h(3, v); break;
    case 0x14: scroll_v(3, v); break;
    case 0x15: P->vmain = v; break;
    case 0x16: P->vaddr = (uint16_t)((P->vaddr & 0xFF00) | v); prefetch(); break;
    case 0x17: P->vaddr = (uint16_t)((P->vaddr & 0x00FF) | v << 8); prefetch(); break;
    case 0x18: case 0x19:
      if (vram_open()) { wait_drawn(); sn_mem.vram[vaddr() + (reg & 1)] = v; }
      if ((P->vmain >> 7) == (reg & 1)) P->vaddr = (uint16_t)(P->vaddr + vstep[P->vmain & 3]);
      break;
    case 0x1B: r->m7a = m7w(v); break;
    case 0x1C: r->m7b = m7w(v); break;
    case 0x1D: r->m7c = m7w(v); break;
    case 0x1E: r->m7d = m7w(v); break;
    case 0x1F: r->m7x = s13(m7w(v)); break;
    case 0x20: r->m7y = s13(m7w(v)); break;
    case 0x21: P->cgaddr = v; P->cgflip = 0; break;
    case 0x22:
      if (!P->cgflip) P->cglatch = v;
      else { cg_set(P->cgaddr, P->cglatch | (uint32_t)(v & 0x7F) << 8); P->cgaddr++; }
      P->cgflip ^= 1;
      break;
    case 0x32: coldata(r, v); break;
    case 0x33: if ((r->setini ^ v) & 2) P->oamdirty = 1; r->setini = v; break;
    default: break;
  }
}

SN_INLINE void pair(uint32_t reg, uint32_t lo, uint32_t hi)
{
  SnLine *r = &P->r;
  const uint32_t w = lo | hi << 8;
  if (reg - 0x1B < 6) {
    int16_t *m = &r->m7a + (reg - 0x1B);
    *m = reg < 0x1F ? (int16_t)w : s13((int16_t)w); P->m7latch = (uint8_t)hi;
  } else if (reg - 0x0D < 8) {
    const uint32_t n = (reg - 0x0D) >> 1;
    if (reg < 0x0F) { if (reg & 1) r->m7h = s13((int16_t)w); else r->m7v = s13((int16_t)w); P->m7latch = (uint8_t)hi; }
    if (reg & 1) { r->hofs[n] = (uint16_t)(w & 0x3FF); P->bghlatch = (uint8_t)hi; } else r->vofs[n] = (uint16_t)(w & 0x3FF);
    P->bglatch = (uint8_t)hi;
  } else { sn_ppu_write(reg, (uint8_t)lo); sn_ppu_write(reg, (uint8_t)hi); }
}
SN_INLINE void one(uint32_t reg, uint8_t v)
{
  const uint32_t at = stored[reg];
  if (at) ((uint8_t *)&P->r)[at - 1] = v; else if (reg == 0x32) coldata(&P->r, v); else sn_ppu_write(reg, v);
}

SN_IRAM void sn_ppu_hdma(uint32_t reg, uint32_t mode, const uint8_t *s)
{
  switch (mode) {
    case 0: one(reg, s[0]); break;
    case 1: one(reg, s[0]); one(reg + 1, s[1]); break;
    case 2: case 6: pair(reg, s[0], s[1]); break;
    case 3: case 7: pair(reg, s[0], s[1]); pair(reg + 1, s[2], s[3]); break;
    case 4: one(reg, s[0]); one(reg + 1, s[1]); one(reg + 2, s[2]); one(reg + 3, s[3]); break;
    default: one(reg, s[0]); one(reg + 1, s[1]); one(reg, s[2]); one(reg + 1, s[3]); break;
  }
}

SN_IRAM void sn_ppu_oam_dma(const uint8_t *s, uint32_t n)
{
  uint32_t a = P->oamaddr;
  if ((a & 1) || a + n > 0x200) { for (; n; n--) sn_ppu_write(0x04, *s++); return; }
  P->oamaddr = a + n; P->oamdirty = 1;
  if (n & 1) P->oamlatch = s[n - 1]; else if (n) P->oamlatch = s[n - 2];
  memcpy(P->oam + a, s, n & ~1u);
}
SN_IRAM void sn_ppu_cg_dma(const uint8_t *s, uint32_t n)
{
  if (P->cgflip && n) { sn_ppu_write(0x22, *s++); n--; }
  for (; n >= 2; n -= 2, s += 2) { P->cglatch = s[0]; cg_set(P->cgaddr, s[0] | (uint32_t)(s[1] & 0x7F) << 8); P->cgaddr++; }
  if (n) sn_ppu_write(0x22, *s);
}

static uint8_t obj_over(void)
{
  static const uint8_t size[8][4] = { {8,8,16,16}, {8,8,32,32}, {8,8,64,64}, {16,16,32,32}, {16,16,64,64}, {32,32,64,64}, {16,32,32,64}, {16,32,32,32} };
  uint8_t f = 0;
  const int last = sn_bus.line < sn_bus.vbl ? sn_bus.line : sn_bus.vbl - 1;
  if (P->r.inidisp & 0x80) return 0;
  for (int y = 0; y < last && f != 0xC0; y++) {
    int n = 0, t = 0;
    for (int k = 0; k < 128; k++) {
      const int i = (k + P->r.objfirst) & 127;
      const uint8_t *o = P->oam + i * 4, h = P->oam[512 + (i >> 2)] >> ((i & 3) * 2) & 3;
      const uint8_t *z = size[P->r.obsel >> 5] + (h & 2);
      int x = o[0] | (h & 1) << 8; if (x >= 256) x -= 512;
      const int w = z[0]; int hh = z[1]; if (P->r.setini & 2) hh >>= 1;
      if (((y - o[1]) & 0xFF) >= hh || (x <= -w && x != -256)) continue;
      if (++n > 32) { f |= 0x40; break; }
      for (int c = 0; c < w; c += 8) if (x == -256 || (x + c > -8 && x + c < 256)) t++;
    }
    if (t > 34) f |= 0x80;
  }
  return f;
}

uint8_t sn_ppu_read(uint32_t reg)
{
  uint8_t v;
  switch (reg) {
    case 0x34: return P->mdr1 = (uint8_t)mpy();
    case 0x35: return P->mdr1 = (uint8_t)(mpy() >> 8);
    case 0x36: return P->mdr1 = (uint8_t)(mpy() >> 16);
    case 0x37:
      if (sn_bus.wrio & 0x80) {
        int32_t h = sn_h(), l = sn_bus.line;
        if (h >= SN_LINE_CLK) { h -= SN_LINE_CLK; if (++l >= SN_LINES) l = 0; }
        P->hlat = (uint16_t)(h >> 2); P->vlat = (uint16_t)l; P->latched = 0x40;
      }
      return 0x21;
    case 0x38: {
      const uint32_t a = P->oamaddr;
      P->oamaddr = (a + 1) & 0x3FF;
      return P->mdr1 = (a & 0x200) ? P->oam[0x200 | (a & 0x1F)] : P->oam[a];
    }
    case 0x39: case 0x3A:
      v = (reg & 1) ? (uint8_t)P->vlatch : (uint8_t)(P->vlatch >> 8);
      if ((P->vmain >> 7) == !(reg & 1)) { prefetch(); P->vaddr = (uint16_t)(P->vaddr + vstep[P->vmain & 3]); }
      return P->mdr1 = v;
    case 0x3B: {
      const uint16_t c = P->cgram[P->cgaddr];
      if (!P->cgflip) v = (uint8_t)c; else { v = (uint8_t)((c >> 8 & 0x7F) | (P->mdr2 & 0x80)); P->cgaddr++; }
      P->cgflip ^= 1;
      return P->mdr2 = v;
    }
    case 0x3C: v = P->hflip ? (uint8_t)((P->hlat >> 8 & 1) | (P->mdr2 & 0xFE)) : (uint8_t)P->hlat; P->hflip ^= 1; return P->mdr2 = v;
    case 0x3D: v = P->vflip ? (uint8_t)((P->vlat >> 8 & 1) | (P->mdr2 & 0xFE)) : (uint8_t)P->vlat; P->vflip ^= 1; return P->mdr2 = v;
    case 0x3E: return P->mdr1 = obj_over() | (P->mdr1 & 0x10) | 1;
    case 0x3F:
      P->hflip = P->vflip = 0;
      v = (uint8_t)((P->stat78 & 0x80) | P->latched | (P->mdr2 & 0x20) | (sn_cart.pal ? 0x10 : 0) | 3);
      if (sn_bus.wrio & 0x80) P->latched = 0;
      return P->mdr2 = v;
    default: return P->mdr1;
  }
}

void sn_ppu_reset(void)
{
  memset(P, 0, sizeof *P);
  P->r.inidisp = 0x80; P->oamdirty = 1;
  P->hlat = P->vlat = 0x1FF;
  memset(sn_mem.vram, 0, 0x10000);
  sn_cgq_n = 0;
}
