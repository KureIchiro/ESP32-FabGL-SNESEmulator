/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_draw.c: drawing of a line (see snes_draw.h)
 * ============================================================================ */
#include "snes_draw.h"
#if SN_ESP32
#pragma GCC optimize("O3")
#endif

#define K1 0x11111111u
#define KE 0x0F0F0F0Fu
#define FIELDS 0x01F07C1Fu
#define GUARD  0x02008020u

uint8_t sn_dither = 1;
static uint32_t *spread;
static uint32_t (*objbits)[4];
static SnObj *objs;
static uint8_t objlow, objhigh;

#define V16(a) (*(const uint16_t *)(sn_mem.vram + ((a) & 0xFFFE)))
#if SN_ESP32
#define TILE(a) SN_UNHOST(sn_mem.vram + (a))
#define TILEP(t) ((const uint8_t *)(t))
#define SPREAD(f) SN_UNHOST(spread + (f) * 256)
#define SPREADP(s) ((const uint32_t *)(s))
#else
#define TILE(a) (a)
#define TILEP(t) (sn_mem.vram + (t))
#define SPREAD(f) ((f) * 256)
#define SPREADP(s) (spread + (s))
#endif
#ifndef SN_DRAW_ASM
#if defined(__XTENSA__)
#define SN_DRAW_ASM 1
#else
#define SN_DRAW_ASM 0
#endif
#endif

SN_INLINE uint32_t solid(uint32_t c) { c |= c >> 1; c |= c >> 2; c &= K1; return (c << 4) - c; }
SN_INLINE uint32_t funnel(uint32_t hi, uint32_t lo, int sh) { return sh ? lo >> sh | hi << (32 - sh) : lo; }

static const uint8_t kbright[16] = { 0, 2, 3, 5, 7, 8, 10, 12, 13, 15, 17, 18, 20, 22, 23, 25 };
static const uint8_t kdith[4] = { 32, 160, 224, 96 };

SN_INLINE uint32_t expand(uint32_t c) { return (c & 0x1F) | (c & 0x3E0) << 5 | (c & 0x7C00) << 10; }
#define SYNC4 0xC0C0C0C0u
#define LEV2  0x03030303u
SN_INLINE uint32_t vga4(const uint32_t *l, uint32_t x) { return (l[x & 63] & LEV2) + ((l[x >> 10 & 63] & LEV2) << 2) + ((l[x >> 20 & 63] & LEV2) << 4); }

SN_INLINE void colour(SnDraw *d, uint32_t i, uint32_t c)
{
  const uint32_t x = expand(c);
  d->cg[i] = (uint16_t)c; d->cgx[i] = x; d->v[i] = vga4(d->lev[0], x) + SYNC4;
}

static void levels(SnDraw *d, uint32_t bright)
{
  uint32_t w[32];
  const uint32_t k = kbright[bright];
  for (uint32_t i = 0; i < 32; i++) {
    w[i] = SYNC4;
    for (int p = 0; p < 4; p++) w[i] |= ((i * k + (sn_dither ? kdith[p] : 128u)) >> 8 & 3) << (p * 8);
  }
  for (int i = 0; i < 64; i++) {
    const int s = i > 31 ? 31 : i, m = i > 32 ? i - 32 : 0;
    d->lev[0][i] = w[s]; d->lev[1][i] = w[m]; d->lev[2][i] = w[i >> 1]; d->lev[3][i] = w[m >> 1];
  }
}

SN_INLINE void colours(SnDraw *d, const SnLine *r)
{
  const uint8_t b = r->inidisp & 15;
  uint32_t n = d->ncg;
  if (b != d->bright || d->dither != sn_dither) {
    d->bright = b; d->dither = sn_dither;
    levels(d, b);
    for (; n != r->ncg; n++) { const uint32_t q = sn_cgq[n % SN_CGQ]; d->cg[q & 0xFF] = (uint16_t)(q >> 16); }
    for (uint32_t i = 0; i < 256; i++) colour(d, i, d->cg[i]);
  } else for (; n != r->ncg; n++) { const uint32_t q = sn_cgq[n % SN_CGQ]; colour(d, q & 0xFF, q >> 16); }
  d->ncg = n;
}

void sn_draw_sync(SnDraw *d, uint32_t ncg)
{
  for (uint32_t i = 0; i < 256; i++) if (d->cg[i] != sn_ppu.cgram[i]) colour(d, i, sn_ppu.cgram[i]);
  d->ncg = ncg;
  for (int n = 0; n < 4; n++) d->list[n].key = 0;
}

static void span(uint32_t *m, int l, int r, int inv)
{
  const uint32_t in = inv ? 0 : ~0u;
  for (int i = 0; i < 32; i++) m[i] = ~in;
  if (l > r) return;
  const int a = l >> 3, b = r >> 3;
  const uint32_t ma = ~0u << ((l & 7) * 4), mb = ~0u >> (28 - (r & 7) * 4);
  if (a == b) { m[a] ^= ma & mb; return; }
  m[a] ^= ma; m[b] ^= mb;
  for (int i = a + 1; i < b; i++) m[i] = in;
}
static void window(const SnLine *r, int n, uint32_t *m)
{
  const uint32_t sel = (uint32_t)((n < 2 ? r->w12sel : n < 4 ? r->w34sel : r->wobjsel) >> ((n & 1) * 4)) & 15;
  const uint32_t lg = (uint32_t)(n < 4 ? r->wbglog >> (n * 2) : r->wobjlog >> ((n - 4) * 2)) & 3;
  if (!(sel & 10)) { memset(m, 0, 128); return; }
  if (!(sel & 8)) { span(m, r->wh[0], r->wh[1], sel & 1); return; }
  if (!(sel & 2)) { span(m, r->wh[2], r->wh[3], sel >> 2 & 1); return; }
  uint32_t t[32];
  span(m, r->wh[0], r->wh[1], sel & 1); span(t, r->wh[2], r->wh[3], sel >> 2 & 1);
  for (int i = 0; i < 32; i++) m[i] = lg == 0 ? m[i] | t[i] : lg == 1 ? m[i] & t[i] : lg == 2 ? m[i] ^ t[i] : ~(m[i] ^ t[i]);
}
static void windows(SnDraw *d, const SnLine *r)
{
  uint32_t k0, k1, k2;
  memcpy(&k0, &r->w12sel, 4); memcpy(&k1, r->wh, 4); k2 = r->wobjlog;
  if (k0 == d->winkey[0] && k1 == d->winkey[1] && k2 == d->winkey[2]) return;
  d->winkey[0] = k0; d->winkey[1] = k1; d->winkey[2] = k2;
  for (int n = 0; n < 6; n++) window(r, n, d->win[n]);
}

static const uint8_t osize[8][4] = { {8,8,16,16}, {8,8,32,32}, {8,8,64,64}, {16,16,32,32}, {16,16,64,64}, {32,32,64,64}, {16,32,32,64}, {16,32,32,32} };

void sn_draw_objs(void)
{
  const SnLine *r = &sn_ppu.r;
  const uint8_t *oam = sn_ppu.oam;
  memset(objbits, 0, 240 * 16);
  objlow = 255; objhigh = 0;
  for (uint32_t k = 0; k < 128; k++) {
    const uint32_t i = (k + r->objfirst) & 127;
    const uint8_t *o = oam + i * 4, h = oam[512 + (i >> 2)] >> ((i & 3) * 2) & 3, *z = osize[r->obsel >> 5] + (h & 2);
    SnObj *q = &objs[k];
    int x = o[0] | (h & 1) << 8; if (x >= 256) x -= 512;
    int hh = z[1]; if (r->setini & 2) hh >>= 1;
    if (x <= -z[0] && x != -256) continue;
    const uint32_t y = o[1];
    q->x = (int16_t)x; q->y = (uint8_t)y; q->h = z[1]; q->w = z[0]; q->at = o[3];
    uint32_t base = (uint32_t)(r->obsel & 7) << 14;
    if (o[3] & 1) base += (uint32_t)((r->obsel >> 3 & 3) + 1) << 13;
    q->base = (uint16_t)(base + o[2] * 32u);
    uint32_t *b = &objbits[0][k >> 5]; const uint32_t bit = 0x80000000u >> (k & 31);
    for (int n = 0; n < hh; n++) {
      const uint32_t l = (y + n) & 0xFF;
      if (l < 240) { b[l * 4] |= bit; if (l < objlow) objlow = (uint8_t)l; if (l > objhigh) objhigh = (uint8_t)l; }
    }
  }
  sn_ppu.oamdirty = 0;
}

SN_INLINE void obj_tile(SnDraw *d, int x, uint32_t p, uint32_t pal, uint32_t pr)
{
  const int w = (x + 8) >> 3, sh = (x & 7) * 4;
  uint32_t *l = d->ol[pr];
  const uint32_t m = solid(p);
  { const uint32_t lo = m << sh, n = lo & ~(d->ol[0][w] | d->ol[1][w] | d->ol[2][w] | d->ol[3][w]);
    if (n) { l[w] |= n; d->oc[w] |= p << sh & n; d->oa[w] |= pal & n; } }
  if (sh) { const uint32_t hi = m >> (32 - sh), n = hi & ~(d->ol[0][w + 1] | d->ol[1][w + 1] | d->ol[2][w + 1] | d->ol[3][w + 1]);
    if (n) { l[w + 1] |= n; d->oc[w + 1] |= p >> (32 - sh) & n; d->oa[w + 1] |= pal & n; } }
}

static void obj_line(SnDraw *d, const SnLine *r, int y)
{
  d->objs = 0;
  if (y < objlow || y > objhigh) return;
  const uint32_t *b = objbits[y];
  if (!(b[0] | b[1] | b[2] | b[3])) return;
  uint8_t q[32]; int n = 0, tiles = 0;
  for (int k = 0; k < 4; k++) for (uint32_t v = b[k]; v && n < 32; ) { const int i = __builtin_clz(v); v &= ~(0x80000000u >> i); q[n++] = (uint8_t)(k * 32 + i); }
  int from = n, cut = 0;
  while (from > 0 && !cut) {
    const SnObj *o = &objs[q[from - 1]];
    int t = o->w >> 3;
    if (o->x != -256) { if (o->x < 0) t -= (-o->x) >> 3; else if (o->x > 256 - o->w) t = (256 - o->x + 7) >> 3; }
    if (tiles + t > 34) { cut = 34 - tiles; if (!cut) break; }
    tiles += t; from--;
  }
  memset(d->oc, 0, sizeof d->oc + sizeof d->oa + sizeof d->ol);
  int w0 = 36, w1 = 0;
  for (int i = from; i < n; i++) {
    const SnObj *o = &objs[q[i]];
    int row = (y - o->y) & 0xFF, left = i == from && cut ? cut : 99;
    if (r->setini & 2) row = row * 2 + r->field;
    if (o->at & 0x80) row = o->w == o->h ? o->h - 1 - row : row ^ (o->w - 1);
    const uint32_t base = o->base, bank = base & 0xE000, tr = ((base & 0x1FFF) + (uint32_t)(row >> 3) * 0x200) & 0x1E00;
    const uint32_t col = base & 0x1E0, pal = (8 + (o->at >> 1 & 7)) * K1, pr = o->at >> 4 & 3, fl = o->at & 0x40;
    const uint32_t *sp = spread + (fl ? 256 : 0);
    { const int l = o->x <= -8 ? 0 : (o->x + 8) >> 3, h = (o->x + o->w + 7) >> 3; if (l < w0) w0 = l; if (h > w1) w1 = h; }
    for (int c = 0; c < o->w; c += 8) {
      const int x = o->x + c;
      if (x <= -8 || x >= 256) { if (o->x == -256 && x < 0) { if (--left == 0) break; } continue; }
      const uint32_t cc = fl ? (uint32_t)(o->w - 8 - c) : (uint32_t)c, a = bank | tr | ((col + cc * 4) & 0x1E0) | (uint32_t)(row & 7) << 1;
      const uint32_t w0 = V16(a), w1 = V16(a + 16);
      if (w0 | w1) obj_tile(d, x, sp[w0 & 0xFF] + sp[w0 >> 8] * 2 + sp[w1 & 0xFF] * 4 + sp[w1 >> 8] * 8, pal, pr);
      if (--left == 0) break;
    }
    d->objs |= 1 << pr;
  }
  if (w0 < 1) w0 = 1;
  if (w1 > 32) w1 = 32;
  d->ow0 = (uint8_t)(w0 - 1); d->ow1 = (uint8_t)(w1 > w0 - 1 ? w1 : w0 - 1);
}

static const uint8_t bppt[8][4] = { {2,2,2,2}, {4,4,2,0}, {4,4,0,0}, {8,4,0,0}, {8,2,0,0}, {4,2,0,0}, {4,0,0,0}, {8,0,0,0} };

SN_INLINE uint32_t mapaddr(const SnLine *r, int n, uint32_t tx, uint32_t ty)
{
  const uint32_t sc = r->bgsc[n];
  uint32_t a = ((sc & 0xFC) << 9) + ((ty & 31) * 32 + (tx & 31)) * 2;
  if ((sc & 1) && (tx & 32)) a += 0x800;
  if ((sc & 2) && (ty & 32)) a += (sc & 1) ? 0x1000 : 0x800;
  return a & 0xFFFE;
}
SN_INLINE uint32_t charbase(const SnLine *r, int n) { const uint32_t b = n < 2 ? r->nba12 : r->nba34; return (n & 1 ? b >> 4 : b & 15) << 13; }

static SnList *tiles(SnDraw *d, const SnLine *r, int n, uint32_t bx, uint32_t by)
{
  SnList *l = &d->list[n];
  const int big = r->bgmode >> (4 + n) & 1, bpp = bppt[r->bgmode & 7][n];
  const uint32_t ty = by >> 3 & (big ? 127 : 63), tx = bx >> 3 & (big ? 127 : 63);
  const uint32_t key = 0x80000000u | ty | tx << 7 | (uint32_t)r->bgsc[n] << 14 | charbase(r, n) >> 13 << 22 | (uint32_t)big << 26 | (uint32_t)(bpp >> 1) << 27 | (r->bgmode & 7 ? 0 : 1u << 29);
  if (l->key == key) { if (l->age < 255) l->age++; return l; }
  const int check = l->age > 1 || !l->key;
  l->key = key; l->age = 0; l->hi = l->lo = 0;
  const uint32_t base = charbase(r, n), size = (uint32_t)bpp * 8, offs = r->bgmode & 7 ? 0 : (uint32_t)n * 2;
  uint32_t lastt = ~0u; int lastb = 0;
  SnTile *q = l->e;
  for (int i = 0; i < 33; i++, q++) {
    uint32_t e;
    if (!big) e = V16(mapaddr(r, n, tx + i, ty));
    else {
      e = V16(mapaddr(r, n, (tx + i) >> 1, ty >> 1));
      const uint32_t dx = ((tx + i) & 1) ^ (e >> 14 & 1), dy = (ty & 1) ^ (e >> 15);
      e = (e & 0xFC00) | ((e + dx + dy * 16) & 0x3FF);
    }
    const uint32_t t = e & 0x3FF, at = (base + t * size) & 0xFFFF;
    if (check) {
      if (t != lastt) {
        const uint32_t *p = (const uint32_t *)(sn_mem.vram + at); uint32_t v = 0;
        for (uint32_t k = 0; k < size / 4; k++) v |= p[k];
        lastt = t; lastb = v == 0;
      }
      if (lastb) { q->t = 0x80000000u; continue; }
    }
    const uint32_t pr = e >> 13 & 1, pal = e >> 10 & 7;
    if (pr) l->hi = 1; else l->lo = 1;
    q->t = TILE(at) | pr | (e >> 15) * 14; q->sp = SPREAD(e >> 14 & 1);
    if (bpp == 4) q->a = pal * K1; else { q->a = ((pal >> 2) + offs) * K1; q->c = (pal & 3) * 4 * K1; }
  }
  return l;
}

#if SN_DRAW_ASM
void sn_pass4(SnComp *k, const SnTile *e, uint32_t row, int sh), sn_pass2(SnComp *k, const SnTile *e, uint32_t row, int sh);
#else
static void tilepass(SnComp *k, const SnTile *e, uint32_t row, int sh, int bpp)
{
  uint32_t p0 = 0, a0 = 0, c0 = 0;
  for (int i = 0; i < 33; i++, e++) {
    const uint32_t t = e->t ^ row;
    uint32_t p1 = 0, a1 = 0, c1 = 0;
    if (!(t & 0x80000001u) && ((i ? k->u[i - 1] : 0) | k->u[i])) {
      const uint32_t *sp = SPREADP(e->sp), w0 = *(const uint16_t *)TILEP(t);
      p1 = sp[w0 & 0xFF] + sp[w0 >> 8] * 2; a1 = e->a;
      if (bpp == 4) { const uint32_t w1 = *(const uint16_t *)TILEP(t + 16); p1 += (sp[w1 & 0xFF] + sp[w1 >> 8] * 2) * 4; }
      else c1 = e->c;
    }
    if (i) {
      const uint32_t c = funnel(p1, p0, sh);
      if (c) {
        const uint32_t m = solid(c) & k->u[i - 1];
        k->c[i - 1] |= (c | funnel(c1, c0, sh)) & m; k->a[i - 1] |= funnel(a1, a0, sh) & m; k->u[i - 1] ^= m;
      }
    }
    p0 = p1; a0 = a1; c0 = c1;
  }
}
#define sn_pass4(k, e, row, sh) tilepass(k, e, row, sh, 4)
#define sn_pass2(k, e, row, sh) tilepass(k, e, row, sh, 2)
#endif

SN_INLINE uint32_t half_(uint32_t v, int odd) { v = (v >> (odd ? 4 : 0)) & KE; v = (v | v >> 4) & 0x00FF00FF; return (v | v >> 8) & 0xFFFF; }

static void column(const SnLine *r, int n, uint32_t bx, uint32_t by, int bpp, int hi, int odd, uint32_t *c, uint32_t *a, uint32_t *pr)
{
  const int bigh = r->bgmode >> (4 + n) & 1, bigw = bigh || hi;
  const uint32_t e = V16(mapaddr(r, n, bx >> (bigw ? 4 : 3), by >> (bigh ? 4 : 3)));
  uint32_t y = by & (bigh ? 15 : 7); if (e & 0x8000) y ^= bigh ? 15 : 7;
  const uint32_t *sp = spread + (e & 0x4000 ? 256 : 0);
  uint32_t cc[2] = { 0, 0 }, aa[2] = { 0, 0 };
  for (int h = 0; h < (hi ? 2 : 1); h++) {
    uint32_t x = hi ? (uint32_t)h : bigw ? bx >> 3 & 1 : 0;
    if (bigw && (e & 0x4000)) x ^= 1;
    const uint32_t t = ((e & 0x3FF) + x + (y >> 3) * 16) & 0x3FF, ad = charbase(r, n) + t * (uint32_t)bpp * 8 + (y & 7) * 2;
    const uint32_t w0 = V16(ad);
    cc[h] = sp[w0 & 0xFF] + sp[w0 >> 8] * 2;
    if (bpp > 2) { const uint32_t w1 = V16(ad + 16); cc[h] += sp[w1 & 0xFF] * 4 + sp[w1 >> 8] * 8; }
    if (bpp > 4) { const uint32_t w2 = V16(ad + 32), w3 = V16(ad + 48); aa[h] = sp[w2 & 0xFF] + sp[w2 >> 8] * 2 + sp[w3 & 0xFF] * 4 + sp[w3 >> 8] * 8; }
  }
  if (hi) { cc[0] = half_(cc[0], odd) | half_(cc[1], odd) << 16; }
  const uint32_t pal = e >> 10 & 7;
  *pr = e >> 13 & 1;
  if (bpp == 8) { *c = cc[0]; *a = aa[0]; return; }
  const uint32_t s = solid(cc[0]);
  if (bpp == 4) { *c = cc[0]; *a = pal * K1 & s; }
  else { *c = cc[0] | ((pal & 3) * 4 * K1 & s); *a = ((pal >> 2) + ((r->bgmode & 7) ? 0 : (uint32_t)n * 2)) * K1 & s; }
}

static int s10(int v) { return (v & 0x2000) ? (v | ~1023) : (v & 1023); }

#if SN_DRAW_ASM
void sn_m7_line(uint32_t *c, uint32_t *a, int px, int py, int da, int dc, const uint8_t *vm);
#define m7_line(c, a, px, py, da, dc) sn_m7_line(c, a, px, py, da, dc, sn_mem.vram)
#else
static void m7_line(uint32_t *c, uint32_t *a, int px, int py, int da, int dc)
{
  const uint8_t *vm = sn_mem.vram;
  for (int w = 0; w < 32; w++) {
    uint32_t cw = 0, aw = 0;
    for (int i = 0; i < 8; i++, px += da, py += dc) {
      const uint32_t t = vm[((py >> 11 & 127) * 128 + (px >> 11 & 127)) * 2], p = vm[(t * 64 + (uint32_t)(py >> 8 & 7) * 8 + (uint32_t)(px >> 8 & 7)) * 2 + 1];
      cw = cw >> 4 | p << 28; aw = aw >> 4 | (p >> 4) << 28;
    }
    c[w] = cw; a[w] = aw;
  }
}
#endif

static void mode7(const SnLine *r, int n, SnLayer *o)
{
  const uint8_t *vm = sn_mem.vram;
  const int mos = r->mosaic >> n & 1;
  int y = r->line - (mos ? r->mosy : 0);
  if (r->m7sel & 2) y = 255 - y;
  const int a = r->m7a, b = r->m7b, c = r->m7c, dd = r->m7d, h = s10(r->m7h - r->m7x), v = s10(r->m7v - r->m7y);
  int px = ((a * h) & ~63) + ((b * v) & ~63) + ((b * y) & ~63) + r->m7x * 256, py = ((c * h) & ~63) + ((dd * v) & ~63) + ((dd * y) & ~63) + r->m7y * 256;
  int da = a, dc = c;
  if (r->m7sel & 1) { px += 255 * a; py += 255 * c; da = -a; dc = -c; }
  int over = r->m7sel >> 6;
  if (over >= 2 && !((px | py | (px + 255 * da) | (py + 255 * dc)) & ~0x3FFFF)) over = 0;
  if (over < 2) m7_line(o->c, o->a, px, py, da, dc);
  for (int w = 0; w < 32; w++) {
    uint32_t cw = 0, aw = 0;
    if (over < 2) { cw = o->c[w]; aw = o->a[w]; }
    else for (int i = 0; i < 32; i += 4, px += da, py += dc) {
      const int x = px >> 8, yy = py >> 8;
      uint32_t t = vm[((yy >> 3 & 127) * 128 + (x >> 3 & 127)) * 2];
      if ((x | yy) & ~1023) { if (over == 2) continue; t = 0; }
      const uint32_t p = vm[(t * 64 + (uint32_t)(yy & 7) * 8 + (uint32_t)(x & 7)) * 2 + 1];
      cw |= (p & 15) << i; aw |= (p >> 4) << i;
    }
    o->c[w] = cw; o->a[w] = aw;
    if (n == 1) { const uint32_t p1 = solid(aw & 0x88888888u); o->a[w] = aw &= 0x77777777u; const uint32_t s = solid(cw) | solid(aw); o->m[1][w] = s & p1; o->m[0][w] = s & ~p1; }
    else { o->m[0][w] = solid(cw) | solid(aw); o->m[1][w] = 0; }
  }
}

static void mosaic(SnLayer *o, int size)
{
  uint32_t c = 0, a = 0, m0 = 0, m1 = 0; int k = 0;
  for (int w = 0; w < 32; w++) {
    uint32_t cw = 0, aw = 0, w0 = 0, w1 = 0;
    for (int i = 0; i < 32; i += 4) {
      if (!k) { c = o->c[w] >> i & 15; a = o->a[w] >> i & 15; m0 = o->m[0][w] >> i & 15; m1 = o->m[1][w] >> i & 15; k = size; }
      k--;
      cw |= c << i; aw |= a << i; w0 |= m0 << i; w1 |= m1 << i;
    }
    o->c[w] = cw; o->a[w] = aw; o->m[0][w] = w0; o->m[1][w] = w1;
  }
}

static void special(const SnLine *r, int n, int odd, SnLayer *o)
{
  const int mode = r->bgmode & 7, bpp = bppt[mode][n], hi = mode == 5 || mode == 6, mos = r->mosaic >> n & 1;
  if (mos) odd = 0;
  if (mode == 7) mode7(r, n, o);
  else {
    uint32_t y = r->line - (mos ? r->mosy : 0u);
    if (hi && (r->setini & 1)) y = y * 2 + r->field;
    const uint32_t h = r->hofs[n], sh = (h & 7) * 4, by = y + r->vofs[n];
    uint32_t c0 = 0, a0 = 0, q0 = 0;
    for (int i = 0; i < 33; i++) {
      uint32_t c1, a1, pr, x = (h & ~7u) + (uint32_t)i * 8, v = by;
      if (i && (mode == 2 || mode == 4 || mode == 6)) {
        const uint32_t big3 = r->bgmode >> 6 & 1, hx = (uint32_t)(i - 1) * 8 + (r->hofs[2] & ~7u), bit = 0x2000u << n;
        const uint32_t e0 = V16(mapaddr(r, 2, hx >> (3 + big3), r->vofs[2] >> (3 + big3)));
        if (mode == 4) { if (e0 & bit) { if (e0 & 0x8000) v = y + (e0 & 0x3FF); else x = (uint32_t)i * 8 + (e0 & 0x3F8); } }
        else {
          const uint32_t e1 = V16(mapaddr(r, 2, hx >> (3 + big3), (r->vofs[2] + 8u) >> (3 + big3)));
          if (e0 & bit) x = (uint32_t)i * 8 + (e0 & 0x3F8);
          if (e1 & bit) v = y + (e1 & 0x3FF);
        }
      }
      column(r, n, hi ? x * 2 : x, v, bpp, hi, odd, &c1, &a1, &pr);
      const uint32_t s = solid(c1) | solid(a1), q1 = pr ? s : 0;
      if (i) {
        const uint32_t c = funnel(c1, c0, (int)sh), a = funnel(a1, a0, (int)sh), q = funnel(q1, q0, (int)sh), m = solid(c) | solid(a);
        o->c[i - 1] = c; o->a[i - 1] = a; o->m[1][i - 1] = m & q; o->m[0][i - 1] = m & ~q;
      }
      c0 = c1; a0 = a1; q0 = q1;
    }
  }
  if (mos && (r->mosaic >> 4)) mosaic(o, (r->mosaic >> 4) + 1);
}
static void layerpass(SnComp *k, const uint32_t *c, const uint32_t *a, const uint32_t *m, int from, int to)
{
  for (int i = from; i < to; i++) { const uint32_t n = m[i] & k->u[i]; if (n) { k->c[i] |= c[i] & n; k->a[i] |= a[i] & n; k->u[i] ^= n; } }
}

static const uint8_t ord0[] = { 19, 1, 5, 18, 0, 4, 17, 9, 13, 16, 8, 12, 255 };
static const uint8_t ord1[] = { 19, 1, 5, 18, 0, 4, 17, 9, 16, 8, 255 };
static const uint8_t ord1p[] = { 9, 19, 1, 5, 18, 0, 4, 17, 16, 8, 255 };
static const uint8_t ord2[] = { 19, 1, 18, 5, 17, 0, 16, 4, 255 };
static const uint8_t ord6[] = { 19, 1, 18, 17, 0, 16, 255 };
static const uint8_t ord7[] = { 19, 18, 17, 0, 16, 255 };
static const uint8_t ord7e[] = { 19, 18, 5, 17, 0, 16, 4, 255 };

static void screen(SnDraw *d, const SnLine *r, SnComp *k, uint32_t on, uint32_t wm, uint32_t math, int odd, uint32_t *dm)
{
  const int mode = r->bgmode & 7;
  const uint8_t *o = mode == 0 ? ord0 : mode == 1 ? ((r->bgmode & 8) ? ord1p : ord1) : mode < 6 ? ord2 : mode == 6 ? ord6 : (r->setini & 0x40) ? ord7e : ord7;
  const int opt = mode == 2 || mode == 4 || mode == 6, late = mode < 3 || mode == 5 || mode == 6;
  const uint32_t mos = (r->mosaic >> 4) | r->mosy ? r->mosaic & 15u : 0;
  uint32_t start[32], run = 0;
  d->lyn[0] = d->lyn[1] = -1;
  memset(k->c, 0, 132); memset(k->a, 0, 132); memset(k->u, 0xFF, 128); k->u[32] = 0;
  if (math) memset(d->math, 0, 132);
  if (dm) memset(dm, 0, 132);
  for (; *o != 255; o++) {
    const int n = *o >> 2, pr = *o & 3;
    if (!(on >> n & 1)) continue;
    const SnList *l = 0; uint32_t by = 0;
    const int w = wm >> n & 1, dir = dm && n == 0;
    if (n == 4) { if (!(d->objs >> pr & 1)) continue; }
    else if (!(opt || bppt[mode][n] == 8 || mode >= 5 || (mos >> n & 1))) {
      by = (uint32_t)r->line + r->vofs[n];
      l = tiles(d, r, n, r->hofs[n], by);
      if (!(pr ? l->hi : l->lo)) continue;
    }
    if (math) {
      const uint32_t in = n == 4 ? late || (math & 0x10) : math >> n & 1;
      if (in != run || (n == 4 && !late)) {
        if (run) for (int i = 0; i < 32; i++) d->math[i] |= start[i] & ~k->u[i];
        if (in) memcpy(start, k->u, 128);
        run = in;
      }
    }
    uint32_t keep[33];
    if (w | dir) memcpy(keep, k->u, 132);
    if (w) for (int i = 0; i < 32; i++) k->u[i] &= ~d->win[n][i];
    if (n == 4) layerpass(k, d->oc + 1, d->oa + 1, d->ol[pr] + 1, d->ow0, d->ow1);
    else if (l) {
      if (bppt[mode][n] == 4) sn_pass4(k, l->e, (by & 7) * 2 + pr, (int)(r->hofs[n] & 7) * 4);
      else sn_pass2(k, l->e, (by & 7) * 2 + pr, (int)(r->hofs[n] & 7) * 4);
    } else {
      SnLayer *ly = &d->ly[n & 1];
      if (d->lyn[n & 1] != n) { d->lyn[n & 1] = (int8_t)n; special(r, n, odd, ly); }
      layerpass(k, ly->c, ly->a, ly->m[pr], 0, 32);
    }
    if (dir) for (int i = 0; i < 32; i++) dm[i] |= (w ? keep[i] & ~d->win[n][i] : keep[i]) & ~k->u[i];
    if (w) for (int i = 0; i < 32; i++) k->u[i] |= keep[i] & d->win[n][i];
    if (math && n == 4 && !late && run) {
      for (int i = 0; i < 32; i++) { const uint32_t p = (d->oa[i + 1] >> 2) & K1; d->math[i] |= start[i] & ~k->u[i] & ((p << 4) - p); }
      run = 0;
    }
  }
  if (math) {
    if (run) {
      if (math & 0x20) for (int i = 0; i < 32; i++) d->math[i] |= start[i];
      else for (int i = 0; i < 32; i++) d->math[i] |= start[i] & ~k->u[i];
    } else if (math & 0x20) for (int i = 0; i < 32; i++) d->math[i] |= k->u[i];
    if (late && (on & 0x10) && d->objs) {
      const uint32_t no = math & 0x10 ? 0 : ~0u;
      for (int i = d->ow0; i < d->ow1; i++) { const uint32_t a = k->a[i], p = a >> 3 & (~(a >> 2) | no) & K1; d->math[i] &= ~((p << 4) - p); }
    }
  }
}

#if SN_DRAW_ASM
void sn_out_plain(const uint32_t *c, const uint32_t *a, const uint8_t *v, uint8_t *row);
#else
SN_INLINE void plain8(uint32_t c, uint32_t a, const uint8_t *v, uint8_t *row)
{
  const uint32_t e = (c & KE) | (a & KE) << 4, o = (c >> 4 & KE) | (a & ~KE);
  row[2] = v[(e & 0xFF) * 4]; row[3] = v[(o & 0xFF) * 4 + 1]; row[0] = v[(e >> 8 & 0xFF) * 4]; row[1] = v[(o >> 8 & 0xFF) * 4 + 1];
  row[6] = v[(e >> 16 & 0xFF) * 4]; row[7] = v[(o >> 16 & 0xFF) * 4 + 1]; row[4] = v[(e >> 24) * 4]; row[5] = v[(o >> 24) * 4 + 1];
}
static void sn_out_plain(const uint32_t *c, const uint32_t *a, const uint8_t *v, uint8_t *row)
{
  for (int i = 0; i < 32; i++, row += 8) plain8(c[i], a[i], v, row);
}
#endif

typedef struct SnBlend { const uint8_t *v; const uint32_t *cgx; const uint8_t *lh, *l1; uint32_t fix, add, neg, two, nofix; } SnBlend;
#if SN_DRAW_ASM
void sn_out_blend(const SnDraw *d, const SnBlend *b, uint8_t *row);
_Static_assert(offsetof(SnDraw, s) == 396 && offsetof(SnDraw, math) == 792 && offsetof(SnBlend, nofix) == 32, "snes_drawx.S");
#else
static void sn_out_blend(const SnDraw *d, const SnBlend *b, uint8_t *row)
{
  for (int i = 0; i < 32; i++, row += 8) {
    uint32_t c0 = d->m.c[i], a0 = d->m.a[i], c1 = d->s.c[i], a1 = d->s.a[i], none = b->two ? d->s.u[i] : ~0u, m = d->math[i] & ~(none & b->nofix);
    if (!m) { plain8(c0, a0, b->v, row); continue; }
    for (int x = 0; x < 8; x++) {
      const uint32_t idx = (c0 & 15) | (a0 & 15) << 4;
      if (m & 1) {
        uint32_t s; const uint8_t *l = b->l1;
        if (none & 1) s = b->cgx[idx] + b->fix;
        else { s = b->cgx[idx] + b->add + ((b->cgx[(c1 & 15) | (a1 & 15) << 4] ^ b->neg) - b->neg); l = b->lh; }
        l += x & 1;
        row[x ^ 2] = (uint8_t)(l[(s & 63) * 4] + l[(s >> 10 & 63) * 4] * 4 + l[(s >> 20 & 63) * 4] * 16);
      } else row[x ^ 2] = b->v[idx * 4 + (x & 1)];
      c0 >>= 4; a0 >>= 4; c1 >>= 4; a1 >>= 4; none >>= 4; m >>= 4;
    }
  }
}
#endif
static void out_blend(SnDraw *d, const SnLine *r, uint8_t *row, int y, int two, const uint32_t *out, uint32_t inv)
{
  const int sub = r->cgadsub >> 7, half = r->cgadsub >> 6 & 1, o = (y & 1) * 2;
  const uint32_t fx = expand(r->coldata);
  SnBlend b;
  b.v = (const uint8_t *)d->v + o; b.cgx = d->cgx;
  b.lh = (const uint8_t *)d->lev[sub + half * 2] + o; b.l1 = two ? (const uint8_t *)d->lev[sub] + o : b.lh;
  b.add = sub ? GUARD : 0; b.fix = sub ? GUARD - fx : fx; b.neg = sub ? ~0u : 0; b.two = (uint32_t)two; b.nofix = two && !fx ? ~0u : 0;
  if (out) for (int i = 0; i < 32; i++) d->math[i] &= ~(out[i] ^ inv);
  sn_out_blend(d, &b, row);
}

static void out_black(const SnDraw *d, const SnLine *r, uint8_t *row, int y, int math, int two)
{
  const int c = r->cgwsel >> 6, add = math && !(r->cgadsub & 0x80);
  const uint32_t f4 = vga4(d->lev[0], add ? expand(r->coldata) : 0) + SYNC4, f2 = (y & 1 ? f4 >> 16 : f4) & 0xFFFF, z = 0xC0C0C0C0u;
  const uint8_t *v = (const uint8_t *)d->v + (y & 1) * 2;
  for (int i = 0; i < 32; i++, row += 8) {
    uint32_t k = c == 3 ? ~0u : c == 1 ? ~d->win[5][i] : d->win[5][i];
    if (!k) continue;
    uint32_t m = add ? d->math[i] : 0, t = two ? m & ~d->s.u[i] & k : 0;
    if (k == ~0u && !t && (m == 0 || m == ~0u)) { ((uint32_t *)row)[0] = ((uint32_t *)row)[1] = m ? f2 | f2 << 16 : z; continue; }
    const uint32_t c1 = d->s.c[i], a1 = d->s.a[i];
    for (int x = 0; x < 8; x++, k >>= 4, m >>= 4, t >>= 4) if (k & 1)
      row[x ^ 2] = t & 1 ? v[((c1 >> (x * 4) & 15) | (a1 >> (x * 4) & 15) << 4) * 4 + (x & 1)] : m & 1 ? (uint8_t)(f2 >> ((x & 1) * 8)) : 0xC0;
  }
}

SN_INLINE uint32_t blend(uint32_t a, uint32_t b, int sub, int half)
{
  if (!sub) {
    const uint32_t s = a + b;
    if (half) return s >> 1 & FIELDS;
    const uint32_t o = s & GUARD; return (s | (o - (o >> 5))) & FIELDS;
  }
  const uint32_t s = (a | GUARD) - b, o = s & GUARD, t = s & (o - (o >> 5));
  return half ? t >> 1 & (FIELDS >> 1 & FIELDS) : t;
}
SN_INLINE uint32_t direct_(uint32_t i) { return (i & 7) << 2 | (i >> 3 & 7) << 12 | (i >> 6) << 23; }

static void out_math(SnDraw *d, const SnLine *r, uint8_t *row, int y, int hires, int two, int direct)
{
  const uint32_t fix = expand(r->coldata);
  const int sub = r->cgadsub >> 7, half = r->cgadsub >> 6 & 1, c = r->cgwsel >> 6, q = r->cgwsel >> 4 & 3;
  for (int i = 0; i < 32; i++, row += 8) {
    const uint32_t cw = d->win[5][i];
    const uint32_t clip = c == 0 ? 0 : c == 3 ? ~0u : c == 1 ? ~cw : cw, prev = q == 0 ? 0 : q == 3 ? ~0u : q == 1 ? ~cw : cw;
    const uint32_t mt = d->math[i] & ~prev;
    uint32_t c0 = d->m.c[i], a0 = d->m.a[i], c1 = d->s.c[i], a1 = d->s.a[i], none = d->s.u[i];
    for (int x = 0; x < 8; x++) {
      const uint32_t bit = 15u << (x * 4);
      uint32_t m = d->cgx[(c0 >> (x * 4) & 15) | (a0 >> (x * 4) & 15) << 4];
      uint32_t s = (two | hires) ? d->cgx[(c1 >> (x * 4) & 15) | (a1 >> (x * 4) & 15) << 4] : 0;
      if (direct) {
        if (d->dm[0][i] & bit) m = direct_((c0 >> (x * 4) & 15) | (a0 >> (x * 4) & 15) << 4);
        if ((two | hires) && (d->dm[1][i] & bit)) s = direct_((c1 >> (x * 4) & 15) | (a1 >> (x * 4) & 15) << 4);
      }
      const int black = (clip & bit) != 0;
      uint32_t o = black ? 0 : m, left = black ? 0 : s;
      if (mt & bit) {
        int t = two, h = half && !black;
        if (t && (none & bit)) t = h = 0;
        o = blend(o, t ? s : fix, sub, h);
        left = blend(left, t ? m : fix, sub, h);
      }
      if (hires) o = (o + left) >> 1 & FIELDS;
      row[x ^ 2] = (uint8_t)((vga4(d->lev[0], o) + SYNC4) >> (((y & 1) * 2 + (x & 1)) * 8));
    }
  }
}

void sn_draw_render(SnDraw *d, const SnLine *r, uint8_t *row, int y)
{
  if ((r->inidisp & 0x80) || !(r->inidisp & 15)) { memset(row, 0xC0, 256); return; }
  colours(d, r);
  if (r->vgen != d->vgen) { d->vgen = r->vgen; for (int n = 0; n < 4; n++) d->list[n].key = 0; }
  const uint32_t wm = r->tmw & r->tm, ws = r->tsw & r->ts;
  const int mode = r->bgmode & 7, hires = mode == 5 || mode == 6 || (r->setini & 8);
  const int cw = (r->cgwsel & 0xF0) != 0;
  if (wm | ws | cw) windows(d, r);
  if ((r->tm | r->ts) & 0x10) obj_line(d, r, y);
  uint32_t math = r->cgadsub & 0x3F;
  if ((r->cgwsel & 0x30) == 0x30) math = 0;
  math &= r->tm | 0x20;
  const int two = math && (r->cgwsel & 2), cl = r->cgwsel >> 6, clip = cl && (cl != 2 || (r->wobjsel & 0xA0));
  if (math && !(r->cgwsel & 2) && !r->coldata && !(r->cgadsub & 0x40) && !hires) math = 0;
  const int direct = (r->cgwsel & 1) && (mode == 3 || mode == 4 || mode == 7);
  screen(d, r, &d->m, r->tm & 0x1F, wm, math, 1, direct ? d->dm[0] : 0);
  if (hires || (two && math)) screen(d, r, &d->s, r->ts & 0x1F, ws, 0, 0, direct ? d->dm[1] : 0);
  if (hires | direct) {
    if (!math) memset(d->math, 0, 132);
    out_math(d, r, row, y, hires, two, direct);
    return;
  }
  if (math) {
    const int q = r->cgwsel >> 4 & 3;
    out_blend(d, r, row, y, two, q ? d->win[5] : 0, q == 1 ? ~0u : 0);
  } else sn_out_plain(d->m.c, d->m.a, (const uint8_t *)d->v + (y & 1) * 2, row);
  if (clip) out_black(d, r, row, y, math != 0, two);
}

void sn_draw_ctx(SnDraw *d)
{
  memset(d, 0, sizeof *d);
  d->bright = 0xFF; d->winkey[0] = 0xFFFFFFFF; d->winkey[2] = 0xFFFFFFFF;
}

int sn_draw_init(void *mem, size_t size)
{
  uint8_t *p = (uint8_t *)mem;
  if (size < SN_DRAW_BYTES) return -1;
  spread = (uint32_t *)p; p += 2048;
  objbits = (uint32_t (*)[4])p; p += 240 * 16;
  objs = (SnObj *)p;
  for (uint32_t i = 0; i < 256; i++) {
    uint32_t v = 0, w = 0;
    for (int b = 0; b < 8; b++) { v |= (i >> (7 - b) & 1) << (b * 4); w |= (i >> b & 1) << (b * 4); }
    spread[i] = v; spread[256 + i] = w;
  }
  return 0;
}
