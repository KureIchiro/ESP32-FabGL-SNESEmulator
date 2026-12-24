/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_cpu.c: 65C816, one instruction at a time with every bus cycle in its place
 *              (the fast core hands over what is rare: emulation mode, decimal mode, I/O, ...)
 * ============================================================================ */
#include "snes.h"

SN_DRAM SnCore sn_core;
#define C (&sn_cpu)
#define IO (C->cyc += 6)
#define RD(a) sn_rd8(a)
#define WR(a, v) sn_wr8(a, (uint8_t)(v))
#define M8 (C->p & SN_FM)
#define X8 (C->p & SN_FX)
#define FLAG(f, on) (C->p = (on) ? (C->p | (f)) : (C->p & ~(uint32_t)(f)))

static uint32_t f8(void) { const uint32_t v = RD(C->pb | C->pc); C->pc = (C->pc + 1) & 0xFFFF; return v; }
static uint32_t f16(void) { const uint32_t v = f8(); return v | f8() << 8; }
static void nz8(uint32_t v) { C->p = (C->p & ~(SN_FN | SN_FZ)) | (v & 0x80) | ((v & 0xFF) ? 0 : SN_FZ); }
static void nz16(uint32_t v) { C->p = (C->p & ~(SN_FN | SN_FZ)) | (v >> 8 & 0x80) | ((v & 0xFFFF) ? 0 : SN_FZ); }

static void push(uint32_t v)
{
  WR(C->s, v);
  C->s = C->e ? 0x100 | ((C->s - 1) & 0xFF) : (C->s - 1) & 0xFFFF;
}
static uint32_t pull(void)
{
  C->s = C->e ? 0x100 | ((C->s + 1) & 0xFF) : (C->s + 1) & 0xFFFF;
  return RD(C->s);
}
static void push16(uint32_t v) { push(v >> 8); push(v); }
static uint32_t pull16(void) { const uint32_t v = pull(); return v | pull() << 8; }

static uint32_t rdw(uint32_t a, int d) { const uint32_t v = RD(a); return v | (uint32_t)RD(d ? (a + 1) & 0xFFFF : (a + 1) & 0xFFFFFF) << 8; }
static void wrw(uint32_t a, uint32_t v, int d) { WR(a, v); WR(d ? (a + 1) & 0xFFFF : (a + 1) & 0xFFFFFF, v >> 8); }

static uint32_t dp(void) { const uint32_t o = f8(); if (C->d & 0xFF) IO; return (C->d + o) & 0xFFFF; }
static uint32_t dpi(uint32_t i)
{
  const uint32_t o = f8();
  if (C->d & 0xFF) IO;
  IO;
  if (C->e && !(C->d & 0xFF)) return C->d | ((o + i) & 0xFF);
  return (C->d + o + i) & 0xFFFF;
}
static uint32_t ptr16(uint32_t a)
{
  const uint32_t v = RD(a);
  return v | (uint32_t)RD(C->e && !(C->d & 0xFF) ? (a & 0xFF00) | ((a + 1) & 0xFF) : (a + 1) & 0xFFFF) << 8;
}
static uint32_t ptr24(uint32_t a) { uint32_t v = RD(a); v |= (uint32_t)RD((a + 1) & 0xFFFF) << 8; return v | (uint32_t)RD((a + 2) & 0xFFFF) << 16; }
static uint32_t index_(uint32_t b, uint32_t i, int w)
{
  if (w || !X8 || ((b ^ (b + i)) & 0xFF00)) IO;
  return (C->db + b + i) & 0xFFFFFF;
}
static uint32_t ab(void) { return C->db | f16(); }
static uint32_t abi(uint32_t i, int w) { return index_(f16(), i, w); }
static uint32_t lo_(void) { const uint32_t v = f16(); return v | f8() << 16; }
static uint32_t lox(void) { return (lo_() + C->x) & 0xFFFFFF; }
static uint32_t ind(void) { return C->db | ptr16(dp()); }
static uint32_t indx(void) { return C->db | ptr16(dpi(C->x)); }
static uint32_t indy(int w) { return index_(ptr16(dp()), C->y, w); }
static uint32_t inl(void) { return ptr24(dp()); }
static uint32_t inly(void) { return (ptr24(dp()) + C->y) & 0xFFFFFF; }
static uint32_t sr(void) { const uint32_t o = f8(); IO; return (C->s + o) & 0xFFFF; }
static uint32_t sry(void) { const uint32_t a = sr(); uint32_t v = RD(a); v |= (uint32_t)RD((a + 1) & 0xFFFF) << 8; IO; return (C->db + v + C->y) & 0xFFFFFF; }

static void adc(uint32_t v)
{
  uint32_t r, c = C->p & 1;
  if (M8) {
    const uint32_t a = C->a & 0xFF; v &= 0xFF;
    if (!(C->p & SN_FD)) r = a + v + c;
    else {
      r = (a & 15) + (v & 15) + c; if (r > 9) r += 6;
      r = (a & 0xF0) + (v & 0xF0) + (r > 15 ? 16 : 0) + (r & 15);
    }
    FLAG(SN_FV, ~(a ^ v) & (a ^ r) & 0x80);
    if ((C->p & SN_FD) && r > 0x9F) r += 0x60;
    FLAG(SN_FC, r > 0xFF); nz8(r);
    C->a = (C->a & 0xFF00) | (r & 0xFF);
  } else {
    const uint32_t a = C->a;
    if (!(C->p & SN_FD)) r = a + v + c;
    else {
      r = (a & 15) + (v & 15) + c; if (r > 9) r += 6;
      r = (a & 0xF0) + (v & 0xF0) + (r > 15 ? 16 : 0) + (r & 15); if (r > 0x9F) r += 0x60;
      r = (a & 0xF00) + (v & 0xF00) + (r > 0xFF ? 0x100 : 0) + (r & 0xFF); if (r > 0x9FF) r += 0x600;
      r = (a & 0xF000) + (v & 0xF000) + (r > 0xFFF ? 0x1000 : 0) + (r & 0xFFF);
    }
    FLAG(SN_FV, ~(a ^ v) & (a ^ r) & 0x8000);
    if ((C->p & SN_FD) && r > 0x9FFF) r += 0x6000;
    FLAG(SN_FC, r > 0xFFFF); nz16(r);
    C->a = r & 0xFFFF;
  }
}
static void sbc(uint32_t v)
{
  int32_t r; const uint32_t c = C->p & 1;
  if (M8) {
    const uint32_t a = C->a & 0xFF; v = ~v & 0xFF;
    if (!(C->p & SN_FD)) r = (int32_t)(a + v + c);
    else {
      r = (int32_t)((a & 15) + (v & 15) + c); if (r <= 15) r -= 6;
      r = (int32_t)((a & 0xF0) + (v & 0xF0)) + (r > 15 ? 16 : 0) + (r & 15);
    }
    FLAG(SN_FV, ~(a ^ v) & (a ^ (uint32_t)r) & 0x80);
    if ((C->p & SN_FD) && r <= 0xFF) r -= 0x60;
    FLAG(SN_FC, r > 0xFF); nz8((uint32_t)r);
    C->a = (C->a & 0xFF00) | ((uint32_t)r & 0xFF);
  } else {
    const uint32_t a = C->a; v = ~v & 0xFFFF;
    if (!(C->p & SN_FD)) r = (int32_t)(a + v + c);
    else {
      r = (int32_t)((a & 15) + (v & 15) + c); if (r <= 15) r -= 6;
      r = (int32_t)((a & 0xF0) + (v & 0xF0)) + (r > 15 ? 16 : 0) + (r & 15); if (r <= 0xFF) r -= 0x60;
      r = (int32_t)((a & 0xF00) + (v & 0xF00)) + (r > 0xFF ? 0x100 : 0) + (r & 0xFF); if (r <= 0xFFF) r -= 0x600;
      r = (int32_t)((a & 0xF000) + (v & 0xF000)) + (r > 0xFFF ? 0x1000 : 0) + (r & 0xFFF);
    }
    FLAG(SN_FV, ~(a ^ v) & (a ^ (uint32_t)r) & 0x8000);
    if ((C->p & SN_FD) && r <= 0xFFFF) r -= 0x6000;
    FLAG(SN_FC, r > 0xFFFF); nz16((uint32_t)r);
    C->a = (uint32_t)r & 0xFFFF;
  }
}
static void cmp_(uint32_t r, uint32_t v, int b8)
{
  if (b8) { r &= 0xFF; v &= 0xFF; FLAG(SN_FC, r >= v); nz8(r - v); }
  else { FLAG(SN_FC, r >= v); nz16(r - v); }
}

static void alu(int op, uint32_t v)
{
  if (op == 3) { adc(v); return; }
  if (op == 7) { sbc(v); return; }
  if (op == 6) { cmp_(C->a, v, M8); return; }
  uint32_t r = op == 0 ? C->a | v : op == 1 ? C->a & v : op == 2 ? C->a ^ v : v;
  if (M8) { C->a = (C->a & 0xFF00) | (r & 0xFF); nz8(r); } else { C->a = r & 0xFFFF; nz16(r); }
}
static void acc(int op, uint32_t a, int d)
{
  if (op == 4) { if (M8) WR(a, C->a); else wrw(a, C->a, d); return; }
  alu(op, M8 ? RD(a) : rdw(a, d));
}

static uint32_t rmwop(int op, uint32_t v, int b8)
{
  const uint32_t top = b8 ? 0x80 : 0x8000, mask = b8 ? 0xFF : 0xFFFF, c = C->p & 1;
  uint32_t r = v;
  switch (op) {
    case 0: FLAG(SN_FC, v & top); r = v << 1; break;
    case 1: FLAG(SN_FC, v & top); r = v << 1 | c; break;
    case 2: FLAG(SN_FC, v & 1); r = v >> 1; break;
    case 3: FLAG(SN_FC, v & 1); r = v >> 1 | (c ? top : 0); break;
    case 6: r = v - 1; break;
    case 7: r = v + 1; break;
    case 8: FLAG(SN_FZ, !(v & C->a & mask)); return v | (C->a & mask);
    default: FLAG(SN_FZ, !(v & C->a & mask)); return v & ~C->a & mask;
  }
  r &= mask;
  if (b8) nz8(r); else nz16(r);
  return r;
}
static void rmw(int op, uint32_t a, int d)
{
  if (M8) { const uint32_t v = RD(a); IO; WR(a, rmwop(op, v, 1)); }
  else {
    uint32_t v = rdw(a, d); IO; v = rmwop(op, v, 0);
    WR(d ? (a + 1) & 0xFFFF : (a + 1) & 0xFFFFFF, v >> 8); WR(a, v);
  }
}
static void rmwa(int op)
{
  IO;
  if (M8) C->a = (C->a & 0xFF00) | rmwop(op, C->a & 0xFF, 1); else C->a = rmwop(op, C->a, 0);
}
static void bit(uint32_t v)
{
  if (M8) { FLAG(SN_FZ, !(v & C->a & 0xFF)); C->p = (C->p & ~(SN_FN | SN_FV)) | (v & 0xC0); }
  else { FLAG(SN_FZ, !(v & C->a)); C->p = (C->p & ~(SN_FN | SN_FV)) | (v >> 8 & 0xC0); }
}
static void ldx(uint32_t *r, uint32_t v) { if (X8) nz8(v); else nz16(v); *r = v; }
static uint32_t xrd(uint32_t a, int d) { return X8 ? RD(a) : rdw(a, d); }
static void xwr(uint32_t a, uint32_t v, int d) { if (X8) WR(a, v); else wrw(a, v, d); }
static void inx(uint32_t *r, uint32_t n) { IO; if (X8) { *r = (*r + n) & 0xFF; nz8(*r); } else { *r = (*r + n) & 0xFFFF; nz16(*r); } }
static void ta(uint32_t v) { IO; if (M8) { C->a = (C->a & 0xFF00) | (v & 0xFF); nz8(v); } else { C->a = v; nz16(v); } }
static void tx(uint32_t *r, uint32_t v) { IO; if (X8) { *r = v & 0xFF; nz8(v); } else { *r = v; nz16(v); } }

static void setp(uint32_t v, int late)
{
  if (C->e) v |= SN_FM | SN_FX;
  if ((C->p & SN_FI) && !(v & SN_FI) && C->irq) C->stop = late ? 2 : 1;
  C->p = v;
  if (v & SN_FX) { C->x &= 0xFF; C->y &= 0xFF; }
}

static void branch(int on)
{
  const int32_t o = (int8_t)f8();
  if (!on) return;
  IO;
  const uint32_t t = (C->pc + o) & 0xFFFF;
  if (C->e && ((t ^ C->pc) & 0xFF00)) IO;
  C->pc = t;
}

static void interrupt(uint32_t native, uint32_t emu, int brk)
{
  if (!C->e) push(C->pb >> 16);
  push16(C->pc);
  push(C->e ? (brk ? C->p | 0x10 : C->p & ~0x10u) : C->p);
  C->p = (C->p | SN_FI) & ~SN_FD;
  C->pb = 0;
  const uint32_t v = C->e ? emu : native;
  C->pc = RD(v); C->pc |= (uint32_t)RD(v + 1) << 8;
}
static void outside(uint32_t native, uint32_t emu) { RD(C->pb | C->pc); IO; interrupt(native, emu, 0); }

static void block(int step)
{
  const uint32_t dst = f8() << 16, src = f8() << 16;
  C->db = dst;
  const uint32_t v = RD(src | C->x);
  WR(dst | C->y, v);
  IO; IO;
  if (X8) { C->x = (C->x + step) & 0xFF; C->y = (C->y + step) & 0xFF; } else { C->x = (C->x + step) & 0xFFFF; C->y = (C->y + step) & 0xFFFF; }
  C->a = (C->a - 1) & 0xFFFF;
  if (C->a != 0xFFFF) C->pc = (C->pc - 3) & 0xFFFF;
}

void sn_cpu_step(void)
{
  const uint32_t op = f8();
#ifdef SN_STEP_HOOK
  SN_STEP_HOOK(op);
#endif
  const int g = (int)(op >> 5);
  switch (op & 0x1F) {
    case 0x01: { const uint32_t a = indx(); acc(g, a, 0); return; }
    case 0x03: { const uint32_t a = sr(); acc(g, a, 1); return; }
    case 0x05: { const uint32_t a = dp(); acc(g, a, 1); return; }
    case 0x07: { const uint32_t a = inl(); acc(g, a, 0); return; }
    case 0x09: if (g == 4) break; alu(g, M8 ? f8() : f16()); return;
    case 0x0D: { const uint32_t a = ab(); acc(g, a, 0); return; }
    case 0x0F: { const uint32_t a = lo_(); acc(g, a, 0); return; }
    case 0x11: { const uint32_t a = indy(g == 4); acc(g, a, 0); return; }
    case 0x12: { const uint32_t a = ind(); acc(g, a, 0); return; }
    case 0x13: { const uint32_t a = sry(); acc(g, a, 0); return; }
    case 0x15: { const uint32_t a = dpi(C->x); acc(g, a, 1); return; }
    case 0x17: { const uint32_t a = inly(); acc(g, a, 0); return; }
    case 0x19: { const uint32_t a = abi(C->y, g == 4); acc(g, a, 0); return; }
    case 0x1D: { const uint32_t a = abi(C->x, g == 4); acc(g, a, 0); return; }
    case 0x1F: { const uint32_t a = lox(); acc(g, a, 0); return; }
    case 0x06: if (g == 4 || g == 5) break; { const uint32_t a = dp(); rmw(g, a, 1); return; }
    case 0x0E: if (g == 4 || g == 5) break; { const uint32_t a = ab(); rmw(g, a, 0); return; }
    case 0x16: if (g == 4 || g == 5) break; { const uint32_t a = dpi(C->x); rmw(g, a, 1); return; }
    case 0x1E: if (g == 4 || g == 5) break; { const uint32_t a = abi(C->x, 1); rmw(g, a, 0); return; }
    case 0x0A: if (g >= 4) break; rmwa(g); return;
    case 0x10: {
      static const uint8_t f[4] = { SN_FN, SN_FV, SN_FC, SN_FZ };
      branch(((C->p & f[g >> 1]) != 0) == (g & 1)); return;
    }
    default: break;
  }
  switch (op) {
    case 0x00: f8(); interrupt(0xFFE6, 0xFFFE, 1); break;
    case 0x02: f8(); interrupt(0xFFE4, 0xFFF4, 1); break;
    case 0x04: { const uint32_t a = dp(); rmw(8, a, 1); break; }
    case 0x0C: { const uint32_t a = ab(); rmw(8, a, 0); break; }
    case 0x14: { const uint32_t a = dp(); rmw(9, a, 1); break; }
    case 0x1C: { const uint32_t a = ab(); rmw(9, a, 0); break; }
    case 0x1A: rmwa(7); break;
    case 0x3A: rmwa(6); break;
    case 0x08: IO; push(C->p); break;
    case 0x28: IO; IO; setp(pull(), 1); break;
    case 0x0B: IO; push16(C->d); break;
    case 0x2B: IO; IO; C->d = pull16(); nz16(C->d); break;
    case 0x4B: IO; push(C->pb >> 16); break;
    case 0x8B: IO; push(C->db >> 16); break;
    case 0xAB: { IO; IO; const uint32_t v = pull(); C->db = v << 16; nz8(v); break; }
    case 0x48: IO; if (M8) push(C->a); else push16(C->a); break;
    case 0x68: IO; IO; if (M8) { const uint32_t v = pull(); C->a = (C->a & 0xFF00) | v; nz8(v); } else { C->a = pull16(); nz16(C->a); } break;
    case 0xDA: IO; if (X8) push(C->x); else push16(C->x); break;
    case 0x5A: IO; if (X8) push(C->y); else push16(C->y); break;
    case 0xFA: IO; IO; ldx(&C->x, X8 ? pull() : pull16()); break;
    case 0x7A: IO; IO; ldx(&C->y, X8 ? pull() : pull16()); break;
    case 0xF4: push16(f16()); break;
    case 0xD4: { const uint32_t a = dp(); uint32_t v = RD(a); v |= (uint32_t)RD((a + 1) & 0xFFFF) << 8; push16(v); break; }
    case 0x62: { const uint32_t o = f16(); IO; push16((C->pc + o) & 0xFFFF); break; }
    case 0x18: IO; C->p &= ~SN_FC; break;
    case 0x38: IO; C->p |= SN_FC; break;
    case 0x58: IO; setp(C->p & ~SN_FI, 1); break;
    case 0x78: IO; C->p |= SN_FI; break;
    case 0xB8: IO; C->p &= ~SN_FV; break;
    case 0xD8: IO; C->p &= ~SN_FD; break;
    case 0xF8: IO; C->p |= SN_FD; break;
    case 0xC2: { const uint32_t v = f8(); IO; setp(C->p & ~v, 1); break; }
    case 0xE2: { const uint32_t v = f8(); IO; setp(C->p | v, 1); break; }
    case 0xFB: {
      IO;
      const uint32_t c = C->p & 1, e = C->e;
      C->e = c; FLAG(SN_FC, e);
      if (c) { C->p |= SN_FM | SN_FX; C->x &= 0xFF; C->y &= 0xFF; C->s = 0x100 | (C->s & 0xFF); }
      break;
    }
    case 0x20: { const uint32_t t = f16(); IO; push16((C->pc - 1) & 0xFFFF); C->pc = t; break; }
    case 0x22: {
      const uint32_t t = f16(); push(C->pb >> 16); IO;
      const uint32_t b = RD(C->pb | C->pc);
      push16(C->pc); C->pb = b << 16; C->pc = t; break;
    }
    case 0xFC: {
      uint32_t t = f8(); push16(C->pc); t |= f8() << 8; IO;
      t = (t + C->x) & 0xFFFF;
      const uint32_t v = RD(C->pb | t); C->pc = v | (uint32_t)RD(C->pb | ((t + 1) & 0xFFFF)) << 8; break;
    }
    case 0x60: IO; IO; C->pc = (pull16() + 1) & 0xFFFF; IO; break;
    case 0x6B: { IO; IO; const uint32_t v = pull16(); C->pb = pull() << 16; C->pc = (v + 1) & 0xFFFF; break; }
    case 0x40: {
      IO; IO;
      const uint32_t p = pull(), v = pull16();
      if (!C->e) C->pb = pull() << 16;
      C->pc = v; setp(p, 0); break;
    }
    case 0x4C: C->pc = f16(); break;
    case 0x5C: { const uint32_t v = lo_(); C->pc = v & 0xFFFF; C->pb = v & 0xFF0000; break; }
    case 0x6C: { const uint32_t t = f16(), v = RD(t); C->pc = v | (uint32_t)RD((t + 1) & 0xFFFF) << 8; break; }
    case 0x7C: { uint32_t t = f16(); IO; t = (t + C->x) & 0xFFFF; const uint32_t v = RD(C->pb | t); C->pc = v | (uint32_t)RD(C->pb | ((t + 1) & 0xFFFF)) << 8; break; }
    case 0xDC: { const uint32_t t = f16(), v = ptr24(t); C->pc = v & 0xFFFF; C->pb = v & 0xFF0000; break; }
    case 0x80: branch(1); break;
    case 0x82: { const uint32_t o = f16(); IO; C->pc = (C->pc + o) & 0xFFFF; break; }
    case 0x24: { const uint32_t a = dp(); bit(M8 ? RD(a) : rdw(a, 1)); break; }
    case 0x2C: { const uint32_t a = ab(); bit(M8 ? RD(a) : rdw(a, 0)); break; }
    case 0x34: { const uint32_t a = dpi(C->x); bit(M8 ? RD(a) : rdw(a, 1)); break; }
    case 0x3C: { const uint32_t a = abi(C->x, 0); bit(M8 ? RD(a) : rdw(a, 0)); break; }
    case 0x89: { const uint32_t v = M8 ? f8() : f16(); FLAG(SN_FZ, !(v & C->a & (M8 ? 0xFF : 0xFFFF))); break; }
    case 0x64: { const uint32_t a = dp(); if (M8) WR(a, 0); else wrw(a, 0, 1); break; }
    case 0x74: { const uint32_t a = dpi(C->x); if (M8) WR(a, 0); else wrw(a, 0, 1); break; }
    case 0x9C: { const uint32_t a = ab(); if (M8) WR(a, 0); else wrw(a, 0, 0); break; }
    case 0x9E: { const uint32_t a = abi(C->x, 1); if (M8) WR(a, 0); else wrw(a, 0, 0); break; }
    case 0x84: { const uint32_t a = dp(); xwr(a, C->y, 1); break; }
    case 0x8C: { const uint32_t a = ab(); xwr(a, C->y, 0); break; }
    case 0x94: { const uint32_t a = dpi(C->x); xwr(a, C->y, 1); break; }
    case 0x86: { const uint32_t a = dp(); xwr(a, C->x, 1); break; }
    case 0x8E: { const uint32_t a = ab(); xwr(a, C->x, 0); break; }
    case 0x96: { const uint32_t a = dpi(C->y); xwr(a, C->x, 1); break; }
    case 0xA0: ldx(&C->y, X8 ? f8() : f16()); break;
    case 0xA4: { const uint32_t a = dp(); ldx(&C->y, xrd(a, 1)); break; }
    case 0xAC: { const uint32_t a = ab(); ldx(&C->y, xrd(a, 0)); break; }
    case 0xB4: { const uint32_t a = dpi(C->x); ldx(&C->y, xrd(a, 1)); break; }
    case 0xBC: { const uint32_t a = abi(C->x, 0); ldx(&C->y, xrd(a, 0)); break; }
    case 0xA2: ldx(&C->x, X8 ? f8() : f16()); break;
    case 0xA6: { const uint32_t a = dp(); ldx(&C->x, xrd(a, 1)); break; }
    case 0xAE: { const uint32_t a = ab(); ldx(&C->x, xrd(a, 0)); break; }
    case 0xB6: { const uint32_t a = dpi(C->y); ldx(&C->x, xrd(a, 1)); break; }
    case 0xBE: { const uint32_t a = abi(C->y, 0); ldx(&C->x, xrd(a, 0)); break; }
    case 0xC0: cmp_(C->y, X8 ? f8() : f16(), X8); break;
    case 0xC4: { const uint32_t a = dp(); cmp_(C->y, xrd(a, 1), X8); break; }
    case 0xCC: { const uint32_t a = ab(); cmp_(C->y, xrd(a, 0), X8); break; }
    case 0xE0: cmp_(C->x, X8 ? f8() : f16(), X8); break;
    case 0xE4: { const uint32_t a = dp(); cmp_(C->x, xrd(a, 1), X8); break; }
    case 0xEC: { const uint32_t a = ab(); cmp_(C->x, xrd(a, 0), X8); break; }
    case 0xE8: inx(&C->x, 1); break;
    case 0xC8: inx(&C->y, 1); break;
    case 0xCA: inx(&C->x, 0xFFFF); break;
    case 0x88: inx(&C->y, 0xFFFF); break;
    case 0xAA: tx(&C->x, C->a); break;
    case 0xA8: tx(&C->y, C->a); break;
    case 0xBA: tx(&C->x, C->s); break;
    case 0x9B: tx(&C->y, C->x); break;
    case 0xBB: tx(&C->x, C->y); break;
    case 0x8A: ta(C->x); break;
    case 0x98: ta(C->y); break;
    case 0x9A: IO; C->s = C->e ? 0x100 | (C->x & 0xFF) : C->x; break;
    case 0x1B: IO; C->s = C->e ? 0x100 | (C->a & 0xFF) : C->a; break;
    case 0x3B: IO; C->a = C->s; nz16(C->a); break;
    case 0x5B: IO; C->d = C->a; nz16(C->a); break;
    case 0x7B: IO; C->a = C->d; nz16(C->a); break;
    case 0xEB: IO; IO; C->a = (C->a >> 8 | C->a << 8) & 0xFFFF; nz8(C->a); break;
    case 0x54: block(1); break;
    case 0x44: block(-1); break;
    case 0xEA: IO; break;
    case 0x42: f8(); break;
    case 0xCB: IO; IO; C->wai = 1; break;
    case 0xDB: IO; IO; C->wai = 2; break;
    default: break;
  }
}

int sn_cpu_events(void)
{
  if (C->wai) {
    if (C->wai == 2 || !(C->nmi | C->irq)) { C->cyc = 0; return 1; }
    C->wai = 0; C->cyc += 6; C->stop = 1;
  }
  if (C->stop) {
    if (C->stop == 2) { C->stop = 1; sn_cpu_step(); return 1; }
    if (C->dma) return 1;
    C->stop = 0;
    if (C->nmi) { C->nmi = 0; outside(0xFFEA, 0xFFFA); return 1; }
    if (C->irq && !(C->p & SN_FI)) { outside(0xFFEE, 0xFFFE); return 1; }
  }
  return 0;
}

#ifndef SN_CPU_FAST
void sn_cpu_sync(void) {}
void sn_cpu_run(void)
{
  while (C->cyc < 0) {
    if (C->wai | C->stop) { if (sn_cpu_events()) { if (C->dma) return; continue; } }
    sn_cpu_step();
  }
}
#else
#if SN_ESP32 || defined(__XTENSA__)
_Static_assert(offsetof(SnCpu, dph) == 20 && offsetof(SnCpu, lowh) == 60 && offsetof(SnCpu, lh) == 88 && offsetof(SnCpu, d) == 124 && sizeof(SnCpu) == 160, "gen_cpux.py has these numbers");
#endif
extern const uint32_t sn_cpux_tab[4][256];
int sn_cpux_run(void);

static SN_IRAM void pack(void)
{
  const uint32_t m = (C->tab - (uint32_t)(uintptr_t)sn_cpux_tab) >> 10;
  uint32_t p = C->p | m << 4 | C->cf | ((C->nz >> 31) << 7) | (((uint32_t)C->v >> 31) << 6);
  if (!(C->nz << 1)) p |= SN_FZ;
  C->p = p;
  if (m & 2) C->a |= C->b << 8;
  C->s = C->sph - C->lowh;
  C->pc = (C->pch - C->pcb) & 0xFFFF;
  C->fast = 0;
}

static SN_IRAM int unpack(void)
{
  const uint32_t p = C->p, a = C->pb | C->pc, e = sn_map[a >> 13];
  if (C->e || (p & SN_FD) || C->s - 0x100 >= 0x1F00 || (e & SN_MAP_R)) return 0;
  if ((C->pc & 0x1F00) == 0x1F00 && C->pc < 0xE000 && sn_map[(a >> 13) + 1] != e) return 0;
  C->pch = (e << 3) + a + 1; C->pcb = C->pch - C->pc;
  C->slow = (e >> 28) & 2;
  C->nz = (p & SN_FN) << 24 | (~p >> 1 & 1);
  C->cf = p & 1; C->v = (int32_t)(p << 25);
  C->tab = (uint32_t)(uintptr_t)sn_cpux_tab + ((p >> 4 & 3) << 10);
  C->p = p & SN_FI;
  C->b = C->a >> 8;
  if (p & SN_FM) C->a &= 0xFF;
  C->sph = C->lowh + C->s;
  C->dph = C->d <= 0x1F00 ? C->lowh + C->d : 0;
  C->dlx = (C->d & 0xFF) ? 6 : 0;
  C->fast = 1;
  return 1;
}
SN_IRAM void sn_cpu_sync(void) { if (C->fast) pack(); }

static int loop_waits(void)
{
  uint32_t pc = C->pc;
  for (int k = 0; k < 8; k++) {
    uint8_t c[4];
    for (int i = 0; i < 4; i++) { const uint32_t a = C->pb | ((pc + i) & 0xFFFF), e = sn_map[a >> 13]; if (e & SN_MAP_R) return 0; c[i] = *SN_PTR(e, a); }
    const uint32_t imm_m = (C->p & SN_FM) ? 2 : 3, imm_x = (C->p & SN_FX) ? 2 : 3;
    uint32_t n, ad = ~0u;
    switch (c[0]) {
      case 0x10: case 0x30: case 0x50: case 0x70: case 0x90: case 0xB0: case 0xD0: case 0xF0: case 0x80:
        n = 2; if (((pc + 2 + (int8_t)c[1]) & 0xFFFF) == C->pc) return 1;
        break;
      case 0xA5: case 0xA4: case 0xA6: case 0xC5: case 0xC4: case 0xE4: case 0x24: case 0x25: case 0x05: n = 2; ad = (C->d + c[1]) & 0xFFFF; break;
      case 0xAD: case 0xAC: case 0xAE: case 0xCD: case 0xCC: case 0xEC: case 0x2C: case 0x2D: case 0x0D: n = 3; ad = C->db | c[1] | (uint32_t)c[2] << 8; break;
      case 0xAF: case 0xCF: case 0x2F: case 0x0F: n = 4; ad = c[1] | (uint32_t)c[2] << 8 | (uint32_t)c[3] << 16; break;
      case 0xA9: case 0xC9: case 0x89: case 0x29: case 0x09: n = imm_m; break;
      case 0xA0: case 0xA2: case 0xC0: case 0xE0: n = imm_x; break;
      case 0xEA: case 0x18: case 0x38: case 0xAA: case 0xA8: case 0x8A: case 0x98: n = 1; break;
      default: return 0;
    }
    if (ad != ~0u && ((sn_map[ad >> 13] & SN_MAP_R) || (ad & 0x1FFF) == 0x1FFF)) return 0;
    pc = (pc + n) & 0xFFFF;
  }
  return 0;
}

SN_IRAM void sn_cpu_run(void)
{
  while (C->cyc < 0) {
    if (C->wai | C->stop) { sn_cpu_sync(); if (sn_cpu_events()) { if (C->dma) return; continue; } }
    if (C->fast) { if (C->sph - C->lowh - 0x100 >= 0x1F00) pack(); }
    if (!C->fast && !unpack()) { sn_cpu_step(); continue; }
    const int r = sn_cpux_run();
    if (!r) return;
    if (r == 4) continue;
    pack();
    if (r == 1) sn_cpu_step();
    else if (r == 2) C->ln = loop_waits() ? 15u : (uint32_t)-100;
  }
}
#endif

void sn_cpu_reset(void)
{
  memset(C, 0, sizeof *C);
  C->lowh = SN_UNHOST(sn_mem.wram_lo);
  C->e = 1; C->p = SN_FM | SN_FX | SN_FI;
  C->s = 0x1FF;
  C->pc = sn_dma_rd(0xFFFC) | (uint32_t)sn_dma_rd(0xFFFD) << 8;
}
