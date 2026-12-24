/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_draw.h: drawing of a line (used by both cores of the ESP32, each with its own SnDraw)
 *
 *  A line is put together 8 pixels at a time: one 32-bit word has the low 4 bits of the colour number of 8 pixels
 *  (pixel 0 in bits 0-3), a second one the high 4 bits (palette). A third word tells which pixels are still free;
 *  the layers are drawn from the front to the back, and what is hidden is not even read.
 * ============================================================================ */
#ifndef SNES_DRAW_H
#define SNES_DRAW_H
#include "snes.h"
#ifdef __cplusplus
extern "C" {
#endif

typedef struct SnComp {
  uint32_t c[33], a[33], u[33];
} SnComp;

typedef struct SnTile {
  uint32_t t;
  uint32_t sp;
  uint32_t a;
  uint32_t c;
} SnTile;

typedef struct SnList {
  uint32_t key;
  uint8_t  hi, lo, age, pad;
  SnTile   e[33];
} SnList;

typedef struct SnLayer {
  uint32_t c[33], a[33], m[2][33];
} SnLayer;

typedef struct SnDraw {
  SnComp   m, s;
  uint32_t math[33];
  uint32_t oc[36], oa[36];
  uint32_t ol[4][36];
  uint32_t win[6][33];
  uint32_t winkey[3];
  SnList   list[4];
  SnLayer  ly[2]; int8_t lyn[2];
  uint32_t dm[2][33];
  uint32_t cgx[256];
  uint32_t v[256];
  uint32_t lev[4][64];
  uint16_t cg[256];
  uint32_t ncg;
  uint8_t  bright, dither, dirty, objs;
  uint8_t  vgen, ow0, ow1, pad;
} SnDraw;

typedef struct SnObj {
  int16_t  x;
  uint8_t  y, h;
  uint8_t  w, at;
  uint16_t base;
} SnObj;

extern uint8_t sn_dither;
#define SN_DRAW_BYTES (2048 + 240 * 16 + 128 * sizeof(SnObj))
int  sn_draw_init(void *mem, size_t size);
void sn_draw_objs(void);
void sn_draw_ctx(SnDraw *d);
void sn_draw_sync(SnDraw *d, uint32_t ncg);
void sn_draw_render(SnDraw *d, const SnLine *r, uint8_t *row, int y);

#ifdef __cplusplus
}
#endif
#endif
