/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_dsp1.c: the DSP-1, the calculator in some cartridges (Mode 7 in perspective, rotations, distances)
 *
 *  The chip is a small processor with a program of its own. Here the answers of that program are calculated directly, in
 *  the same steps of 16 bits, so that the last bit is the same too. They are there at once (the chip takes 3 to 120 us).
 *  The steps of the program were found out by Overload, The Dumper, neviksti and Andreas Naive. The tables below are
 *  made from formulas, they are not the data ROM of the chip.
 * ============================================================================ */
#include "snes.h"
#if SN_ESP32
#pragma GCC optimize("O2")
#endif

SnDsp1 sn_dsp1;

typedef int32_t s32;
typedef struct { s32 c, e; } Flt;
typedef struct { s32 s, c; } Turn;

#define MUL(a, b) ((s32)(a) * (s32)(b) >> 15)
#define S16(x) ((s32)(int16_t)(x))

SN_INLINE int lead(s32 v)
{
#if SN_ESP32
  int n;
  __asm__("nsa %0, %1" : "=a"(n) : "a"(v));
  return n;
#else
  return __builtin_clrsb(v);
#endif
}

SN_INLINE Flt norm(s32 v, s32 e)
{
  const uint32_t q = (uint32_t)v << 16;
  int n = lead((s32)q);
  if (n > 15) n = 15;
  return (Flt){ (s32)(q << n) >> 16, e - n };
}

SN_INLINE Flt norm31(uint32_t v)
{
  const uint32_t q = v << 1;
  int n = lead((s32)q);
  if (n > 30) n = 30;
  return (Flt){ (s32)(q << n) >> 16, n };
}

SN_INLINE s32 fixed(Flt f)
{
  if (f.e > 0) return f.c > 0 ? 0x7FFF : f.c < 0 ? -0x7FFF : 0;
  return f.e > -16 ? f.c >> -f.e : 0;
}

SN_INLINE s32 guess(s32 x)
{
  const s32 g = (s32)((0x20000000u + ((uint32_t)x >> 1)) / (uint32_t)x);
  return g > 0x7FFF ? 0x7FFF : g;
}

static Flt inverse(s32 c, s32 e)
{
  if (!c) return (Flt){ 0x7FFF, 0x2F };
  const s32 neg = c >> 31;
  if (c < -0x7FFF) c = -0x7FFF;
  c = (c ^ neg) - neg;
  const int n = lead(c) - 16;
  c <<= n; e = 1 - e + n;
  if (c == 0x4000) return neg ? (Flt){ -0x4000, e + 1 } : (Flt){ 0x7FFF, e };
  s32 i = guess(c & ~0x7F);
  i = S16((i + MUL(-i, MUL(c, i))) * 2);
  i = S16((i + MUL(-i, MUL(c, i))) * 2);
  return (Flt){ (i ^ neg) - neg, e };
}

static const int16_t quarter[65] = {
  0, 804, 1607, 2410, 3211, 4011, 4808, 5602, 6392, 7179, 7961, 8739, 9512, 10278, 11039, 11793,
  12539, 13278, 14010, 14732, 15446, 16151, 16846, 17530, 18204, 18868, 19519, 20159, 20787, 21403, 22005, 22594,
  23170, 23732, 24279, 24812, 25330, 25832, 26319, 26790, 27245, 27684, 28106, 28511, 28898, 29269, 29621, 29956,
  30273, 30572, 30852, 31114, 31357, 31581, 31785, 31971, 32138, 32285, 32413, 32521, 32610, 32679, 32728, 32758,
  32767 };

static Turn turn(s32 a)
{
  if (a == -0x8000) return (Turn){ 0, -0x8000 };
  const s32 neg = a >> 31, p = (a ^ neg) - neg, k = p >> 8;
  const s32 t = (p & 0xFF) * 205888 >> 16;
  const s32 s0 = quarter[k <= 64 ? k : 128 - k], c0 = k <= 64 ? quarter[64 - k] : -quarter[k - 64];
  s32 s = s0 + MUL(t, c0), c = c0 - MUL(t, s0);
  if (s > 0x7FFF) s = 0x7FFF;
  if (c < -0x8000) c = -0x7FFF;
  return (Turn){ (s ^ neg) - neg, c };
}

static const int16_t root[49] = {
  16383, 16887, 17377, 17853, 18317, 18769, 19211, 19643, 20065, 20479, 20884, 21282, 21673, 22056, 22434, 22804,
  23169, 23529, 23882, 24231, 24575, 24914, 25248, 25578, 25904, 26226, 26544, 26858, 27168, 27475, 27779, 28079,
  28377, 28671, 28962, 29250, 29535, 29818, 30098, 30375, 30650, 30923, 31193, 31461, 31726, 31989, 32250, 32510,
  32767 };
SN_INLINE s32 node(s32 n) { return n >= 16 ? root[n - 16] : guess(0x4000 + 0x80 * (112 + n)); }

static s32 distance(uint32_t v)
{
  if (!v) return 0;
  const Flt f = norm31(v);
  const s32 c = f.c >> (f.e & 1), n = c >> 9, lo = node(n), step = node(n + 1) - lo;
  s32 r = (step * (c & 0x1FF) >> 9) + lo;
  if (sn_cart.chip_old && (n & 1)) r -= step;
  return S16(r) >> (f.e >> 1);
}

static void spin(int16_t *a, int16_t *b, s32 angle)
{
  const Turn t = turn(angle);
  const s32 x = *a, y = *b;
  *a = (int16_t)(MUL(y, t.s) + MUL(x, t.c));
  *b = (int16_t)(MUL(y, t.c) - MUL(x, t.s));
}

static void attitude(int16_t *m, const int16_t *w)
{
  const Turn z = turn(w[1]), y = turn(w[2]), x = turn(w[3]);
  const s32 h = w[0] >> 1, hs = MUL(h, z.s), hc = MUL(h, z.c);
  m[0] = (int16_t)MUL(hc, y.c);
  m[3] = (int16_t)-MUL(hs, y.c);
  m[6] = (int16_t)MUL(h, y.s);
  m[1] = (int16_t)(MUL(hs, x.c) + MUL(MUL(hc, x.s), y.s));
  m[4] = (int16_t)(MUL(hc, x.c) - MUL(MUL(hs, x.s), y.s));
  m[7] = (int16_t)-MUL(MUL(h, x.s), y.c);
  m[2] = (int16_t)(MUL(hs, x.s) - MUL(MUL(hc, x.c), y.s));
  m[5] = (int16_t)(MUL(hc, x.s) + MUL(MUL(hs, x.c), y.s));
  m[8] = (int16_t)MUL(MUL(h, x.c), y.c);
}

static void change(const int16_t *m, int16_t *w, int back)
{
  const s32 a = w[0], b = w[1], c = w[2];
  const int one = back ? 1 : 3, next = back ? 3 : 1;
  for (int i = 0; i < 3; i++, m += one) w[i] = (int16_t)(MUL(m[0], a) + MUL(m[next], b) + MUL(m[2 * next], c));
}

static void gyrate(int16_t *w)
{
  const Turn y = turn(w[2]), x = turn(w[1]);
  const Flt sec = inverse(x.c, 0);
  const uint32_t uc = (uint32_t)(w[3] * y.c), fs = (uint32_t)(w[4] * y.s);
  Flt f = norm31(uc - fs);
  const s32 rz = w[0] + fixed(norm(MUL(f.c, sec.c), sec.e - f.e));
  const s32 rx = w[1] + MUL(w[3], y.s) + MUL(w[4], y.c);
  f = norm31(uc + fs);
  const Flt sn = norm(x.s, sec.e - f.e);
  const s32 ry = w[2] + fixed(norm(-MUL(f.c, MUL(sec.c, sn.c)), sn.e)) + w[5];
  w[0] = (int16_t)rz; w[1] = (int16_t)rx; w[2] = (int16_t)ry;
}

static const int16_t steep[16] = {
  0x38B4, 0x38B7, 0x38BA, 0x38BE, 0x38C0, 0x38C4, 0x38C7, 0x38CA, 0x38CE, 0x38D0, 0x38D4, 0x38D7, 0x38DA, 0x38DD, 0x38E0, 0x38E4 };

static void view(SnDsp1 *d)
{
  int16_t *const w = d->w;
  const s32 far = w[3], les = w[4], zen = w[6];
  const Turn a = turn(w[5]), z = turn(zen);
  int16_t eye[3];
  d->as = (int16_t)a.s; d->ac = (int16_t)a.c; d->zs = (int16_t)z.s;
  d->toeye[0] = (int16_t)MUL(z.s, -a.s); d->toeye[1] = (int16_t)MUL(z.s, a.c); d->toeye[2] = (int16_t)MUL(z.c, 0x7FFF);
  d->right[0] = (int16_t)MUL(a.c, 0x7FFF); d->right[1] = (int16_t)MUL(a.s, 0x7FFF);
  d->up[0] = (int16_t)MUL(z.c, -a.s); d->up[1] = (int16_t)MUL(z.c, a.c); d->up[2] = (int16_t)MUL(-z.s, 0x7FFF);
  for (int i = 0; i < 3; i++) {
    eye[i] = (int16_t)(w[i] + MUL(far, d->toeye[i]));
    d->mid[i] = (int16_t)(eye[i] - MUL(les, d->toeye[i]));
  }
  Flt f = norm(les, 0);
  d->les = (int16_t)les; d->lesc = (int16_t)f.c; d->lese = (int16_t)f.e;
  f = norm(eye[2], 0);
  d->hc = (int16_t)f.c; d->he = (int16_t)f.e;
  s32 max = steep[-f.e], lim = zen;
  if (zen < 0) { max = -max; if (lim < max + 1) lim = max + 1; }
  else if (lim > max) lim = max;
  const Turn q = turn(lim);
  Flt sec = inverse(q.c, 0);
  d->s1c = (int16_t)sec.c; d->s1e = (int16_t)sec.e;
  f = norm(MUL(f.c, sec.c), f.e + sec.e);
  const s32 r = S16(MUL(fixed(f), q.s));
  d->cx = (int16_t)(eye[0] + MUL(r, a.s)); d->cy = (int16_t)(eye[1] - MUL(r, a.c));
  s32 vof = 0, cosine = q.c;
  if (zen != lim || zen == max) {
    s32 t = S16((zen == -0x8000 ? -0x7FFF : zen) - max);
    if (t >= 0) t--;
    t = S16(~(t << 2));
    s32 c = S16(MUL(S16(MUL(t, 0x14AC)), t) + 0x6488);
    vof = -MUL(MUL(c, t), les);
    c = S16(MUL(t, t));
    t = S16(MUL(c, 0x0A26) + 0x277A);
    cosine = S16(cosine + MUL(MUL(c, t), cosine));
  }
  d->voff = (int16_t)MUL(les, cosine);
  f = inverse(q.s, 0);
  sec = norm(d->voff, f.e);
  f = norm(MUL(sec.c, f.c), sec.e);
  if (f.c == -0x8000) { f.c = -0x4000; f.e++; }
  f.c = -f.c;
  w[0] = (int16_t)vof; w[1] = (int16_t)fixed(f); w[2] = d->cx; w[3] = d->cy;
  sec = inverse(cosine, 0);
  d->s2c = (int16_t)sec.c; d->s2e = (int16_t)sec.e;
}

static void raster(SnDsp1 *d)
{
  int16_t *const w = d->w;
  const Flt f = inverse(S16(MUL(d->line, d->zs) + d->voff), 7);
  const s32 c = S16(MUL(f.c, d->hc)), e = f.e + d->he;
  const s32 across = fixed(norm(c, e)), away = fixed(norm(MUL(c, d->s2c), e + d->s2e));
  w[0] = (int16_t)MUL(across, d->ac); w[1] = (int16_t)MUL(away, -d->as);
  w[2] = (int16_t)MUL(across, d->as); w[3] = (int16_t)MUL(away, d->ac);
}

static void target(SnDsp1 *d)
{
  int16_t *const w = d->w;
  const s32 h = w[0], v = w[1];
  const Flt f = inverse(S16(MUL(v, d->zs) + d->voff), 8);
  const s32 c = S16(MUL(f.c, d->hc)), e = f.e + d->he;
  const s32 across = S16(MUL(fixed(norm(c, e)), S16(h * 256))), away = S16(MUL(fixed(norm(MUL(c, d->s1c), e + d->s1e)), S16(v * 256)));
  w[0] = (int16_t)(d->cx + MUL(across, d->ac) + MUL(away, -d->as));
  w[1] = (int16_t)(d->cy - MUL(across, d->as) + MUL(away, d->ac));
}

static void project(SnDsp1 *d)
{
  int16_t *const w = d->w;
  Flt p[3];
  s32 e = 31, q[3];
  for (int i = 0; i < 3; i++) { p[i] = norm31((uint32_t)(w[i] - d->mid[i])); if (p[i].e < e) e = p[i].e; }
  for (int i = 0; i < 3; i++) {
    const s32 c = p[i].c >> 1, n = p[i].e - e;
    q[i] = !n ? MUL(c, 0x7FFF) : n < 16 ? c >> n : 0;
  }
  e = 17 - e;
  s32 depth = S16(-MUL(q[0], d->toeye[0]) - MUL(q[1], d->toeye[1]) - MUL(q[2], d->toeye[2]));
  depth = e >= 0 ? (s32)((uint32_t)depth << e) : depth >> -e;
  if (depth == -1) depth = 0;
  Flt f = norm31((uint32_t)(uint16_t)d->les + (uint32_t)(depth >> 1));
  const s32 shift = d->lese - (15 - f.e);
  f = inverse(f.c, 0);
  const s32 size = S16(MUL(f.c, d->lesc));
  s32 v = S16(MUL(q[0], d->right[0]) + MUL(q[1], d->right[1]));
  w[0] = (int16_t)fixed(norm(MUL(v, size), shift + e));
  v = S16(MUL(q[0], d->up[0]) + MUL(q[1], d->up[1]) + MUL(q[2], d->up[2]));
  w[1] = (int16_t)fixed(norm(MUL(v, size), shift + e));
  w[2] = (int16_t)fixed(norm(size, f.e + shift - 7));
}

static void calculate(SnDsp1 *d)
{
  int16_t *const w = d->w;
  const uint32_t up = d->cmd >> 4;
  int16_t *const m = d->m[up == 3 ? 0 : up];
  const s32 a = w[0], b = w[1], c = w[2];
  switch (d->cmd & 15) {
    case 0x0:
      if (up & 1) { const Flt f = inverse(a, b); w[0] = (int16_t)f.c; w[1] = (int16_t)f.e; }
      else w[0] = (int16_t)(MUL(a, b) + (s32)(up >> 1));
      break;
    case 0x1: case 0x5: attitude(m, w); break;
    case 0x2: view(d); break;
    case 0x3: change(m, w, 0); break;
    case 0x4:
      if (up & 1) gyrate(w);
      else { const Turn t = turn(a); w[0] = (int16_t)MUL(t.s, b); w[1] = (int16_t)MUL(t.c, b); }
      break;
    case 0x6: project(d); break;
    case 0x8: {
      uint32_t q = (uint32_t)(a * a) + (uint32_t)(b * b) + (uint32_t)(c * c);
      if (up == 0) { q <<= 1; w[0] = (int16_t)q; w[1] = (int16_t)(q >> 16); }
      else if (up == 2) w[0] = (int16_t)distance(q);
      else { q -= (uint32_t)(w[3] * w[3]); w[0] = (int16_t)(((s32)q >> 15) + (s32)(up >> 1)); }
      break;
    }
    case 0x9: case 0xD: change(m, w, 1); break;
    case 0xA: d->line = w[0]; raster(d); break;
    case 0xB: w[0] = (int16_t)((a * m[0] + b * m[3] + c * m[6]) >> 15); break;
    case 0xC:
      if (up & 1) { spin(&w[3], &w[4], a); spin(&w[5], &w[3], b); spin(&w[4], &w[5], c); w[0] = w[3]; w[1] = w[4]; w[2] = w[5]; }
      else { spin(&w[1], &w[2], a); w[0] = w[1]; w[1] = w[2]; }
      break;
    case 0xE: target(d); break;
    default: w[0] = up == 2 ? 0x100 + !sn_cart.chip_old : 0; break;
  }
}

enum { COMMAND, PARAMETERS, RESULTS };
#define RQM 0x80
#define DRS 0x10
#define DRC 0x04

static const uint8_t words[64] = {
  0x21, 0x40, 0x74, 0x33, 0x22, 0x40, 0x33, 0x11, 0x32, 0x33, 0x14, 0x31, 0x32, 0x33, 0x22, 0x11,
  0x22, 0x40, 0x74, 0x33, 0x63, 0x40, 0x33, 0x1F, 0x41, 0x33, 0x14, 0x31, 0x63, 0x33, 0x22, 0x1F,
  0x21, 0x40, 0x74, 0x33, 0x22, 0x40, 0x33, 0x11, 0x31, 0x33, 0x14, 0x31, 0x32, 0x33, 0x22, 0x11,
  0x22, 0x40, 0x74, 0x33, 0x63, 0x40, 0x33, 0x1F, 0x41, 0x33, 0x14, 0x31, 0x63, 0x33, 0x22, 0x1F };

void sn_dsp1_reset(void)
{
  memset(&sn_dsp1, 0, sizeof sn_dsp1);
  sn_dsp1.sr = RQM | DRC; sn_dsp1.dr = 0x80;
}

static void moved(SnDsp1 *d)
{
  if (d->phase == COMMAND) {
    const uint32_t c = d->dr & 0xFF;
    if (c < 64) { d->cmd = (uint8_t)c; d->n = 0; d->phase = PARAMETERS; d->sr = RQM; }
    return;
  }
  if ((d->sr ^= DRS) & DRS) return;
  const uint32_t k = words[d->cmd];
  if (d->phase == PARAMETERS) {
    d->w[d->n++] = (int16_t)d->dr;
    if (d->n < k >> 4) return;
    calculate(d);
    d->phase = RESULTS; d->n = 0;
    if (!(k & 15)) goto done;
  } else {
    d->n++;
    if ((k & 15) == 15) { if (d->n >= 1024) goto done; return; }
    if (d->n >= (k & 15)) {
      if ((d->cmd & 15) != 0xA || d->dr == 0x8000) goto done;
      d->line++; raster(d); d->n = 0;
    }
  }
  d->dr = (uint16_t)d->w[d->n];
  return;
done:
  d->dr = 0x80; d->phase = COMMAND; d->sr = RQM | DRC;
}

uint8_t sn_dsp1_read(uint32_t a, uint8_t open)
{
  SnDsp1 *d = &sn_dsp1;
  if ((a & sn_cart.chip_mask) != sn_cart.chip_at) return open;
  if (a & sn_cart.chip_sr) return d->sr;
  const uint8_t v = (uint8_t)((d->sr & DRS) ? d->dr >> 8 : d->dr);
  moved(d);
  return v;
}

void sn_dsp1_write(uint32_t a, uint8_t v)
{
  SnDsp1 *d = &sn_dsp1;
  if ((a & sn_cart.chip_mask) != sn_cart.chip_at || (a & sn_cart.chip_sr)) return;
  if (d->sr & DRS) d->dr = (uint16_t)((d->dr & 0x00FF) | v << 8); else d->dr = (uint16_t)((d->dr & 0xFF00) | v);
  moved(d);
}
