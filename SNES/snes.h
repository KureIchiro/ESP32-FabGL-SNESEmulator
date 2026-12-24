/* ============================================================================
 *  snescore - a Super Nintendo (SNES / Super Famicom) core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro
 *  MIT license (see LICENSE_snescore.txt)
 *
 *  snes.h: the parts and what they share
 *    snes_bus.c    memory map, I/O registers, DMA / HDMA, joypads, the frame loop
 *    snes_cart.c   cartridge: header, mapping, backup RAM
 *    snes_cpu.c    65C816 (every instruction, one at a time; portable C)
 *    snes_cpux.S   65C816 for the ESP32 (the usual cases, fast)
 *    snes_spc.c    SPC700 with its timers and ports
 *    snes_dsp.c    S-DSP (the sound)
 *    snes_dsp1.c   DSP-1 (the calculator in some cartridges)
 *    snes_ppu.c    PPU registers, VRAM / CGRAM / OAM
 *    snes_draw.c   drawing of a line
 *    snes_state.c  save states
 *    snes_host.c   the lines and the sound on the two cores of the ESP32
 * ============================================================================ */
#ifndef SNES_H
#define SNES_H
#include <stdint.h>
#include <stddef.h>
#include <string.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(ESP_PLATFORM) || defined(ARDUINO)
#define SN_ESP32 1
#include "esp_attr.h"
#define SN_IRAM IRAM_ATTR
#define SN_DRAM DRAM_ATTR
#else
#define SN_ESP32 0
#ifndef SN_IRAM
#define SN_IRAM
#endif
#define SN_DRAM
#endif
#if SN_ESP32 && !defined(SN_CPU_FAST) && !defined(SN_CPU_PLAIN)
#define SN_CPU_FAST 1
#endif
#define SN_INLINE static inline __attribute__((always_inline))
#define SN_NOINLINE __attribute__((noinline))
#define SN_LIKELY(x) __builtin_expect(!!(x), 1)
#define SN_UNLIKELY(x) __builtin_expect(!!(x), 0)

#define SN_LINE_CLK   1364
#define SN_LINES      262
#define SN_FRAME_CLK  (SN_LINE_CLK * SN_LINES)
#define SN_REFRESH_AT 538
#define SN_REFRESH    40
#define SN_HBLANK_AT  1096
#define SN_HDMA_AT    1112

#define SN_MAP_R    0x80000000u
#define SN_MAP_W    0x40000000u
#define SN_MAP_SLOW 0x20000000u
#if SN_ESP32
#define SN_HOST(u) ((uint8_t *)(uintptr_t)(uint32_t)(u))
#define SN_UNHOST(p) ((uint32_t)(uintptr_t)(p))
#else
extern uint8_t *sn_arena;
#define SN_HOST(u) (sn_arena + (uint32_t)(u))
#define SN_UNHOST(p) ((uint32_t)((uint8_t *)(p) - sn_arena))
#endif
#define SN_PTR(e, a) SN_HOST(((e) << 3) + (a))

#define SN_FC 0x01
#define SN_FZ 0x02
#define SN_FI 0x04
#define SN_FD 0x08
#define SN_FX 0x10
#define SN_FM 0x20
#define SN_FV 0x40
#define SN_FN 0x80

typedef struct SnCpu {
  int32_t  cyc;
  uint32_t a;
  uint32_t x;
  uint32_t y;
  uint32_t db;
  uint32_t dph;
  uint32_t dlx;
  uint32_t sph;
  uint32_t pcb;
  uint32_t pb;
  uint32_t b;
  int32_t  v;
  uint32_t p;
  uint32_t stop;
  uint32_t irq;
  uint32_t lowh;
  uint32_t nz;
  uint32_t cf;
  uint32_t pch;
  uint32_t slow;
  uint32_t tab;
  uint32_t fast;
  uint32_t lh, ln, lc, la, lx, ly, lnz, lcf;
  uint32_t s;
  uint32_t d;
  uint32_t pc;
  uint32_t e;
  uint32_t nmi;
  uint32_t wai;
  uint32_t dma;
  uint32_t resv[3];
} SnCpu;
typedef struct SnCore { SnCpu cpu; uint32_t map[2048]; } SnCore;
extern SnCore sn_core;
#define sn_cpu (sn_core.cpu)
#define sn_map (sn_core.map)
void sn_cpu_reset(void);
void sn_cpu_step(void);
void sn_cpu_run(void);
void sn_cpu_sync(void);

typedef struct SnDma {
  uint8_t  ctl, bbus;
  uint16_t aaddr;
  uint8_t  abank, ibank;
  uint16_t count;
  uint16_t table;
  uint8_t  lines, unused;
  uint8_t  active, xfer;
} SnDma;

typedef struct SnBus {
  int32_t  evh;
  int32_t  line;
  uint32_t frame;
  int32_t  vbl;
  uint32_t clk_line;
  uint8_t  nmitimen, rdnmi, timeup, memsel;
  uint8_t  wrio, wrmpya, hdmaen, joybusy;
  uint16_t wrdiv, rddiv, rdmpy, htime, vtime;
  uint16_t joy[4];
  uint16_t pad[2];
  uint32_t wmadd;
  uint8_t  joystrobe, joyshift[2], irqdone;
  int32_t  mosat, moslen;
  SnDma    dma[8];
} SnBus;
extern SnBus sn_bus;
SN_INLINE int32_t sn_h(void) { return sn_bus.evh + sn_cpu.cyc; }
SN_INLINE uint32_t sn_clock(void) { return sn_bus.clk_line + (uint32_t)sn_h(); }

uint8_t sn_io_read(uint32_t a);
void    sn_io_write(uint32_t a, uint8_t v);
void    sn_run_frame(int draw);
void    sn_reset(void);
int     sn_state(int save, int (*io)(void *p, uint32_t n));

SN_INLINE uint8_t sn_rd8(uint32_t a) {
  const uint32_t e = sn_map[a >> 13];
  if (SN_UNLIKELY(e & SN_MAP_R)) return sn_io_read(a);
  sn_cpu.cyc += (e & SN_MAP_SLOW) ? 8 : 6;
  return *SN_PTR(e, a);
}
SN_INLINE void sn_wr8(uint32_t a, uint8_t v) {
  const uint32_t e = sn_map[a >> 13];
  if (SN_UNLIKELY(e & SN_MAP_W)) { sn_io_write(a, v); return; }
  sn_cpu.cyc += (e & SN_MAP_SLOW) ? 8 : 6;
  *SN_PTR(e, a) = v;
}
uint8_t sn_dma_rd(uint32_t a);
void    sn_dma_wr(uint32_t a, uint8_t v);

typedef struct SnCart {
  uint8_t *rom; uint32_t size;
  uint32_t mask;
  uint8_t *sram; uint32_t sram_size;
  uint8_t  map;
  uint8_t  chip;
  uint8_t  pal, fastrom;
  uint8_t  chip_old;
  uint32_t chip_mask, chip_at, chip_sr;
  char     title[22];
} SnCart;
enum { SN_LOROM, SN_HIROM, SN_EXHIROM };
enum { SN_CHIP_NONE, SN_CHIP_DSP1, SN_CHIP_OTHER };
extern SnCart sn_cart;
int  sn_cart_load(uint8_t *file, uint32_t size);
void sn_cart_map(void);
void sn_cart_speed(void);

typedef struct SnDsp1 {
  uint8_t  sr, phase, cmd, unused;
  uint16_t dr, n;
  int16_t  w[8];
  int16_t  m[3][9];
  int16_t  line;
  int16_t  as, ac, zs;
  int16_t  toeye[3], right[2], up[3];
  int16_t  mid[3];
  int16_t  cx, cy;
  int16_t  les, lesc, lese;
  int16_t  hc, he;
  int16_t  voff;
  int16_t  s1c, s1e, s2c, s2e;
} SnDsp1;
extern SnDsp1 sn_dsp1;
void    sn_dsp1_reset(void);
uint8_t sn_dsp1_read(uint32_t a, uint8_t open);
void    sn_dsp1_write(uint32_t a, uint8_t v);

typedef struct SnMem {
  uint8_t *wram_lo;
  uint8_t *wram;
  uint8_t *vram;
  uint8_t *aram;
  uint8_t *sram;
} SnMem;
extern SnMem sn_mem;

typedef struct SnSpc {
  int32_t  cyc;
  uint32_t a, x, y, sp, pc;
  uint32_t psw;
  uint32_t clk;
  uint32_t frac;
  uint32_t last;
  uint8_t  in[4], out[4];
  uint8_t  dspaddr, ctl, rom_on, test;
  uint8_t  tdiv[3], tcnt[3], tout[3], stopped;
  uint32_t tclk[3];
  uint32_t seen;
} SnSpc;
extern SnSpc sn_spc;
void sn_spc_reset(void);
void sn_spc_sync(void);
void sn_spc_run(void);
extern const uint8_t sn_spc_ipl[64];
uint8_t sn_spc_ioread(uint32_t a, uint32_t now);
void    sn_spc_iowrite(uint32_t a, uint8_t v, uint32_t now);
void    sn_spc_high(uint32_t a, uint8_t v);
void    sn_spc_timer(int n, uint32_t now);

void    sn_dsp_reset(void);
void    sn_dsp_write(uint32_t clk, uint8_t reg, uint8_t v);
uint8_t sn_dsp_read(uint32_t clk, uint8_t reg);
void    sn_dsp_run(uint32_t clk);
extern void (*sn_audio)(const int16_t *lr, int n);

typedef struct SnLine {
  uint8_t  inidisp, obsel, bgmode, mosaic;
  uint8_t  bgsc[4];
  uint8_t  nba12, nba34, m7sel, setini;
  uint8_t  w12sel, w34sel, wobjsel, wbglog;
  uint8_t  wh[4];
  uint8_t  wobjlog, tm, ts, tmw;
  uint8_t  tsw, cgwsel, cgadsub, objfirst;
  uint16_t coldata, line;
  uint16_t hofs[4], vofs[4];
  int16_t  m7a, m7b, m7c, m7d;
  int16_t  m7x, m7y, m7h, m7v;
  uint16_t mosy; uint8_t field, vgen;
  uint32_t ncg;
} SnLine;

typedef struct SnPpu {
  SnLine   r;
  uint16_t cgram[256];
  uint8_t  oam[544 + 4];
  uint32_t oamaddr;
  uint16_t oamreload; uint8_t oamlatch, oamprio;
  uint8_t  cgaddr, cglatch, cgflip, vmain;
  uint16_t vaddr, vlatch;
  uint8_t  bglatch, bghlatch, m7latch, stat78;
  uint16_t hlat, vlat;
  uint8_t  hflip, vflip, latched, oamdirty;
  int32_t  resv;
  uint8_t  mdr1, mdr2, pad_[2];
} SnPpu;
extern SnPpu sn_ppu;
void    sn_ppu_reset(void);
void    sn_ppu_write(uint32_t reg, uint8_t v);
uint8_t sn_ppu_read(uint32_t reg);
void    sn_ppu_vram_dma(const uint8_t *src, uint32_t n, int mode);
void    sn_ppu_oam_dma(const uint8_t *src, uint32_t n);
void    sn_ppu_cg_dma(const uint8_t *src, uint32_t n);
void    sn_ppu_hdma(uint32_t reg, uint32_t mode, const uint8_t *src);

#define SN_CGQ 512
extern uint32_t sn_cgq[SN_CGQ];
extern volatile uint32_t sn_cgq_n;
extern volatile uint8_t sn_draw_busy;

void sn_line_out(void);
void sn_draw_wait(void);
void sn_draw_frame(void);

#ifdef __cplusplus
}
#endif
#endif
