/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_spc.c: the SPC700 (the CPU of the sound)
 *
 *  The registers are in local variables. N and Z are kept as the last result (nz: Z = bits 0-7 are 0, N = bit 7 or 11),
 *  the carry as bit 8 of the last sum (cf). Loops that only wait for a timer or for the 65816 are jumped over in whole
 *  rounds (idle), so the time and every register stay the same as without it.
 * ============================================================================ */
#include "snes.h"
#if SN_ESP32
#pragma GCC optimize("O3")
#endif
#ifndef SN_SPC_ASM
#define SN_SPC_ASM SN_ESP32
#endif
#define S (&sn_spc)
enum { FC = 1, FZ = 2, FI = 4, FH = 8, FB = 16, FP = 32, FV = 64, FN = 128 };

SN_INLINE uint32_t rd16u(const uint8_t *p) {
#if SN_ESP32
  return *(const uint16_t *)p;
#else
  return p[0] | (uint32_t)p[1] << 8;
#endif
}

static SN_NOINLINE uint32_t rdw_slow(uint32_t d, uint32_t now)
{
  uint32_t v = 0;
  for (int i = 0; i < 2; i++) {
    const uint32_t a = (d & 0x100) | ((d + i) & 0xFF);
    v |= (uint32_t)((a & 0xFFF0) == 0x00F0 ? sn_spc_ioread(a, now) : sn_mem.aram[a]) << (i * 8);
  }
  return v;
}
static SN_NOINLINE void wrw_slow(uint32_t d, uint32_t v, uint32_t now)
{
  for (int i = 0; i < 2; i++, v >>= 8) {
    const uint32_t a = (d & 0x100) | ((d + i) & 0xFF);
    if ((a & 0xFFF0) == 0x00F0) sn_spc_iowrite(a, (uint8_t)v, now); else sn_mem.aram[a] = (uint8_t)v;
  }
}
static SN_NOINLINE void wr_high(uint32_t a, uint32_t v, uint32_t now)
{
  if (a < 0x100) sn_spc_iowrite(a, (uint8_t)v, now); else sn_spc_high(a, (uint8_t)v);
}

static struct { uint32_t at, end, len, timers, now, seen, a, x, y, nz, cf, psw; int kind; } idle;

static uint32_t idle_op(uint32_t op)
{
  switch (op) {
    case 0x00: case 0x5D: case 0x7D: case 0xDD: case 0xFD: case 0x60: case 0x80: return 2 | 1 << 8;
    case 0xE8: case 0x8D: case 0xCD: case 0x68: case 0xC8: case 0xAD: case 0x28: case 0x08: case 0x48: return 2 | 2 << 8;
    case 0xE4: case 0xEB: case 0xF8: case 0x64: case 0x7E: case 0x3E: case 0x24: case 0x04: case 0x44: return 3 | 2 << 8 | 1 << 12;
    case 0xE5: case 0xEC: case 0xE9: case 0x65: case 0x1E: case 0x5E: case 0x25: case 0x05: case 0x45: return 4 | 3 << 8 | 2 << 12;
    default: return 0;
  }
}
static int idle_look(uint32_t at, uint32_t end)
{
  const uint8_t *r = sn_mem.aram;
  uint32_t p = at, t = 0, tm = 0;
  while (p < end) {
    const uint32_t op = r[p], q = idle_op(op);
    uint32_t a = 0x200;
    if (q) {
      if (q >> 12 == 1) a = r[p + 1] | (idle.psw & FP ? 0x100u : 0); else if (q >> 12 == 2) a = rd16u(r + p + 1);
      t += q & 0xFF; p += q >> 8 & 15;
    } else {
      uint32_t n;
      if (op == 0x2F) { t += 4; n = 2; }
      else if ((op & 0x1F) == 0x10) { t += 4; n = 2; }
      else if (op == 0x2E || (op & 0x0F) == 3) { t += 7; n = 3; a = r[p + 1] | (idle.psw & FP ? 0x100u : 0); }
      else return 2;
      if (p + n != end) return 2;
      p = end;
    }
    if (a >= 0xF0 && a < 0xF4) return 2;
    if (a >= 0xFD && a <= 0xFF) tm |= 1u << (a - 0xFD);
  }
  if (p != end) return 2;
  idle.len = t; idle.timers = tm;
  return 1;
}
static uint32_t idle_time(uint32_t now, uint32_t n)
{
  for (int k = 0; k < 3; k++) if (S->ctl & idle.timers & 1u << k) {
    sn_spc_timer(k, now);
    if (S->tout[k]) return 0;
    const int sh = k == 2 ? 4 : 7;
    const uint32_t goal = S->tdiv[k] ? S->tdiv[k] : 256, first = ((goal - S->tcnt[k] - 1) & 0xFF) + 1, m = (((now >> sh) + first) << sh) - now - 1;
    if (m < n) n = m;
  }
  return n / idle.len * idle.len;
}
#if !SN_SPC_ASM
static SN_NOINLINE int32_t idle_skip(int32_t cyc)
{
  const uint32_t now = S->clk - (uint32_t)cyc;
  if (!idle.kind) idle.kind = idle_look(idle.at, idle.end);
  const uint32_t n = idle.kind != 1 || now - idle.now != idle.len || idle.seen != S->seen ? 0 : idle_time(now, (uint32_t)cyc);
  idle.now = now + n; idle.seen = S->seen;
  return (int32_t)n;
}
#endif

#define NOW (S->clk - (uint32_t)cyc)
#define T(n) cyc -= (n)
#define NEXT do { if (SN_UNLIKELY(cyc <= 0)) goto out; goto *tab[*pc++]; } while (0)
#define IO(a) ((uint32_t)((a) - 0xF0) < 16)
#define RD(v, a) do { const uint32_t a_ = (a); if (SN_UNLIKELY(IO(a_))) v = sn_spc_ioread(a_, NOW); else v = ram[a_]; } while (0)
#define WRD(a, v) do { const uint32_t a_ = (a); if (SN_UNLIKELY(IO(a_))) sn_spc_iowrite(a_, (uint8_t)(v), NOW); else ram[a_] = (uint8_t)(v); } while (0)
#define WR(a, v) do { const uint32_t a_ = (a); if (SN_UNLIKELY(IO(a_) || a_ >= 0xFFC0)) wr_high(a_, v, NOW); else ram[a_] = (uint8_t)(v); } while (0)
#define DP (page | *pc++)
#define DPI(i) (page | ((*pc++ + (i)) & 0xFF))
#define ABS(a) do { a = rd16u(pc); pc += 2; } while (0)
#define RDW(v, d) do { const uint32_t d_ = (d); if (SN_UNLIKELY((d_ & 0xFF) >= 0xEF)) v = rdw_slow(d_, NOW); else v = rd16u(ram + d_); } while (0)
#define PUSH(v) do { ram[0x100 | sp] = (uint8_t)(v); sp = (sp - 1) & 0xFF; } while (0)
#define POP(v) do { sp = (sp + 1) & 0xFF; v = ram[0x100 | sp]; } while (0)
#define PC16 ((uint32_t)(pc - ram))

#define OR_(l, v)  l |= v; nz = l;
#define AND_(l, v) l &= v; nz = l;
#define EOR_(l, v) l ^= v; nz = l;
#define MOV_(l, v) l = v; nz = l;
#define CMP_(l, v) { const uint32_t r_ = l + 0x100 - (v); cf = r_; nz = r_ & 0xFF; }
#define ADC_(l, v) { const uint32_t v_ = v, r_ = l + v_ + (cf >> 8 & 1); cf = r_; psw = (psw & ~(uint32_t)(FV | FH)) | (~(l ^ v_) & (l ^ r_) & 0x80) >> 1 | ((l ^ v_ ^ r_) & 0x10) >> 1; l = r_ & 0xFF; nz = l; }
#define SBC_(l, v) { const uint32_t w_ = (v) ^ 0xFF; ADC_(l, w_) }

#define ALU(h0, h1, OP, W) \
  o_##h0##4: T(3); { uint32_t v; RD(v, DP); OP(a, v) } NEXT; \
  o_##h0##5: T(4); { uint32_t v, d; ABS(d); RD(v, d); OP(a, v) } NEXT; \
  o_##h0##6: T(3); { uint32_t v; RD(v, page | x); OP(a, v) } NEXT; \
  o_##h0##7: T(6); { uint32_t v, d; RDW(d, DPI(x)); RD(v, d); OP(a, v) } NEXT; \
  o_##h0##8: T(2); { const uint32_t v = *pc++; OP(a, v) } NEXT; \
  o_##h1##4: T(4); { uint32_t v; RD(v, DPI(x)); OP(a, v) } NEXT; \
  o_##h1##5: T(5); { uint32_t v, d; ABS(d); RD(v, (d + x) & 0xFFFF); OP(a, v) } NEXT; \
  o_##h1##6: T(5); { uint32_t v, d; ABS(d); RD(v, (d + y) & 0xFFFF); OP(a, v) } NEXT; \
  o_##h1##7: T(6); { uint32_t v, d; RDW(d, DP); RD(v, (d + y) & 0xFFFF); OP(a, v) } NEXT;
#define KEEP(d, l) WRD(d, l)
#define DROP(d, l)
#define ALUM(h0, h1, OP, W) \
  o_##h0##9: T(6); { uint32_t v, d, l; RD(v, DP); d = DP; RD(l, d); OP(l, v) W(d, l); } NEXT; \
  o_##h1##8: T(5); { const uint32_t v = *pc++; uint32_t d = DP, l; RD(l, d); OP(l, v) W(d, l); } NEXT; \
  o_##h1##9: T(5); { uint32_t v, d = page | x, l; RD(v, page | y); RD(l, d); OP(l, v) W(d, l); } NEXT;

#define ASL_(l) cf = l << 1; l = cf & 0xFF; nz = l;
#define ROL_(l) cf = l << 1 | (cf >> 8 & 1); l = cf & 0xFF; nz = l;
#define LSR_(l) cf = l << 8; l >>= 1; nz = l;
#define ROR_(l) { const uint32_t c_ = cf & 0x100; cf = l << 8; l = (l | c_) >> 1; nz = l; }
#define DEC_(l) l = (l - 1) & 0xFF; nz = l;
#define INC_(l) l = (l + 1) & 0xFF; nz = l;
#define SHIFT(h0, h1, OP) \
  o_##h0##B: T(4); { uint32_t d = DP, l; RD(l, d); OP(l) WRD(d, l); } NEXT; \
  o_##h0##C: T(5); { uint32_t d, l; ABS(d); RD(l, d); OP(l) WR(d, l); } NEXT; \
  o_##h1##B: T(5); { uint32_t d = DPI(x), l; RD(l, d); OP(l) WRD(d, l); } NEXT; \
  o_##h1##C: T(2); OP(a) NEXT;

#define TAKEN(o, from) do { pc += (o); T(2); if ((o) < 0 && (o) >= -16) { back = (from); goto loop; } } while (0)
#define BRANCH(op, c) o_##op: T(2); { const int32_t o = (int8_t)*pc++; if (c) { const uint32_t f = PC16; TAKEN(o, f); } } NEXT;
#define BITS(h0, h1, n) \
  o_##h0##2: T(4); { uint32_t d = DP, l; RD(l, d); l |= 1u << n; WRD(d, l); } NEXT; \
  o_##h1##2: T(4); { uint32_t d = DP, l; RD(l, d); l &= ~(1u << n); WRD(d, l); } NEXT; \
  o_##h0##3: T(5); { uint32_t l; RD(l, DP); const int32_t o = (int8_t)*pc++; if (l >> n & 1) { const uint32_t f = PC16; TAKEN(o, f); } } NEXT; \
  o_##h1##3: T(5); { uint32_t l; RD(l, DP); const int32_t o = (int8_t)*pc++; if (!(l >> n & 1)) { const uint32_t f = PC16; TAKEN(o, f); } } NEXT;
#define TCALL(op, n) o_##op: T(8); { const uint32_t r = PC16; PUSH(r >> 8); PUSH(r); pc = ram + rd16u(ram + 0xFFDE - (n) * 2); } NEXT;
#define SETP(v) do { const uint32_t v_ = (v); psw = v_; page = v_ & FP ? 0x100 : 0; cf = v_ << 8; nz = (v_ & FZ ? 0 : 1) | (v_ & FN) << 4; } while (0)
#define GETP(v) do { v = (psw & ~(uint32_t)(FN | FZ | FC)) | (nz & 0xFF ? 0 : FZ) | (cf >> 8 & 1) | ((nz | nz >> 4) & 0x80); } while (0)

#define ROW(h) &&o_##h##0, &&o_##h##1, &&o_##h##2, &&o_##h##3, &&o_##h##4, &&o_##h##5, &&o_##h##6, &&o_##h##7, &&o_##h##8, &&o_##h##9, &&o_##h##A, &&o_##h##B, &&o_##h##C, &&o_##h##D, &&o_##h##E, &&o_##h##F

#if SN_SPC_ASM
#pragma GCC push_options
#pragma GCC optimize("Os")
static SN_NOINLINE void spc_c(void)
#else
void sn_spc_run(void)
#endif
{
  static const void *const tab[256] SN_DRAM = { ROW(0), ROW(1), ROW(2), ROW(3), ROW(4), ROW(5), ROW(6), ROW(7), ROW(8), ROW(9), ROW(A), ROW(B), ROW(C), ROW(D), ROW(E), ROW(F) };
  if (S->stopped) { S->cyc = 0; return; }
  uint8_t *const ram = sn_mem.aram;
  const uint8_t *pc = ram + S->pc;
  uint32_t a = S->a, x = S->x, y = S->y, sp = S->sp, psw, page, nz, cf, back;
  int32_t cyc = S->cyc;
  SETP(S->psw);
#if !SN_SPC_ASM
  idle.at = ~0u;
#endif
  NEXT;

loop:
#if !SN_SPC_ASM
  { const uint32_t at = PC16;
    if (at == idle.at && back == idle.end && a == idle.a && x == idle.x && y == idle.y && nz == idle.nz && cf == idle.cf && psw == idle.psw) { if (idle.kind != 2 && cyc > 0) cyc -= idle_skip(cyc); }
    else {
      if (at != idle.at || back != idle.end) { idle.at = at; idle.end = back; idle.kind = 0; }
      idle.a = a; idle.x = x; idle.y = y; idle.nz = nz; idle.cf = cf; idle.psw = psw; idle.now = NOW; idle.seen = S->seen;
    } }
#endif
  NEXT;

  ALU(0, 1, OR_, ) ALU(2, 3, AND_, ) ALU(4, 5, EOR_, ) ALU(6, 7, CMP_, ) ALU(8, 9, ADC_, ) ALU(A, B, SBC_, ) ALU(E, F, MOV_, )
  ALUM(0, 1, OR_, KEEP) ALUM(2, 3, AND_, KEEP) ALUM(4, 5, EOR_, KEEP) ALUM(6, 7, CMP_, DROP) ALUM(8, 9, ADC_, KEEP) ALUM(A, B, SBC_, KEEP)
  SHIFT(0, 1, ASL_) SHIFT(2, 3, ROL_) SHIFT(4, 5, LSR_) SHIFT(6, 7, ROR_) SHIFT(8, 9, DEC_) SHIFT(A, B, INC_)
  BITS(0, 1, 0) BITS(2, 3, 1) BITS(4, 5, 2) BITS(6, 7, 3) BITS(8, 9, 4) BITS(A, B, 5) BITS(C, D, 6) BITS(E, F, 7)
  TCALL(01, 0) TCALL(11, 1) TCALL(21, 2) TCALL(31, 3) TCALL(41, 4) TCALL(51, 5) TCALL(61, 6) TCALL(71, 7)
  TCALL(81, 8) TCALL(91, 9) TCALL(A1, 10) TCALL(B1, 11) TCALL(C1, 12) TCALL(D1, 13) TCALL(E1, 14) TCALL(F1, 15)
  BRANCH(10, !(nz & 0x880)) BRANCH(30, nz & 0x880) BRANCH(50, !(psw & FV)) BRANCH(70, psw & FV) BRANCH(90, !(cf & 0x100)) BRANCH(B0, cf & 0x100) BRANCH(D0, nz & 0xFF) BRANCH(F0, !(nz & 0xFF))

  o_2F: T(4); { const int32_t o = (int8_t)*pc++; const uint32_t f = PC16; T(-2); TAKEN(o, f); } NEXT;
  o_2E: T(5); { uint32_t l; RD(l, DP); const int32_t o = (int8_t)*pc++; if (l != a) { const uint32_t f = PC16; TAKEN(o, f); } } NEXT;
  o_DE: T(6); { uint32_t l; RD(l, DPI(x)); const int32_t o = (int8_t)*pc++; if (l != a) { pc += o; T(2); } } NEXT;
  o_6E: T(5); { uint32_t d = DP, l; RD(l, d); l = (l - 1) & 0xFF; WRD(d, l); const int32_t o = (int8_t)*pc++; if (l) { pc += o; T(2); } } NEXT;
  o_FE: T(4); { y = (y - 1) & 0xFF; const int32_t o = (int8_t)*pc++; if (y) { pc += o; T(2); } } NEXT;

  o_00: T(2); NEXT;
  o_0A: T(5); { uint32_t w, l; ABS(w); RD(l, w & 0x1FFF); cf |= l << (8 - (w >> 13)); } NEXT;
  o_2A: T(5); { uint32_t w, l; ABS(w); RD(l, w & 0x1FFF); cf |= ~l << (8 - (w >> 13)); } NEXT;
  o_4A: T(4); { uint32_t w, l; ABS(w); RD(l, w & 0x1FFF); cf &= l << (8 - (w >> 13)); } NEXT;
  o_6A: T(4); { uint32_t w, l; ABS(w); RD(l, w & 0x1FFF); cf &= ~l << (8 - (w >> 13)); } NEXT;
  o_8A: T(5); { uint32_t w, l; ABS(w); RD(l, w & 0x1FFF); cf ^= l << (8 - (w >> 13)); } NEXT;
  o_AA: T(4); { uint32_t w, l; ABS(w); RD(l, w & 0x1FFF); cf = l << (8 - (w >> 13)); } NEXT;
  o_CA: T(6); { uint32_t w, l; ABS(w); const uint32_t k = w >> 13; w &= 0x1FFF; RD(l, w); l = (l & ~(1u << k)) | (cf >> 8 & 1) << k; WRD(w, l); } NEXT;
  o_EA: T(5); { uint32_t w, l; ABS(w); const uint32_t k = w >> 13; w &= 0x1FFF; RD(l, w); l ^= 1u << k; WRD(w, l); } NEXT;

  o_0D: T(4); { uint32_t v; GETP(v); PUSH(v); } NEXT;
  o_2D: T(4); PUSH(a); NEXT;
  o_4D: T(4); PUSH(x); NEXT;
  o_6D: T(4); PUSH(y); NEXT;
  o_8E: T(4); { uint32_t v; POP(v); SETP(v); } NEXT;
  o_AE: T(4); POP(a); NEXT;
  o_CE: T(4); POP(x); NEXT;
  o_EE: T(4); POP(y); NEXT;
  o_0E: T(6); { uint32_t d, l; ABS(d); RD(l, d); nz = (a - l) & 0xFF; l |= a; WR(d, l); } NEXT;
  o_4E: T(6); { uint32_t d, l; ABS(d); RD(l, d); nz = (a - l) & 0xFF; l &= ~a; WR(d, l); } NEXT;
  o_0F: T(8); { const uint32_t r = PC16; uint32_t v; GETP(v); PUSH(r >> 8); PUSH(r); PUSH(v); psw = (psw | FB) & ~(uint32_t)FI; pc = ram + rd16u(ram + 0xFFDE); } NEXT;
  o_1A: T(6); { const uint32_t d = DP; uint32_t v; RDW(v, d); v = (v - 1) & 0xFFFF; nz = v >> 8 | ((v & 0xFF) != 0); if (SN_UNLIKELY((d & 0xFF) >= 0xEF)) wrw_slow(d, v, NOW); else { ram[d] = (uint8_t)v; ram[d + 1] = (uint8_t)(v >> 8); } } NEXT;
  o_3A: T(6); { const uint32_t d = DP; uint32_t v; RDW(v, d); v = (v + 1) & 0xFFFF; nz = v >> 8 | ((v & 0xFF) != 0); if (SN_UNLIKELY((d & 0xFF) >= 0xEF)) wrw_slow(d, v, NOW); else { ram[d] = (uint8_t)v; ram[d + 1] = (uint8_t)(v >> 8); } } NEXT;
  o_1D: T(2); DEC_(x) NEXT;
  o_3D: T(2); INC_(x) NEXT;
  o_DC: T(2); DEC_(y) NEXT;
  o_FC: T(2); INC_(y) NEXT;
  o_1E: T(4); { uint32_t v, d; ABS(d); RD(v, d); CMP_(x, v) } NEXT;
  o_3E: T(3); { uint32_t v; RD(v, DP); CMP_(x, v) } NEXT;
  o_C8: T(2); { const uint32_t v = *pc++; CMP_(x, v) } NEXT;
  o_5E: T(4); { uint32_t v, d; ABS(d); RD(v, d); CMP_(y, v) } NEXT;
  o_7E: T(3); { uint32_t v; RD(v, DP); CMP_(y, v) } NEXT;
  o_AD: T(2); { const uint32_t v = *pc++; CMP_(y, v) } NEXT;
  o_1F: T(6); { uint32_t d, l, h; ABS(d); d = (d + x) & 0xFFFF; RD(l, d); RD(h, (d + 1) & 0xFFFF); pc = ram + (l | h << 8); } NEXT;
  o_20: T(2); psw &= ~(uint32_t)FP; page = 0; NEXT;
  o_40: T(2); psw |= FP; page = 0x100; NEXT;
  o_60: T(2); cf = 0; NEXT;
  o_80: T(2); cf = 0x100; NEXT;
  o_ED: T(3); cf ^= 0x100; NEXT;
  o_E0: T(2); psw &= ~(uint32_t)(FV | FH); NEXT;
  o_A0: T(3); psw |= FI; NEXT;
  o_C0: T(3); psw &= ~(uint32_t)FI; NEXT;
  o_3F: T(8); { uint32_t d; ABS(d); const uint32_t r = PC16; PUSH(r >> 8); PUSH(r); pc = ram + d; } NEXT;
  o_4F: T(6); { const uint32_t d = 0xFF00 | *pc++, r = PC16; PUSH(r >> 8); PUSH(r); pc = ram + d; } NEXT;
  o_5F: T(3); pc = ram + rd16u(pc); NEXT;
  o_6F: T(5); { uint32_t l, h; POP(l); POP(h); pc = ram + (l | h << 8); } NEXT;
  o_7F: T(6); { uint32_t l, h; POP(l); SETP(l); POP(l); POP(h); pc = ram + (l | h << 8); } NEXT;
  o_5A: T(4); { uint32_t v; RDW(v, DP); const uint32_t r = (y << 8 | a) + 0x10000 - v; cf = r >> 8; nz = (r >> 8 & 0xFF) | ((r & 0xFF) != 0); } NEXT;
  o_7A: T(5); { uint32_t v, z; RDW(v, DP); cf = 0; { const uint32_t l = v & 0xFF; ADC_(a, l) } z = a; { const uint32_t h = v >> 8; ADC_(y, h) } nz = y | (z != 0); } NEXT;
  o_9A: T(5); { uint32_t v, z; RDW(v, DP); cf = 0x100; { const uint32_t l = v & 0xFF; SBC_(a, l) } z = a; { const uint32_t h = v >> 8; SBC_(y, h) } nz = y | (z != 0); } NEXT;
  o_BA: T(5); { uint32_t v; RDW(v, DP); a = v & 0xFF; y = v >> 8; nz = y | (a != 0); } NEXT;
  o_DA: T(5); { const uint32_t d = DP; if (SN_UNLIKELY((d & 0xFF) >= 0xEF)) wrw_slow(d, y << 8 | a, NOW); else { ram[d] = (uint8_t)a; ram[d + 1] = (uint8_t)y; } } NEXT;
  o_5D: T(2); x = a; nz = x; NEXT;
  o_7D: T(2); a = x; nz = a; NEXT;
  o_DD: T(2); a = y; nz = a; NEXT;
  o_FD: T(2); y = a; nz = y; NEXT;
  o_9D: T(2); x = sp; nz = x; NEXT;
  o_BD: T(2); sp = x; NEXT;
  o_8D: T(2); y = *pc++; nz = y; NEXT;
  o_CD: T(2); x = *pc++; nz = x; NEXT;
  o_8F: T(5); { const uint32_t v = *pc++, d = DP; WRD(d, v); } NEXT;
  o_FA: T(5); { uint32_t v; RD(v, DP); const uint32_t d = DP; WRD(d, v); } NEXT;
  o_9E: T(12); {
    const uint32_t ya = y << 8 | a;
    psw = (psw & ~(uint32_t)(FV | FH)) | (y >= x ? FV : 0) | ((y & 15) >= (x & 15) ? FH : 0);
    if (y < x * 2) { a = (ya / x) & 0xFF; y = ya % x; }
    else { const uint32_t q = ya - x * 512, d = 256 - x; a = (255 - q / d) & 0xFF; y = (x + q % d) & 0xFF; }
    nz = a; } NEXT;
  o_CF: T(9); { const uint32_t v = y * a; a = v & 0xFF; y = v >> 8; nz = y; } NEXT;
  o_9F: T(5); a = (a >> 4 | a << 4) & 0xFF; nz = a; NEXT;
  o_DF: T(3); if ((cf & 0x100) || a > 0x99) { a = (a + 0x60) & 0xFF; cf = 0x100; } if ((psw & FH) || (a & 15) > 9) a = (a + 6) & 0xFF; nz = a; NEXT;
  o_BE: T(3); if (!(cf & 0x100) || a > 0x99) { a = (a - 0x60) & 0xFF; cf = 0; } if (!(psw & FH) || (a & 15) > 9) a = (a - 6) & 0xFF; nz = a; NEXT;
  o_AF: T(4); WRD(page | x, a); x = (x + 1) & 0xFF; NEXT;
  o_BF: T(4); RD(a, page | x); x = (x + 1) & 0xFF; nz = a; NEXT;
  o_C4: T(4); { const uint32_t d = DP; WRD(d, a); } NEXT;
  o_C5: T(5); { uint32_t d; ABS(d); WR(d, a); } NEXT;
  o_C6: T(4); WRD(page | x, a); NEXT;
  o_C7: T(7); { uint32_t d; RDW(d, DPI(x)); WR(d, a); } NEXT;
  o_D4: T(5); { const uint32_t d = DPI(x); WRD(d, a); } NEXT;
  o_D5: T(6); { uint32_t d; ABS(d); d = (d + x) & 0xFFFF; WR(d, a); } NEXT;
  o_D6: T(6); { uint32_t d; ABS(d); d = (d + y) & 0xFFFF; WR(d, a); } NEXT;
  o_D7: T(7); { uint32_t d; RDW(d, DP); d = (d + y) & 0xFFFF; WR(d, a); } NEXT;
  o_D8: T(4); { const uint32_t d = DP; WRD(d, x); } NEXT;
  o_C9: T(5); { uint32_t d; ABS(d); WR(d, x); } NEXT;
  o_D9: T(5); { const uint32_t d = DPI(y); WRD(d, x); } NEXT;
  o_CB: T(4); { const uint32_t d = DP; WRD(d, y); } NEXT;
  o_CC: T(5); { uint32_t d; ABS(d); WR(d, y); } NEXT;
  o_DB: T(5); { const uint32_t d = DPI(x); WRD(d, y); } NEXT;
  o_E9: T(4); { uint32_t d; ABS(d); RD(x, d); nz = x; } NEXT;
  o_F8: T(3); RD(x, DP); nz = x; NEXT;
  o_F9: T(4); RD(x, DPI(y)); nz = x; NEXT;
  o_EB: T(3); RD(y, DP); nz = y; NEXT;
  o_EC: T(4); { uint32_t d; ABS(d); RD(y, d); nz = y; } NEXT;
  o_FB: T(4); RD(y, DPI(x)); nz = y; NEXT;
  o_EF: o_FF: S->stopped = 1; cyc = 0; NEXT;

out:
  S->cyc = cyc; S->a = a; S->x = x; S->y = y; S->sp = sp; S->pc = PC16 & 0xFFFF;
  { uint32_t v; GETP(v); S->psw = v; }
}

#if SN_SPC_ASM
#pragma GCC pop_options
#include <stddef.h>
_Static_assert(offsetof(SnSpc, pc) == 20 && offsetof(SnSpc, psw) == 24 && offsetof(SnSpc, clk) == 28 && offsetof(SnSpc, in) == 40 && offsetof(SnSpc, out) == 44 && offsetof(SnSpc, dspaddr) == 48, "snes_spcx.S");
uint32_t sn_spcx_run(SnSpc *s, uint8_t *ram, const uint8_t *no);
static SN_NOINLINE int look(uint32_t end, uint32_t len)
{
  if (S->pc != idle.at || end != idle.end || ((S->psw ^ idle.psw) & FP)) { idle.at = S->pc; idle.end = end; idle.psw = S->psw; idle.kind = idle_look(idle.at, end); }
  if (idle.kind == 1 && len == idle.len) S->cyc -= (int32_t)idle_time(S->clk - (uint32_t)S->cyc, (uint32_t)S->cyc);
  return idle.kind == 2;
}
void sn_spc_run(void)
{
  const uint8_t *no = NULL;
  if (S->stopped) { S->cyc = 0; return; }
  idle.at = ~0u;
  while (S->cyc > 0) {
    const uint32_t r = sn_spcx_run(S, sn_mem.aram, no);
    if (!r) return;
    if (r != 1) { no = look(r >> 8 & 0xFFFF, r >> 24) ? sn_mem.aram + S->pc : NULL; continue; }
    const int32_t rest = S->cyc - 1;
    S->cyc = 1; S->clk -= (uint32_t)rest;
    spc_c();
    S->clk += (uint32_t)rest;
    if (S->stopped) { S->cyc = 0; return; }
    S->cyc += rest;
  }
}
#endif
