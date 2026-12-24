/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_state.c: save states (between two frames)
 * ============================================================================ */
#include "snes.h"
#include "snes_parts.h"

#define VERSION 1u

static uint32_t rom_sum(void)
{
  uint32_t h = sn_cart.size;
  for (uint32_t i = 0; i < 0x8000 && i < sn_cart.size; i += 4) h = (h ^ *(const uint32_t *)(sn_cart.rom + i)) * 16777619u;
  return h;
}

int sn_state(int save, int (*io)(void *p, uint32_t n))
{
  uint32_t dn; void *const d = sn_dsp_state(&dn);
  const uint32_t want[8] = { 0x31534E53u, VERSION, rom_sum(), sizeof(SnCpu), sizeof(SnBus), sizeof(SnPpu), sizeof(SnSpc), dn };
  uint32_t head[8];
  if (save) sn_cpu_sync();
  memcpy(head, want, sizeof head);
  if (!io(head, sizeof head)) return save ? 2 : 1;
  if (memcmp(head, want, sizeof head)) return 1;
  const uint32_t lowh = sn_cpu.lowh;
  const struct { void *p; uint32_t n; } part[] = {
    { &sn_cpu, sizeof(SnCpu) }, { &sn_bus, sizeof(SnBus) }, { &sn_ppu, sizeof(SnPpu) }, { &sn_spc, sizeof(SnSpc) }, { sn_spc_under, 64 }, { d, dn },
    { sn_mem.wram_lo, 0x2000 }, { sn_mem.wram + 0x2000, 0x1E000 }, { sn_mem.vram, 0x10000 }, { sn_mem.aram, 0x10000 }, { sn_mem.sram, sn_cart.sram_size },
    { &sn_dsp1, sn_cart.chip == SN_CHIP_DSP1 ? sizeof(SnDsp1) : 0 } };
  int ok = 1;
  const uint32_t n0 = sn_bus.pad[0] | (uint32_t)sn_bus.pad[1] << 16;
  for (unsigned i = 0; i < sizeof part / sizeof part[0] && ok; i++) if (part[i].n) ok = io(part[i].p, part[i].n);
  if (save) return ok ? 0 : 2;
  sn_cpu.lowh = lowh; sn_cpu.fast = 0; sn_cpu.ln = 0;
  sn_bus.pad[0] = (uint16_t)n0; sn_bus.pad[1] = (uint16_t)(n0 >> 16);
  sn_cart_speed();
  sn_ppu.r.ncg = sn_cgq_n; sn_ppu.r.vgen++; sn_ppu.oamdirty = 1;
  return ok ? 0 : 2;
}
