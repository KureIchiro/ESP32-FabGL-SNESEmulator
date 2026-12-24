/* snescore   Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 * snes_parts.h: what the parts of the core share with each other only (save states) */
#ifndef SNES_PARTS_H
#define SNES_PARTS_H
#include <stdint.h>
void *sn_dsp_state(uint32_t *bytes);
extern uint8_t sn_spc_under[64];
#endif
