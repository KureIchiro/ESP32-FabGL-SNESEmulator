/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_cart.c: the cartridge (header, mapping, backup RAM)
 * ============================================================================ */
#include "snes.h"

SnCart sn_cart;
SnMem  sn_mem;

static uint32_t rd16(const uint8_t *p) { return p[0] | (uint32_t)p[1] << 8; }

static int score(const uint8_t *rom, uint32_t size, uint32_t at, int map)
{
  if (at + 0x40 > size) return -1000;
  const uint8_t *h = rom + at;
  int s = 0;
  const uint32_t reset = rd16(h + 0x3C), sum = rd16(h + 0x1E), inv = rd16(h + 0x1C);
  if (reset < 0x8000) return -1000;
  const uint32_t o = (at & ~0x7FFFu) + (reset & 0x7FFF);
  const uint8_t op = o < size ? rom[o] : 0;
  if (op == 0x78 || op == 0x18 || op == 0x38 || op == 0x9C || op == 0x4C || op == 0x5C) s += 8;
  else if (op == 0xC2 || op == 0xE2 || op == 0xAD || op == 0xAE || op == 0xAC || op == 0xAF || op == 0xA9 || op == 0xA2 || op == 0xA0 || op == 0x20 || op == 0x22) s += 4;
  else if (op == 0x40 || op == 0x60 || op == 0x6B || op == 0xCD || op == 0xEC || op == 0xCC) s -= 4;
  else if (op == 0x00 || op == 0x02 || op == 0xDB || op == 0x42 || op == 0xFF) s -= 8;
  if (((sum + inv) & 0xFFFF) == 0xFFFF && sum && inv) s += 4;
  const uint8_t m = h[0x15] & ~0x10;
  if (map == SN_LOROM && (m == 0x20 || m == 0x22)) s += 3;
  if (map == SN_LOROM && m == 0x23) s += 3;
  if (map == SN_HIROM && (m == 0x21 || m == 0x2A)) s += 3;
  if (map == SN_EXHIROM && m == 0x25) s += 5;
  if (h[0x1A] == 0x33) s += 2;
  if (h[0x16] < 8) s++;
  if (h[0x17] < 16) s++;
  if (h[0x18] < 8) s++;
  if (h[0x19] < 14) s++;
  int t = 0;
  for (int i = 0; i < 21; i++) if (h[i] >= 0x20 && h[i] != 0x7F && h[i] != 0xFF) t++;
  if (t == 21) s += 2;
  return s;
}

int sn_cart_load(uint8_t *file, uint32_t size)
{
  SnCart *c = &sn_cart;
  memset(c, 0, sizeof *c);
  if ((size & 0x3FF) == 0x200) { file += 512; size -= 512; }
  if (size < 0x8000) return 1;
  c->rom = file; c->size = size;
  uint32_t m = 0x8000; while (m < size) m <<= 1;
  c->mask = m - 1;
  const int lo = score(file, size, 0x7FC0, SN_LOROM), hi = score(file, size, 0xFFC0, SN_HIROM), ex = size > 0x400000 ? score(file, size, 0x40FFC0, SN_EXHIROM) : -1000;
  uint32_t at = 0x7FC0; c->map = SN_LOROM; int best = lo;
  if (hi > best) { at = 0xFFC0; c->map = SN_HIROM; best = hi; }
  if (ex > best) { at = 0x40FFC0; c->map = SN_EXHIROM; best = ex; }
  if (best < 0) return 1;
  const uint8_t *h = file + at;
  for (int i = 0; i < 21; i++) { const uint8_t ch = h[i]; c->title[i] = (ch >= 0x20 && ch < 0x7F) ? (char)ch : ' '; }
  c->title[21] = 0;
  for (int i = 20; i >= 0 && c->title[i] == ' '; i--) c->title[i] = 0;
  c->fastrom = (h[0x15] & 0x10) != 0;
  const uint8_t type = h[0x16], low = type & 15, up = type >> 4;
  if (h[0x18] && h[0x18] <= 8 && low != 0 && low != 3) c->sram_size = 1024u << h[0x18];
  if (low >= 3) {
    const uint8_t mode = h[0x15];
    const int bandai = h[0x1A] == 0xB2 || (h[0x1A] == 0x33 && h[-16] == 'B' && h[-15] == '2');
    const int other = (low == 5 && mode == 0x20) || (low == 5 && mode == 0x30 && bandai) || (low == 3 && mode == 0x30);
    c->chip = (up == 0 && !other && c->map != SN_EXHIROM) ? SN_CHIP_DSP1 : SN_CHIP_OTHER;
  }
  if ((h[0x15] & ~0x10) == 0x23) c->chip = SN_CHIP_OTHER;
  if (c->chip == SN_CHIP_DSP1) {
    if (c->map == SN_HIROM) { c->chip_mask = 0x60E000; c->chip_at = 0x006000; c->chip_sr = 0x1000; }
    else if (size > 0x100000) { c->chip_mask = 0x708000; c->chip_at = 0x600000; c->chip_sr = 0x4000; }
    else { c->chip_mask = 0x608000; c->chip_at = 0x208000; c->chip_sr = 0x4000; }
    c->chip_old = !memcmp(c->title, "PILOTWINGS", 10);
  }
  const uint8_t co = h[0x19];
  c->pal = (co >= 2 && co <= 12);
  return c->chip == SN_CHIP_OTHER ? 2 : 0;
}

static uint32_t rom_at(uint32_t a)
{
  uint32_t size = sn_cart.size, base = 0, mask = sn_cart.mask + 1;
  a &= sn_cart.mask;
  while (a >= size) {
    mask >>= 1;
    while (!(a & mask)) mask >>= 1;
    a -= mask;
    if (size > mask) { size -= mask; base += mask; }
  }
  return base + a;
}

static uint32_t entry(const uint8_t *host, uint32_t page, uint32_t flags)
{
  return (((SN_UNHOST(host) - (page << 13)) >> 3) & 0x1FFFFFFFu) | flags;
}

void sn_cart_map(void)
{
  const SnCart *c = &sn_cart;
  const uint32_t slow = (sn_bus.memsel & 1) ? 0 : SN_MAP_SLOW;
  const uint32_t rmask = c->sram_size ? c->sram_size - 1 : 0;
  for (uint32_t p = 0; p < 2048; p++) {
    const uint32_t bank = p >> 3, pg = p & 7, bk = bank & 0x7F;
    const uint32_t f = (bank & 0x80) ? slow : SN_MAP_SLOW;
    uint32_t e = SN_MAP_R | SN_MAP_W | SN_MAP_SLOW;
    uint32_t rom = ~0u, ram = ~0u;
    if (bank == 0x7E || bank == 0x7F) {
      const uint32_t a = (p << 13) & 0x1FFFF;
      e = entry(a ? sn_mem.wram + a : sn_mem.wram_lo, p, SN_MAP_SLOW);
      sn_map[p] = e; continue;
    }
    if (bk < 0x40 && pg < 4) {
      if (pg == 0) e = entry(sn_mem.wram_lo, p, SN_MAP_SLOW);
      else if (pg < 3) e = SN_MAP_R | SN_MAP_W;
      else if (c->map != SN_LOROM && c->sram_size && bk >= 0x20) ram = ((bk & 0x1F) << 13);
    } else if (c->map == SN_LOROM) {
      if (c->sram_size && bk >= 0x70 && (pg < 4 || (c->size <= 0x200000 && c->sram_size <= 0x8000))) ram = ((bk & 15) << 15) | ((pg & 3) << 13);
      else rom = (bk << 15) | ((pg & 3) << 13);
    } else if (c->map == SN_HIROM) rom = ((bk & 0x3F) << 16) | (pg << 13);
    else {
      if (c->sram_size && bank >= 0x70 && bank < 0x7E && pg < 4) ram = ((bank - 0x70) << 15) | (pg << 13);
      else rom = ((bk & 0x3F) << 16) | (pg << 13) | ((bank & 0x80) ? 0 : 0x400000);
    }
    if (rom != ~0u) e = entry(c->rom + rom_at(rom), p, SN_MAP_W | f);
    if (ram != ~0u) e = entry(sn_mem.sram + (ram & rmask & ~0x1FFFu), p, SN_MAP_W | f);
    if (c->chip == SN_CHIP_DSP1 && ((p << 13) & c->chip_mask) == c->chip_at) e = SN_MAP_R | SN_MAP_W | (pg < 4 && bk < 0x40 ? SN_MAP_SLOW : f);
    sn_map[p] = e;
  }
}

void sn_cart_speed(void)
{
  const uint32_t slow = (sn_bus.memsel & 1) ? 0 : SN_MAP_SLOW;
  for (uint32_t p = 1024; p < 2048; p++) {
    if ((p >> 3) < 0xC0 && (p & 7) < 4) continue;
    sn_map[p] = (sn_map[p] & ~SN_MAP_SLOW) | slow;
  }
}
