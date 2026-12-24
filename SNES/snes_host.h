/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_host.h: the work of the two cores
 *    core 0 runs the machine and puts the state of each line into a ring; core 1 draws the lines (sn_host_service). When
 *    core 0 has to wait for the drawing (VRAM is about to change, the ring is full), it draws lines too.
 *    The sound goes through a ring to the interrupt that feeds the DAC (sn_host_sample).
 * ============================================================================ */
#ifndef SNES_HOST_H
#define SNES_HOST_H
#include "snes_draw.h"
#ifdef __cplusplus
extern "C" {
#endif

#ifndef SN_RENDER_SHARE
#define SN_RENDER_SHARE 1
#endif
#ifndef SN_RENDER_RING
#define SN_RENDER_RING 32
#endif
#define SN_ROWS 224
#define SN_SOUND_RING 2048
#ifndef SN_GAIN
#define SN_GAIN 512
#endif

int  sn_host_init(void *(*get)(size_t bytes, const char *what), uint8_t **rows, int other_core);
int  sn_host_service(void);
void sn_host_finish(void);
void sn_host_tick(void);
int  sn_host_sample(void);
int  sn_host_level(void);
extern volatile uint8_t sn_rows_shown;
#ifdef __cplusplus
}
#endif
#endif
