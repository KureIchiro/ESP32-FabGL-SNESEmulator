/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_apu.c: what is around the SPC700: ports, timers, its I/O registers and the common clock
 * ============================================================================ */
#include "snes.h"
#include "snes_parts.h"

SN_DRAM SnSpc sn_spc;
#define S (&sn_spc)

const uint8_t sn_spc_ipl[64] = {
  0xCD,0xEF,0xBD,0xE8,0x00,0xC6,0x1D,0xD0,0xFC,0x8F,0xAA,0xF4,0x8F,0xBB,0xF5,0x78,
  0xCC,0xF4,0xD0,0xFB,0x2F,0x19,0xEB,0xF4,0xD0,0xFC,0x7E,0xF4,0xD0,0x0B,0xE4,0xF5,
  0xCB,0xF4,0xD7,0x00,0xFC,0xD0,0xF3,0xAB,0x01,0x10,0xEF,0x7E,0xF4,0x10,0xEB,0xBA,
  0xF6,0xDA,0x00,0xBA,0xF4,0xC4,0xF4,0xDD,0x5D,0xD0,0xDB,0x1F,0x00,0x00,0xC0,0xFF
};
uint8_t sn_spc_under[64];

void sn_spc_timer(int n, uint32_t now)
{
  const int sh = n == 2 ? 4 : 7;
  uint32_t k = (now >> sh) - (S->tclk[n] >> sh);
  S->tclk[n] = now;
  if (!k || !(S->ctl >> n & 1)) return;
  const uint32_t goal = S->tdiv[n] ? S->tdiv[n] : 256, first = ((goal - S->tcnt[n] - 1) & 0xFF) + 1;
  if (k < first) { S->tcnt[n] = (uint8_t)(S->tcnt[n] + k); return; }
  k -= first;
  S->tout[n] = (S->tout[n] + 1 + k / goal) & 15;
  S->tcnt[n] = (uint8_t)(k % goal);
}

static void rom_switch(int on)
{
  if (on == S->rom_on) return;
  if (on) { memcpy(sn_spc_under, sn_mem.aram + 0xFFC0, 64); memcpy(sn_mem.aram + 0xFFC0, sn_spc_ipl, 64); }
  else memcpy(sn_mem.aram + 0xFFC0, sn_spc_under, 64);
  S->rom_on = (uint8_t)on;
}

void sn_spc_high(uint32_t a, uint8_t v)
{
  if (S->rom_on) sn_spc_under[a & 63] = v; else sn_mem.aram[a] = v;
}

uint8_t sn_spc_ioread(uint32_t a, uint32_t now)
{
  switch (a & 15) {
    case 2: return S->dspaddr;
    case 3: return sn_dsp_read(now, S->dspaddr & 0x7F);
    case 4: case 5: case 6: case 7: return S->in[a & 3];
    case 8: case 9: return sn_mem.aram[a];
    case 13: case 14: case 15: { const int n = (int)(a & 15) - 13; sn_spc_timer(n, now); const uint8_t v = S->tout[n]; S->tout[n] = 0; if (v) S->seen++; return v; }
    default: return 0;
  }
}

void sn_spc_iowrite(uint32_t a, uint8_t v, uint32_t now)
{
  sn_mem.aram[a] = v;
  switch (a & 15) {
    case 0: S->test = v; break;
    case 1:
      for (int n = 0; n < 3; n++) {
        sn_spc_timer(n, now);
        if ((v >> n & 1) && !(S->ctl >> n & 1)) S->tcnt[n] = S->tout[n] = 0;
      }
      if (v & 0x10) S->in[0] = S->in[1] = 0;
      if (v & 0x20) S->in[2] = S->in[3] = 0;
      rom_switch(v >> 7);
      S->ctl = v & 7;
      break;
    case 2: S->dspaddr = v; break;
    case 3: if (!(S->dspaddr & 0x80)) sn_dsp_write(now, S->dspaddr, v); break;
    case 4: case 5: case 6: case 7: S->out[a & 3] = v; break;
    case 10: case 11: case 12: { const int n = (int)(a & 15) - 10; sn_spc_timer(n, now); S->tdiv[n] = v; break; }
    default: break;
  }
}

void sn_spc_sync(void)
{
  const uint32_t now = sn_clock(), t = S->frac + (now - S->last) * 5632u, n = t / 118125u;
  S->last = now; S->frac = t - n * 118125u;
  S->clk += n; S->cyc += (int32_t)n;
  if (S->cyc > 0) sn_spc_run();
}

void sn_spc_reset(void)
{
  uint8_t *ram = sn_mem.aram;
  memset(S, 0, sizeof *S);
  for (uint32_t i = 0; i < 0x10000; i++) ram[i] = (i & 0x20) ? 0xFF : 0x00;
  memset(ram + 0xF0, 0, 16);
  S->pc = 0xFFC0; S->psw = 0x02; S->sp = 0xEF;
  rom_switch(1);
}
