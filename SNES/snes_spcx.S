/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_spcx.S: the fast SPC700. Made by tools/gen_spcx.py: do not change it here
 *
 *  a2 clocks (negative: time left)   a3 host address of the program, one byte behind the opcode   a4 A   a5 X   a6 Y
 *  a7 N and Z   a8 carry   a9 direct page   a10 table of handlers   a11 sound memory   a12 next handler   a13-a15, a0 free
 * ============================================================================ */
	.macro	FENCE
#ifdef BOARD_HAS_PSRAM
	memw
#else

#endif
	.endm
	.section .iram1.spcx, "ax"
	.begin	no-transform
	.align	4
.Ltab:	.word	sn_spcx_tab
.Lffc0:	.word	0xFFC0

 
plain:	movi.n	a12, 1
	j	store
leave:	movi.n	a12, 0
store:	l32i.n	a14, a1, 36
	neg	a2, a2
	addi.n	a3, a3, -1
	s32i.n	a2, a14, 0
	sub	a3, a3, a11
	s32i.n	a4, a14, 4
	extui	a3, a3, 0, 16
	s32i.n	a5, a14, 8
	s32i.n	a6, a14, 12
	l32i.n	a13, a1, 4
	s32i.n	a3, a14, 20
	l32i.n	a15, a1, 20
	s32i.n	a13, a14, 16
	add.n	a15, a15, a8                
	extui	a13, a7, 31, 1
	slli	a13, a13, 7
	add.n	a15, a15, a13
	slli	a13, a7, 1
	bnez	a13, 1f
	addi.n	a15, a15, 2
1:	l32i.n	a13, a1, 12
	l32i.n	a2, a1, 16
	sub	a3, a9, a11
	extui	a13, a13, 7, 1
	extui	a2, a2, 4, 1
	slli	a13, a13, 6
	slli	a2, a2, 3
	srli	a3, a3, 3
	add.n	a15, a15, a13
	add.n	a15, a15, a2
	add.n	a15, a15, a3
	s32i.n	a15, a14, 24
	l32i.n	a0, a1, 0
	mov.n	a2, a12
	retw.n

 
	.align	4
	.global	sn_spcx_run
	.type	sn_spcx_run, @function
sn_spcx_run:
	entry	a1, 96
	mov.n	a14, a2
	mov.n	a11, a3
	s32i.n	a0, a1, 0
	s32i.n	a4, a1, 40
	s32i.n	a14, a1, 36
	s32i.n	a11, a1, 56
	l32i.n	a15, a14, 24                
	l32i.n	a13, a14, 16
	l32i.n	a12, a14, 28
	extui	a8, a15, 0, 1
	s32i.n	a13, a1, 4
	s32i.n	a12, a1, 24
	extui	a7, a15, 7, 1
	extui	a13, a15, 1, 1
	slli	a7, a7, 31
	addi.n	a13, a13, -1
	extui	a13, a13, 0, 16
	or	a7, a7, a13
	slli	a13, a15, 1
	s32i.n	a13, a1, 12
	s32i.n	a13, a1, 16
	movi.n	a13, 0x14
	and	a13, a13, a15
	s32i.n	a13, a1, 20
	extui	a13, a15, 5, 1
	slli	a13, a13, 8
	add.n	a9, a11, a13
	s32i.n	a9, a1, 48
	addmi	a13, a11, 0x100
	s32i.n	a13, a1, 8
	movi.n	a13, 0
	s32i.n	a13, a1, 28
	l32i.n	a2, a14, 0
	l32i.n	a3, a14, 20
	l32i.n	a4, a14, 4
	neg	a2, a2
	add.n	a3, a3, a11
	l32i.n	a5, a14, 8
	l32i.n	a6, a14, 12
	l32r	a10, .Ltab
	j	fin1

 
	.align	4
fin3:	l8ui	a12, a3, 2
	addi.n	a3, a3, 3
	j	1f
fin2:	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	j	1f
fin1:	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
1:	bgez	a2, 2f
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	jx	a12
2:	j	leave

 
	.align	4
take3:	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 2
	sext	a15, a15, 7
	add.n	a3, a13, a15
	addi.n	a3, a3, 1
	addi	a15, a15, 16
	bltui	a15, 16, back
	addi.n	a3, a3, -1
	j	fin1

 
	.align	4
back:	addi.n	a14, a3, -1
	l32i.n	a15, a1, 28
	l32i.n	a0, a1, 40
	s32i.n	a14, a1, 28
	beq	a14, a0, 1f
	slli	a0, a5, 8
	slli	a12, a6, 16
	add.n	a0, a0, a4
	add.n	a0, a0, a12
	slli	a12, a8, 24
	add.n	a0, a0, a12                 
	l32i.n	a12, a1, 32
	s32i.n	a0, a1, 32
	sub	a0, a0, a12
	l32i.n	a12, a1, 60
	s32i.n	a2, a1, 60
	bne	a15, a14, 1f
	bnez	a0, 1f
	bgez	a2, 2f
	sub	a15, a2, a12                
	sub	a12, a13, a11
	movi	a14, 255
	extui	a12, a12, 0, 16
	minu	a15, a15, a14
	slli	a12, a12, 8
	slli	a15, a15, 24
	addi.n	a12, a12, 2
	add.n	a12, a12, a15
	j	store
1:	l8ui	a12, a14, 0
	bgez	a2, 2f
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	jx	a12
2:	j	leave

 
	.align	4
rd_io:	extui	a14, a13, 4, 12
	addi	a14, a14, -15
	bnez	a14, 1f
	extui	a14, a13, 2, 2
	bnei	a14, 1, 2f
	l32i.n	a14, a1, 36              
	extui	a15, a13, 0, 2
	add.n	a14, a14, a15
	l8ui	a15, a14, 40
	ret.n
1:	add.n	a14, a13, a11
	l8ui	a15, a14, 0
	ret.n
2:	s32i.n	a8, a1, 44
	l32i.n	a11, a1, 24
	s32i.n	a13, a1, 52
	mov.n	a10, a13
	add.n	a11, a11, a2
	call8	sn_spc_ioread
	extui	a15, a10, 0, 8
	movi.n	a14, 0
	beqz	a15, iodone
	s32i.n	a14, a1, 28             
	j	iodone

 
	.align	4
wr_io:	extui	a14, a13, 4, 12
	addi	a14, a14, -15
	beqz	a14, 2f
	l32r	a14, .Lffc0
	bgeu	a13, a14, 3f
	add.n	a14, a13, a11
	s8i	a15, a14, 0
	FENCE
	ret.n
2:	extui	a14, a13, 2, 2
	bnei	a14, 1, 4f
	l32i.n	a14, a1, 36              
	extui	a12, a13, 0, 2
	add.n	a14, a14, a12
	add.n	a12, a13, a11
	s8i	a15, a14, 44
	s8i	a15, a12, 0
	FENCE
	ret.n
4:	extui	a14, a13, 0, 4
	bnei	a14, 2, 5f
	l32i.n	a14, a1, 36              
	add.n	a12, a13, a11
	s8i	a15, a14, 48
	s8i	a15, a12, 0
	FENCE
	ret.n
5:	s32i.n	a8, a1, 44
	l32i.n	a12, a1, 24
	s32i.n	a13, a1, 52
	mov.n	a10, a13
	mov.n	a11, a15
	add.n	a12, a12, a2
	call8	sn_spc_iowrite
	j	iodone
3:	s32i.n	a8, a1, 44
	mov.n	a10, a13
	mov.n	a11, a15
	call8	sn_spc_high
iodone:	l32i.n	a8, a1, 44
	l32i.n	a9, a1, 48
	l32r	a10, .Ltab
	l32i.n	a11, a1, 56
	l32i.n	a13, a1, 52
	FENCE
	ret.n

	.align	4
.Li_leave_0_0:
	j	leave
	.align	4
s00:
	l8ui	a12, a3, 0
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
s02:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s02_i
	l8ui	a15, a13, 0
	movi.n	a14, 1
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s02_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 1
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s03:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s03_i
	l8ui	a15, a13, 0
	bbci	a15, 0, s03_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s03_back
	bgez	a2, .Li_leave_0_0
	jx	a12
s03_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s03_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 0, s03_t
	j	fin3
s03_t:
	j	take3
s03_back:
	j	back
	.align	4
s04:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s04_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	or	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s04_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s05:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s05_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	or	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s05_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s06:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, s06_i
	l8ui	a15, a13, 0
	l8ui	a12, a3, 0
	addi.n	a2, a2, 3
	or	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s06_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin1
	.align	4
s07:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s07_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s07_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	or	a4, a4, a15
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_0
	jx	a12
s07_p:
	j	plain
s07_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s08:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	or	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
s09:
	l8ui	a15, a3, 0
	l8ui	a13, a3, 1
	addi	a14, a15, 16
	bbsi	a14, 8, s09_p
	addi	a14, a13, 16
	add.n	a15, a15, a9
	bbsi	a14, 8, s09_p
	add.n	a13, a13, a9
	l8ui	a14, a15, 0
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s09_p:
	j	plain
	.align	4
s0A:
	l16ui	a13, a3, 0
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s0A_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	l8ui	a12, a3, 2
	extui	a15, a15, 0, 1
	or	a8, a8, a15
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s0A_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	extui	a15, a15, 0, 1
	or	a8, a8, a15
	j	fin3
	.align	4
s0B:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s0B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	slli	a14, a15, 1
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s0B_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a15, 1
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s0C:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s0C_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	slli	a14, a15, 1
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s0C_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a15, 1
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s0D:
	l32i.n	a15, a1, 20
	extui	a13, a7, 31, 1
	slli	a13, a13, 7
	add.n	a15, a15, a8
	add.n	a15, a15, a13
	slli	a13, a7, 1
	movi.n	a14, 2
	movi.n	a0, 0
	movnez	a14, a0, a13
	l32i.n	a13, a1, 12
	add.n	a15, a15, a14
	l32i.n	a14, a1, 8
	extui	a13, a13, 7, 1
	slli	a13, a13, 6
	add.n	a15, a15, a13
	l32i.n	a13, a1, 16
	addi.n	a2, a2, 4
	extui	a13, a13, 4, 1
	slli	a13, a13, 3
	add.n	a15, a15, a13
	sub	a13, a9, a11
	srli	a13, a13, 3
	add.n	a15, a15, a13
	l32i.n	a13, a1, 4
	add.n	a14, a14, a13
#ifndef BOARD_HAS_PSRAM
	s8i	a15, a14, 0
	l8ui	a12, a3, 0
#endif
	addi.n	a13, a13, -1
	extui	a13, a13, 0, 8
#ifdef BOARD_HAS_PSRAM
	s8i	a15, a14, 0
	s32i.n	a13, a1, 4
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a13, a1, 4
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
s0E:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s0E_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	sub	a14, a4, a15
	or	a15, a15, a4
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a14, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s0E_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	sext	a7, a14, 7
	or	a15, a15, a4
	call0	wr_io
	j	fin3
	.align	4
s10:
	bltz	a7, s10_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s10_back
	bgez	a2, .Li_leave_0_0
	jx	a12
s10_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s10_back:
	j	back
	.align	4
s12:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s12_i
	l8ui	a15, a13, 0
	movi	a14, 254
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s12_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 254
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s13:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s13_i
	l8ui	a15, a13, 0
	bbsi	a15, 0, s13_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s13_back
	bgez	a2, .Li_leave_0_0
	jx	a12
s13_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s13_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 0, s13_t
	j	fin3
s13_t:
	j	take3
s13_back:
	j	back
	.align	4
s14:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s14_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	or	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s14_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s15:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s15_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	or	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s15_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s16:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s16_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	or	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s16_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s17:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s17_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s17_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	or	a4, a4, a15
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_0
	jx	a12
s17_p:
	j	plain
s17_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	or	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s18:
	l8ui	a13, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s18_i
	l8ui	a15, a13, 0
	l8ui	a14, a3, 0
	addi.n	a2, a2, 5
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s18_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l8ui	a14, a3, 0
	or	a15, a15, a14
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s1A:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s1A_p
	l16ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a15, a15, -1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s1A_p:
	j	plain
	.align	4
s1B:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s1B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	slli	a14, a15, 1
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s1B_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a15, 1
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s1C:
	l8ui	a12, a3, 0
	slli	a14, a4, 1
	extui	a8, a4, 7, 1
	extui	a4, a14, 0, 8
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
s1D:
	l8ui	a12, a3, 0
	addi.n	a5, a5, -1
	extui	a5, a5, 0, 8
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
s1E:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s1E_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sub	a14, a5, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s1E_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a5, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin3
	.align	4
s1F:
	l16ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s1F_p
	l16ui	a13, a13, 0
	addi.n	a2, a2, 6
	add.n	a14, a13, a11
	l8ui	a12, a14, 0
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s1F_p:
	j	plain
	.align	4
s20:
	l8ui	a12, a3, 0
	mov.n	a9, a11
	s32i.n	a9, a1, 48
	addx4	a12, a12, a10
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
s22:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s22_i
	l8ui	a15, a13, 0
	movi.n	a14, 2
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
s22_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 2
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
.Li_leave_0_1:
	j	leave
	.align	4
s23:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s23_i
	l8ui	a15, a13, 0
	bbci	a15, 1, s23_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s23_back
	bgez	a2, .Li_leave_0_1
	jx	a12
s23_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s23_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 1, s23_t
	j	fin3
s23_t:
	j	take3
s23_back:
	j	back
	.align	4
s24:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s24_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	and	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s24_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s25:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s25_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	and	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s25_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s26:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, s26_i
	l8ui	a15, a13, 0
	l8ui	a12, a3, 0
	addi.n	a2, a2, 3
	and	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s26_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin1
	.align	4
s27:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s27_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s27_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	and	a4, a4, a15
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_1
	jx	a12
s27_p:
	j	plain
s27_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s28:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	and	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
s29:
	l8ui	a15, a3, 0
	l8ui	a13, a3, 1
	addi	a14, a15, 16
	bbsi	a14, 8, s29_p
	addi	a14, a13, 16
	add.n	a15, a15, a9
	bbsi	a14, 8, s29_p
	add.n	a13, a13, a9
	l8ui	a14, a15, 0
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s29_p:
	j	plain
	.align	4
s2A:
	l16ui	a13, a3, 0
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s2A_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	l8ui	a12, a3, 2
	extui	a15, a15, 0, 1
	movi.n	a14, 1
	xor	a15, a15, a14
	addx4	a12, a12, a10
	or	a8, a8, a15
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s2A_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	extui	a15, a15, 0, 1
	movi.n	a14, 1
	xor	a15, a15, a14
	or	a8, a8, a15
	j	fin3
	.align	4
s2B:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s2B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	slli	a14, a15, 1
	add.n	a14, a14, a8
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s2B_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a15, 1
	add.n	a14, a14, a8
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s2C:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s2C_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	slli	a14, a15, 1
	add.n	a14, a14, a8
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s2C_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a15, 1
	add.n	a14, a14, a8
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s2D:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	addi.n	a2, a2, 4
	add.n	a14, a14, a13
#ifndef BOARD_HAS_PSRAM
	s8i	a4, a14, 0
	l8ui	a12, a3, 0
#endif
	addi.n	a13, a13, -1
	extui	a13, a13, 0, 8
#ifdef BOARD_HAS_PSRAM
	s8i	a4, a14, 0
	s32i.n	a13, a1, 4
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a13, a1, 4
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
s2E:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s2E_p
	l8ui	a15, a13, 0
	beq	a15, a4, s2E_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s2E_back
	bgez	a2, .Li_leave_0_1
	jx	a12
s2E_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s2E_p:
	j	plain
s2E_back:
	j	back
	.align	4
s2F:
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s2F_back
	bgez	a2, .Li_leave_0_1
	jx	a12
s2F_back:
	j	back
	.align	4
s30:
	bgez	a7, s30_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s30_back
	bgez	a2, .Li_leave_0_1
	jx	a12
s30_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s30_back:
	j	back
	.align	4
s32:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s32_i
	l8ui	a15, a13, 0
	movi	a14, 253
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s32_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 253
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s33:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s33_i
	l8ui	a15, a13, 0
	bbsi	a15, 1, s33_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s33_back
	bgez	a2, .Li_leave_0_1
	jx	a12
s33_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s33_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 1, s33_t
	j	fin3
s33_t:
	j	take3
s33_back:
	j	back
	.align	4
s34:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s34_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	and	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s34_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s35:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s35_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	and	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s35_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s36:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s36_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	and	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s36_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s37:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s37_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s37_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	and	a4, a4, a15
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_1
	jx	a12
s37_p:
	j	plain
s37_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	and	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s38:
	l8ui	a13, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s38_i
	l8ui	a15, a13, 0
	l8ui	a14, a3, 0
	addi.n	a2, a2, 5
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s38_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l8ui	a14, a3, 0
	and	a15, a15, a14
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s3A:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s3A_p
	l16ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a15, a15, 1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s3A_p:
	j	plain
	.align	4
s3B:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s3B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	slli	a14, a15, 1
	add.n	a14, a14, a8
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s3B_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a15, 1
	add.n	a14, a14, a8
	extui	a8, a15, 7, 1
	extui	a15, a14, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s3C:
	slli	a14, a4, 1
	l8ui	a12, a3, 0
	add.n	a14, a14, a8
	extui	a8, a4, 7, 1
	extui	a4, a14, 0, 8
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
s3D:
	l8ui	a12, a3, 0
	addi.n	a5, a5, 1
	extui	a5, a5, 0, 8
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
s3E:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s3E_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	sub	a14, a5, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s3E_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a5, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin2
	.align	4
s3F:
	l32i.n	a14, a1, 4
	l32i.n	a0, a1, 8
	sub	a15, a3, a11
#ifdef BOARD_HAS_PSRAM
	addi.n	a15, a15, 2
	l16ui	a13, a3, 0
#endif
	beqz	a14, s3F_p
#ifndef BOARD_HAS_PSRAM
	addi.n	a15, a15, 2
#endif
	add.n	a0, a0, a14
#ifndef BOARD_HAS_PSRAM
	l16ui	a13, a3, 0
#endif
	extui	a12, a15, 8, 8
#ifdef BOARD_HAS_PSRAM
	s8i	a12, a0, 0
#endif
	addi	a14, a14, -2
#ifdef BOARD_HAS_PSRAM
	addi.n	a0, a0, -1
#else
	s8i	a12, a0, 0
#endif
	extui	a14, a14, 0, 8
#ifdef BOARD_HAS_PSRAM
	s8i	a15, a0, 0
#else
	addi.n	a0, a0, -1
#endif
	s32i.n	a14, a1, 4
#ifdef BOARD_HAS_PSRAM
	memw	
#else
	s8i	a15, a0, 0
#endif
	add.n	a14, a13, a11
	l8ui	a12, a14, 0
	addi.n	a2, a2, 8
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s3F_p:
	j	plain
	.align	4
s40:
	l8ui	a12, a3, 0
	l32i.n	a9, a1, 8
	addi.n	a2, a2, 2
	addx4	a12, a12, a10
	s32i.n	a9, a1, 48
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
s42:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s42_i
	l8ui	a15, a13, 0
	movi.n	a14, 4
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
s42_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 4
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_2:
	j	leave
	.align	4
#endif
s43:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s43_i
	l8ui	a15, a13, 0
	bbci	a15, 2, s43_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s43_back
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_2
#else
	bgez	a2, .Li_leave_0_1
#endif
	jx	a12
s43_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_2
#else
	bgez	a2, .Li_leave_0_1
#endif
	jx	a12
s43_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 2, s43_t
	j	fin3
s43_t:
	j	take3
s43_back:
	j	back
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_2:
	j	leave
	.align	4
#endif
s44:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s44_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	xor	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s44_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s45:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s45_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	xor	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s45_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s46:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, s46_i
	l8ui	a15, a13, 0
	l8ui	a12, a3, 0
	addi.n	a2, a2, 3
	xor	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s46_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin1
	.align	4
s47:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s47_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s47_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	xor	a4, a4, a15
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_2
	jx	a12
s47_p:
	j	plain
s47_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s48:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	xor	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
s49:
	l8ui	a15, a3, 0
	l8ui	a13, a3, 1
	addi	a14, a15, 16
	bbsi	a14, 8, s49_p
	addi	a14, a13, 16
	add.n	a15, a15, a9
	bbsi	a14, 8, s49_p
	add.n	a13, a13, a9
	l8ui	a14, a15, 0
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	xor	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s49_p:
	j	plain
	.align	4
s4A:
	l16ui	a13, a3, 0
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s4A_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	l8ui	a12, a3, 2
	extui	a15, a15, 0, 1
	and	a8, a8, a15
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s4A_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	extui	a15, a15, 0, 1
	and	a8, a8, a15
	j	fin3
	.align	4
s4B:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s4B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s4B_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s4C:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s4C_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s4C_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s4D:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	addi.n	a2, a2, 4
	add.n	a14, a14, a13
#ifndef BOARD_HAS_PSRAM
	s8i	a5, a14, 0
	l8ui	a12, a3, 0
#endif
	addi.n	a13, a13, -1
	extui	a13, a13, 0, 8
#ifdef BOARD_HAS_PSRAM
	s8i	a5, a14, 0
	s32i.n	a13, a1, 4
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a13, a1, 4
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
s4E:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s4E_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	sub	a14, a4, a15
	or	a15, a15, a4
	xor	a15, a15, a4
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a14, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s4E_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	or	a15, a15, a4
	sext	a7, a14, 7
	xor	a15, a15, a4
	call0	wr_io
	j	fin3
	.align	4
s4F:
	l32i.n	a14, a1, 4
	l32i.n	a0, a1, 8
	l8ui	a13, a3, 0
	sub	a15, a3, a11
#ifdef BOARD_HAS_PSRAM
	addi.n	a15, a15, 1
#endif
	beqz	a14, s4F_p
#ifndef BOARD_HAS_PSRAM
	addi.n	a15, a15, 1
#endif
	add.n	a0, a0, a14
#ifdef BOARD_HAS_PSRAM
	extui	a12, a15, 8, 8
#endif
	addmi	a13, a13, 32512
#ifdef BOARD_HAS_PSRAM
	s8i	a12, a0, 0
#else
	extui	a12, a15, 8, 8
#endif
	addi	a14, a14, -2
	addmi	a13, a13, 32512
#ifdef BOARD_HAS_PSRAM
	addi.n	a0, a0, -1
#else
	s8i	a12, a0, 0
#endif
	extui	a14, a14, 0, 8
	addmi	a13, a13, 256
#ifdef BOARD_HAS_PSRAM
	s8i	a15, a0, 0
#else
	addi.n	a0, a0, -1
#endif
	s32i.n	a14, a1, 4
#ifdef BOARD_HAS_PSRAM
	memw	
#else
	s8i	a15, a0, 0
#endif
	add.n	a14, a13, a11
	l8ui	a12, a14, 0
	addi.n	a2, a2, 6
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s4F_p:
	j	plain
	.align	4
s50:
	l32i.n	a13, a1, 12
	bbsi	a13, 7, s50_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s50_back
	bgez	a2, .Li_leave_0_2
	jx	a12
s50_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s50_back:
	j	back
	.align	4
s52:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s52_i
	l8ui	a15, a13, 0
	movi	a14, 251
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s52_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 251
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s53:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s53_i
	l8ui	a15, a13, 0
	bbsi	a15, 2, s53_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s53_back
	bgez	a2, .Li_leave_0_2
	jx	a12
s53_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s53_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 2, s53_t
	j	fin3
s53_t:
	j	take3
s53_back:
	j	back
	.align	4
s54:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s54_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	xor	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s54_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s55:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s55_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	xor	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s55_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s56:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s56_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	xor	a4, a4, a15
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s56_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
s57:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s57_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s57_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	xor	a4, a4, a15
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_2
	jx	a12
s57_p:
	j	plain
s57_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	xor	a4, a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
s58:
	l8ui	a13, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s58_i
	l8ui	a15, a13, 0
	l8ui	a14, a3, 0
	addi.n	a2, a2, 5
	xor	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s58_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l8ui	a14, a3, 0
	xor	a15, a15, a14
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s5A:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s5A_p
	l16ui	a15, a13, 0
	slli	a14, a6, 8
	add.n	a14, a14, a4
	sub	a14, a14, a15
	srai	a8, a14, 31
	addx4	a12, a12, a10
	sext	a7, a14, 15
	addi.n	a8, a8, 1
	addi.n	a2, a2, 4
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s5A_p:
	j	plain
	.align	4
s5B:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s5B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s5B_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s5C:
	l8ui	a12, a3, 0
	extui	a8, a4, 0, 1
	extui	a4, a4, 1, 7
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
s5D:
	l8ui	a12, a3, 0
	mov.n	a5, a4
	sext	a7, a5, 7
	addx4	a12, a12, a10
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
s5E:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s5E_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sub	a14, a6, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s5E_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a6, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin3
	.align	4
s5F:
	l16ui	a13, a3, 0
	addi.n	a2, a2, 3
	add.n	a14, a13, a11
	l8ui	a12, a14, 0
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
s60:
	l8ui	a12, a3, 0
	movi.n	a8, 0
	addi.n	a2, a2, 2
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
s62:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s62_i
	l8ui	a15, a13, 0
	movi.n	a14, 8
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s62_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 8
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s63:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s63_i
	l8ui	a15, a13, 0
	bbci	a15, 3, s63_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s63_back
	bgez	a2, .Li_leave_0_2
	jx	a12
s63_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
s63_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 3, s63_t
	j	fin3
s63_t:
	j	take3
s63_back:
	j	back
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_3:
	j	leave
	.align	4
#endif
s64:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s64_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_3
#else
	bgez	a2, .Li_leave_0_2
#endif
	jx	a12
s64_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin2
	.align	4
s65:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s65_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_3
#else
	bgez	a2, .Li_leave_0_2
#endif
	jx	a12
s65_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin3
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_3:
	j	leave
	.align	4
#endif
s66:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, s66_i
	l8ui	a15, a13, 0
	l8ui	a12, a3, 0
	addi.n	a2, a2, 3
	sub	a14, a4, a15
	srai	a8, a14, 31
	addx4	a12, a12, a10
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s66_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin1
	.align	4
s67:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s67_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s67_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	bgez	a2, .Li_leave_0_3
	jx	a12
s67_p:
	j	plain
s67_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin2
	.align	4
s68:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	sub	a14, a4, a15
	srai	a8, a14, 31
	addx4	a12, a12, a10
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
s69:
	l8ui	a15, a3, 0
	l8ui	a13, a3, 1
	l8ui	a12, a3, 2
	addi	a14, a15, 16
	bbsi	a14, 8, s69_p
	addi	a14, a13, 16
	add.n	a15, a15, a9
	bbsi	a14, 8, s69_p
	add.n	a13, a13, a9
	l8ui	a14, a15, 0
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 6
	sub	a14, a15, a14
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s69_p:
	j	plain
	.align	4
s6A:
	l16ui	a13, a3, 0
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s6A_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	l8ui	a12, a3, 2
	extui	a15, a15, 0, 1
	movi.n	a14, 1
	xor	a15, a15, a14
	addx4	a12, a12, a10
	and	a8, a8, a15
	addi.n	a2, a2, 4
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s6A_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	extui	a15, a15, 0, 1
	movi.n	a14, 1
	xor	a15, a15, a14
	and	a8, a8, a15
	j	fin3
	.align	4
s6B:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s6B_i
	l8ui	a15, a13, 0
	slli	a14, a8, 7
	addi.n	a2, a2, 4
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	add.n	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s6B_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a8, 7
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	add.n	a15, a15, a14
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s6C:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s6C_i
	l8ui	a15, a13, 0
	slli	a14, a8, 7
	addi.n	a2, a2, 5
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	add.n	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s6C_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a8, 7
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	add.n	a15, a15, a14
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s6D:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	addi.n	a2, a2, 4
	add.n	a14, a14, a13
#ifndef BOARD_HAS_PSRAM
	s8i	a6, a14, 0
	l8ui	a12, a3, 0
#endif
	addi.n	a13, a13, -1
	extui	a13, a13, 0, 8
#ifdef BOARD_HAS_PSRAM
	s8i	a6, a14, 0
	s32i.n	a13, a1, 4
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a13, a1, 4
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
s6E:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s6E_p
	l8ui	a15, a13, 0
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	beqz	a15, s6E_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s6E_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s6E_p:
	j	plain
	.align	4
s6F:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	addi.n	a15, a13, 2
	add.n	a14, a14, a13
	bbsi	a15, 8, s6F_p
	addi.n	a14, a14, 1
	l16ui	a13, a14, 0
	s32i.n	a15, a1, 4
	addi.n	a2, a2, 5
	add.n	a14, a13, a11
	l8ui	a12, a14, 0
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s6F_p:
	j	plain
	.align	4
s70:
	l32i.n	a13, a1, 12
	bbci	a13, 7, s70_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s70_back
	bgez	a2, .Li_leave_0_3
	jx	a12
s70_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s70_back:
	j	back
	.align	4
s72:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s72_i
	l8ui	a15, a13, 0
	movi	a14, 247
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s72_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 247
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s73:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s73_i
	l8ui	a15, a13, 0
	bbsi	a15, 3, s73_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s73_back
	bgez	a2, .Li_leave_0_3
	jx	a12
s73_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s73_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 3, s73_t
	j	fin3
s73_t:
	j	take3
s73_back:
	j	back
	.align	4
s74:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s74_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s74_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin2
	.align	4
s75:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s75_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s75_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin3
	.align	4
s76:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s76_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s76_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin3
	.align	4
s77:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s77_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s77_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	bgez	a2, .Li_leave_0_3
	jx	a12
s77_p:
	j	plain
s77_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a4, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin2
	.align	4
s78:
	l8ui	a13, a3, 1
	l8ui	a12, a3, 2
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s78_i
	l8ui	a15, a13, 0
	l8ui	a14, a3, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	sub	a14, a15, a14
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s78_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l8ui	a14, a3, 0
	sub	a14, a15, a14
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin3
	.align	4
s7A:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s7A_p
	l16ui	a15, a13, 0
	slli	a13, a6, 8
	add.n	a13, a13, a4
	add.n	a0, a13, a15
	xor	a14, a13, a0
	xor	a12, a14, a15
	srli	a12, a12, 8
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	srli	a15, a15, 8
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a6, a0, 8, 8
	extui	a8, a0, 16, 1
	sext	a7, a0, 15
	addi.n	a2, a2, 5
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s7A_p:
	j	plain
	.align	4
s7B:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s7B_i
	l8ui	a15, a13, 0
	slli	a14, a8, 7
	addi.n	a2, a2, 5
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	add.n	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s7B_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	slli	a14, a8, 7
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 7
	add.n	a15, a15, a14
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s7C:
	slli	a14, a8, 7
	l8ui	a12, a3, 0
	extui	a8, a4, 0, 1
	extui	a4, a4, 1, 7
	add.n	a4, a4, a14
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
s7D:
	l8ui	a12, a3, 0
	mov.n	a4, a5
	sext	a7, a4, 7
	addx4	a12, a12, a10
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
s7E:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s7E_i
	l8ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	sub	a14, a6, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s7E_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	sub	a14, a6, a15
	srai	a8, a14, 31
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	j	fin2
	.align	4
s80:
	l8ui	a12, a3, 0
	movi.n	a8, 1
	addi.n	a2, a2, 2
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
s82:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s82_i
	l8ui	a15, a13, 0
	movi.n	a14, 16
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s82_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 16
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s83:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s83_i
	l8ui	a15, a13, 0
	bbci	a15, 4, s83_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s83_back
	bgez	a2, .Li_leave_0_3
	jx	a12
s83_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
s83_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 4, s83_t
	j	fin3
s83_t:
	j	take3
s83_back:
	j	back
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_4:
	j	leave
	.align	4
#endif
s84:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s84_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 3
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_4
#else
	bgez	a2, .Li_leave_0_3
#endif
	jx	a12
s84_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_4:
	j	leave
	.align	4
#endif
s85:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s85_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 2
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s85_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin3
	.align	4
s86:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, s86_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 3
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 0
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s86_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin1
	.align	4
s87:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s87_p
	l16ui	a13, a13, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s87_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s87_p:
	j	plain
s87_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
s88:
	l8ui	a15, a3, 0
	addi.n	a2, a2, 2
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
s8A:
	l16ui	a13, a3, 0
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s8A_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	l8ui	a12, a3, 2
	extui	a15, a15, 0, 1
	xor	a8, a8, a15
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s8A_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	extui	a15, a15, 0, 1
	xor	a8, a8, a15
	j	fin3
	.align	4
s8B:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s8B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s8B_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s8C:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, s8C_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s8C_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
s8D:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	mov.n	a6, a15
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
s8E:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	l8ui	a12, a3, 0
	addi.n	a13, a13, 1
	extui	a13, a13, 0, 8
	add.n	a14, a14, a13
	l8ui	a15, a14, 0
	s32i.n	a13, a1, 4
	addx4	a12, a12, a10
	extui	a14, a15, 1, 1
	extui	a13, a15, 7, 1
	addi.n	a14, a14, -1
	slli	a13, a13, 31
	extui	a14, a14, 0, 16
	or	a7, a13, a14
	slli	a13, a15, 1
	s32i.n	a13, a1, 12
	s32i.n	a13, a1, 16
	movi.n	a13, 20
	and	a13, a13, a15
	s32i.n	a13, a1, 20
	extui	a13, a15, 5, 1
	slli	a13, a13, 8
	add.n	a9, a11, a13
	extui	a8, a15, 0, 1
	s32i.n	a9, a1, 48
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
s8F:
	l8ui	a13, a3, 1
	l8ui	a15, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s8F_i
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s8F_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	l8ui	a15, a3, 0
	call0	wr_io
	j	fin3
	.align	4
s90:
	bnez	a8, s90_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s90_back
	bgez	a2, .Li_leave_0_4
	jx	a12
s90_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s90_back:
	j	back
	.align	4
s92:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s92_i
	l8ui	a15, a13, 0
	movi	a14, 239
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s92_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 239
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
s93:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s93_i
	l8ui	a15, a13, 0
	bbsi	a15, 4, s93_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, s93_back
	bgez	a2, .Li_leave_0_4
	jx	a12
s93_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s93_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 4, s93_t
	j	fin3
s93_t:
	j	take3
s93_back:
	j	back
	.align	4
s94:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s94_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s94_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
s95:
	l16ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s95_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 2
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s95_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin3
	.align	4
s96:
	l16ui	a13, a3, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s96_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 2
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s96_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin3
	.align	4
s97:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s97_p
	l16ui	a13, a13, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, s97_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 6
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s97_p:
	j	plain
s97_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
s9A:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, s9A_p
	l16ui	a15, a13, 0
	movi.n	a14, -1
	slli	a13, a6, 8
	xor	a15, a15, a14
	add.n	a13, a13, a4
	extui	a15, a15, 0, 16
	add.n	a0, a13, a15
	addi.n	a0, a0, 1
	xor	a14, a13, a0
	xor	a12, a14, a15
	srli	a12, a12, 8
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	srli	a15, a15, 8
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a6, a0, 8, 8
	extui	a8, a0, 16, 1
	sext	a7, a0, 15
	addi.n	a2, a2, 5
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s9A_p:
	j	plain
	.align	4
s9B:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, s9B_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
s9B_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	addi.n	a15, a15, -1
	extui	a15, a15, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
s9C:
	l8ui	a12, a3, 0
	addi.n	a4, a4, -1
	extui	a4, a4, 0, 8
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
s9D:
	l8ui	a12, a3, 0
	l32i.n	a5, a1, 4
	addi.n	a2, a2, 2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
s9F:
	l8ui	a12, a3, 0
	slli	a13, a4, 8
	add.n	a13, a13, a4
	extui	a4, a13, 4, 8
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 5
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
sA0:
	l32i.n	a13, a1, 20
	l8ui	a12, a3, 0
	movi.n	a14, 4
	or	a13, a13, a14
	addx4	a12, a12, a10
	s32i.n	a13, a1, 20
	addi.n	a2, a2, 3
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_5:
	j	leave
	.align	4
#endif
sA2:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sA2_i
	l8ui	a15, a13, 0
	movi.n	a14, 32
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
sA2_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 32
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
sA3:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sA3_i
	l8ui	a15, a13, 0
	bbci	a15, 5, sA3_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sA3_back
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
sA3_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
sA3_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 5, sA3_t
	j	fin3
sA3_t:
	j	take3
sA3_back:
	j	back
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_5:
	j	leave
	.align	4
#endif
sA4:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sA4_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 3
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sA4_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
sA5:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sA5_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 4
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 2
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sA5_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin3
	.align	4
sA6:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, sA6_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 3
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 0
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sA6_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin1
	.align	4
sA7:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sA7_p
	l16ui	a13, a13, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sA7_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 6
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sA7_p:
	j	plain
sA7_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
sA8:
	l8ui	a15, a3, 0
	movi	a14, 255
	addi.n	a2, a2, 2
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
sAA:
	l16ui	a13, a3, 0
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sAA_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	l8ui	a12, a3, 2
	extui	a15, a15, 0, 1
	mov.n	a8, a15
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sAA_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	extui	a14, a14, 13, 3
	ssr	a14
	srl	a15, a15
	extui	a15, a15, 0, 1
	mov.n	a8, a15
	j	fin3
	.align	4
sAB:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sAB_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 4
	addi.n	a15, a15, 1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sAB_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	addi.n	a15, a15, 1
	extui	a15, a15, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
sAC:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sAC_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	addi.n	a15, a15, 1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	sext	a7, a15, 7
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sAC_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	addi.n	a15, a15, 1
	extui	a15, a15, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin3
	.align	4
sAD:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	sub	a14, a6, a15
	srai	a8, a14, 31
	addx4	a12, a12, a10
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
sAE:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	l8ui	a12, a3, 0
	addi.n	a13, a13, 1
	extui	a13, a13, 0, 8
	add.n	a14, a14, a13
	addx4	a12, a12, a10
	l8ui	a4, a14, 0
	s32i.n	a13, a1, 4
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
sAF:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, sAF_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 0
	addi.n	a5, a5, 1
	extui	a5, a5, 0, 8
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sAF_i:
	addi.n	a5, a5, 1
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	mov.n	a15, a4
	extui	a5, a5, 0, 8
	call0	wr_io
	j	fin1
	.align	4
sB0:
	beqz	a8, sB0_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sB0_back
	bgez	a2, .Li_leave_0_5
	jx	a12
sB0_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB0_back:
	j	back
	.align	4
sB2:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sB2_i
	l8ui	a15, a13, 0
	movi	a14, 223
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB2_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 223
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
sB3:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sB3_i
	l8ui	a15, a13, 0
	bbsi	a15, 5, sB3_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sB3_back
	bgez	a2, .Li_leave_0_5
	jx	a12
sB3_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB3_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 5, sB3_t
	j	fin3
sB3_t:
	j	take3
sB3_back:
	j	back
	.align	4
sB4:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sB4_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 4
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB4_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
sB5:
	l16ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sB5_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 5
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 2
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB5_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin3
	.align	4
sB6:
	l16ui	a13, a3, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sB6_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 5
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 2
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB6_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin3
	.align	4
sB7:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sB7_p
	l16ui	a13, a13, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sB7_i
	l8ui	a15, a13, 0
	movi	a14, 255
	addi.n	a2, a2, 6
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	s32i.n	a12, a1, 16
	l8ui	a12, a3, 1
	xor	a15, a15, a0
	and	a15, a15, a14
	addx4	a12, a12, a10
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sB7_p:
	j	plain
sB7_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 255
	xor	a15, a15, a14
	add.n	a0, a4, a15
	add.n	a0, a0, a8
	xor	a14, a4, a0
	xor	a12, a14, a15
	xor	a15, a15, a0
	and	a15, a15, a14
	s32i.n	a12, a1, 16
	s32i.n	a15, a1, 12
	extui	a4, a0, 0, 8
	extui	a8, a0, 8, 1
	sext	a7, a0, 7
	j	fin2
	.align	4
sBA:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sBA_p
	l16ui	a15, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	extui	a4, a15, 0, 8
	extui	a6, a15, 8, 8
	sext	a7, a15, 15
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sBA_p:
	j	plain
	.align	4
sBB:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sBB_i
	l8ui	a15, a13, 0
	addi.n	a2, a2, 5
	addi.n	a15, a15, 1
	extui	a15, a15, 0, 8
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
sBB_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	addi.n	a15, a15, 1
	extui	a15, a15, 0, 8
	sext	a7, a15, 7
	call0	wr_io
	j	fin2
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_6:
	j	leave
	.align	4
#endif
sBC:
	l8ui	a12, a3, 0
	addi.n	a4, a4, 1
	extui	a4, a4, 0, 8
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
sBD:
	l8ui	a12, a3, 0
	s32i.n	a5, a1, 4
	addi.n	a2, a2, 2
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
sBF:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, sBF_i
	l8ui	a12, a3, 0
	l8ui	a4, a13, 0
	addi.n	a5, a5, 1
	addx4	a12, a12, a10
	sext	a7, a4, 7
	extui	a5, a5, 0, 8
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
sBF_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	addi.n	a5, a5, 1
	sext	a7, a4, 7
	extui	a5, a5, 0, 8
	j	fin1
	.align	4
sC0:
	l32i.n	a13, a1, 20
	l8ui	a12, a3, 0
	movi.n	a14, 16
	and	a13, a13, a14
	addx4	a12, a12, a10
	s32i.n	a13, a1, 20
	addi.n	a2, a2, 3
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_6:
	j	leave
	.align	4
#endif
sC2:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sC2_i
	l8ui	a15, a13, 0
	movi.n	a14, 64
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC2_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi.n	a14, 64
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
sC3:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sC3_i
	l8ui	a15, a13, 0
	bbci	a15, 6, sC3_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sC3_back
	bgez	a2, .Li_leave_0_6
	jx	a12
sC3_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC3_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 6, sC3_t
	j	fin3
sC3_t:
	j	take3
sC3_back:
	j	back
	.align	4
sC4:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sC4_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 4
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC4_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin2
	.align	4
sC5:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sC5_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC5_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin3
	.align	4
sC6:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, sC6_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 0
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC6_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin1
	.align	4
sC7:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sC7_p
	l16ui	a13, a13, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sC7_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC7_p:
	j	plain
sC7_i:
	addi.n	a2, a2, 7
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin2
	.align	4
sC8:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	sub	a14, a5, a15
	srai	a8, a14, 31
	addx4	a12, a12, a10
	sext	a7, a14, 7
	addi.n	a8, a8, 1
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sC9:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sC9_i
	s8i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sC9_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	mov.n	a15, a5
	call0	wr_io
	j	fin3
	.align	4
sCA:
	l16ui	a13, a3, 0
	movi.n	a0, 1
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sCA_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssl	a14
	sll	a0, a0
	sll	a14, a8
	or	a15, a15, a0
	xor	a15, a15, a0
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 6
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sCA_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	movi.n	a0, 1
	extui	a14, a14, 13, 3
	ssl	a14
	sll	a0, a0
	sll	a14, a8
	or	a15, a15, a0
	xor	a15, a15, a0
	or	a15, a15, a14
	call0	wr_io
	j	fin3
	.align	4
sCB:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sCB_i
	s8i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 4
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sCB_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	mov.n	a15, a6
	call0	wr_io
	j	fin2
	.align	4
sCC:
	l16ui	a13, a3, 0
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sCC_i
	s8i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sCC_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	mov.n	a15, a6
	call0	wr_io
	j	fin3
	.align	4
sCD:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	mov.n	a5, a15
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sCE:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	l8ui	a12, a3, 0
	addi.n	a13, a13, 1
	extui	a13, a13, 0, 8
	add.n	a14, a14, a13
	addx4	a12, a12, a10
	l8ui	a5, a14, 0
	s32i.n	a13, a1, 4
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sCF:
	l8ui	a12, a3, 0
	mul16u	a15, a6, a4
	extui	a6, a15, 8, 8
	addx4	a12, a12, a10
	extui	a4, a15, 0, 8
	sext	a7, a6, 7
	addi.n	a2, a2, 9
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sD0:
	slli	a13, a7, 1
	beqz	a13, sD0_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sD0_back
	bgez	a2, .Li_leave_0_6
	jx	a12
sD0_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD0_back:
	j	back
	.align	4
sD2:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sD2_i
	l8ui	a15, a13, 0
	movi	a14, 191
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD2_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 191
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
sD3:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sD3_i
	l8ui	a15, a13, 0
	bbsi	a15, 6, sD3_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sD3_back
	bgez	a2, .Li_leave_0_6
	jx	a12
sD3_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD3_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 6, sD3_t
	j	fin3
sD3_t:
	j	take3
sD3_back:
	j	back
	.align	4
sD4:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sD4_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 5
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD4_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin2
	.align	4
sD5:
	l16ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sD5_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 6
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD5_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin3
	.align	4
sD6:
	l16ui	a13, a3, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sD6_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 6
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD6_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin3
	.align	4
sD7:
	l8ui	a13, a3, 0
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sD7_p
	l16ui	a13, a13, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sD7_i
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 7
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD7_p:
	j	plain
sD7_i:
	addi.n	a2, a2, 7
	sub	a13, a13, a11
	mov.n	a15, a4
	call0	wr_io
	j	fin2
	.align	4
sD8:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sD8_i
	s8i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 4
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD8_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	mov.n	a15, a5
	call0	wr_io
	j	fin2
	.align	4
sD9:
	l8ui	a13, a3, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sD9_i
	s8i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 5
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sD9_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	mov.n	a15, a5
	call0	wr_io
	j	fin2
	.align	4
sDA:
	l8ui	a13, a3, 0
	slli	a15, a6, 8
	add.n	a15, a15, a4
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sDA_p
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 5
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sDA_p:
	j	plain
	.align	4
sDB:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sDB_i
	s8i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a2, a2, 5
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sDB_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	mov.n	a15, a6
	call0	wr_io
	j	fin2
	.align	4
sDC:
	l8ui	a12, a3, 0
	addi.n	a6, a6, -1
	extui	a6, a6, 0, 8
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sDD:
	l8ui	a12, a3, 0
	mov.n	a4, a6
	sext	a7, a4, 7
	addx4	a12, a12, a10
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sDE:
	l8ui	a13, a3, 0
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sDE_p
	l8ui	a15, a13, 0
	beq	a15, a4, sDE_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 8
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sDE_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 6
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sDE_p:
	j	plain
	.align	4
sE0:
	l8ui	a12, a3, 0
	movi.n	a13, 0
	s32i.n	a13, a1, 12
	addx4	a12, a12, a10
	s32i.n	a13, a1, 16
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
sE2:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sE2_i
	l8ui	a15, a13, 0
	movi	a14, 128
	addi.n	a2, a2, 4
	or	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
sE2_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 128
	or	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_7:
	j	leave
	.align	4
#endif
sE3:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sE3_i
	l8ui	a15, a13, 0
	bbci	a15, 7, sE3_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sE3_back
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
sE3_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
sE3_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbsi	a15, 7, sE3_t
	j	fin3
sE3_t:
	j	take3
sE3_back:
	j	back
	.align	4
sE4:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sE4_i
	l8ui	a4, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
sE4_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
sE5:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sE5_i
	l8ui	a4, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
sE5_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_7:
	j	leave
	.align	4
#endif
sE6:
	addi	a14, a5, 16
	add.n	a13, a5, a9
	bbsi	a14, 8, sE6_i
	l8ui	a12, a3, 0
	l8ui	a4, a13, 0
	addi.n	a2, a2, 3
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sE6_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin1
	.align	4
sE7:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sE7_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sE7_i
	l8ui	a4, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_7
	jx	a12
sE7_p:
	j	plain
sE7_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
sE8:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	mov.n	a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
sE9:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sE9_i
	l8ui	a5, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sext	a7, a5, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sE9_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a5, a15
	sext	a7, a5, 7
	j	fin3
	.align	4
sEA:
	l16ui	a13, a3, 0
	movi.n	a0, 1
	extui	a13, a13, 0, 13
	extui	a14, a13, 8, 8
	addi.n	a14, a14, 1
	extui	a14, a14, 1, 7
	add.n	a13, a13, a11
	beqz	a14, sEA_i
	l16ui	a14, a3, 0
	l8ui	a15, a13, 0
	extui	a14, a14, 13, 3
	ssl	a14
	sll	a0, a0
	xor	a15, a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sEA_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	l16ui	a14, a3, 0
	movi.n	a0, 1
	extui	a14, a14, 13, 3
	ssl	a14
	sll	a0, a0
	xor	a15, a15, a0
	call0	wr_io
	j	fin3
	.align	4
sEB:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sEB_i
	l8ui	a6, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	sext	a7, a6, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sEB_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a6, a15
	sext	a7, a6, 7
	j	fin2
	.align	4
sEC:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sEC_i
	l8ui	a6, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sext	a7, a6, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sEC_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a6, a15
	sext	a7, a6, 7
	j	fin3
	.align	4
sED:
	l8ui	a12, a3, 0
	movi.n	a13, 1
	xor	a8, a8, a13
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
sEE:
	l32i.n	a13, a1, 4
	l32i.n	a14, a1, 8
	l8ui	a12, a3, 0
	addi.n	a13, a13, 1
	extui	a13, a13, 0, 8
	add.n	a14, a14, a13
	addx4	a12, a12, a10
	l8ui	a6, a14, 0
	s32i.n	a13, a1, 4
	addi.n	a2, a2, 4
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
sF0:
	slli	a13, a7, 1
	bnez	a13, sF0_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 4
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sF0_back
	bgez	a2, .Li_leave_0_7
	jx	a12
sF0_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 2
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF0_back:
	j	back
	.align	4
sF2:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sF2_i
	l8ui	a15, a13, 0
	movi	a14, 127
	addi.n	a2, a2, 4
	and	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF2_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	movi	a14, 127
	and	a15, a15, a14
	call0	wr_io
	j	fin2
	.align	4
sF3:
	l8ui	a13, a3, 0
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sF3_i
	l8ui	a15, a13, 0
	bbsi	a15, 7, sF3_n
	l8ui	a15, a3, 1
	addi.n	a13, a3, 2
	addi.n	a2, a2, 7
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi	a15, a15, 16
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltui	a15, 16, sF3_back
	bgez	a2, .Li_leave_0_7
	jx	a12
sF3_n:
	l8ui	a12, a3, 2
	addi.n	a2, a2, 5
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF3_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	bbci	a15, 7, sF3_t
	j	fin3
sF3_t:
	j	take3
sF3_back:
	j	back
	.align	4
sF4:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sF4_i
	l8ui	a4, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sext	a7, a4, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF4_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
sF5:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sF5_i
	l8ui	a4, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF5_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
sF6:
	l16ui	a13, a3, 0
	l8ui	a12, a3, 2
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sF6_i
	l8ui	a4, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 5
	sext	a7, a4, 7
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF6_i:
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin3
	.align	4
sF7:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 17
	add.n	a13, a13, a9
	bbsi	a14, 8, sF7_p
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a6
	extui	a13, a13, 0, 16
	extui	a14, a13, 8, 8
	add.n	a13, a13, a11
	beqz	a14, sF7_i
	l8ui	a4, a13, 0
	addi.n	a2, a2, 6
	addi.n	a3, a3, 2
	sext	a7, a4, 7
	bgez	a2, .Li_leave_0_7
	jx	a12
sF7_p:
	j	plain
sF7_i:
	addi.n	a2, a2, 6
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a4, a15
	sext	a7, a4, 7
	j	fin2
	.align	4
sF8:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sF8_i
	l8ui	a5, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 3
	sext	a7, a5, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF8_i:
	addi.n	a2, a2, 3
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a5, a15
	sext	a7, a5, 7
	j	fin2
	.align	4
sF9:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a6
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sF9_i
	l8ui	a5, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sext	a7, a5, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sF9_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a5, a15
	sext	a7, a5, 7
	j	fin2
	.align	4
sFA:
	l8ui	a15, a3, 0
	l8ui	a13, a3, 1
	addi	a14, a15, 16
	bbsi	a14, 8, sFA_p
	addi	a14, a13, 16
	add.n	a13, a13, a9
	add.n	a15, a15, a9
	bbsi	a14, 8, sFA_i
	l8ui	a15, a15, 0
	addi.n	a2, a2, 5
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addi.n	a3, a3, 3
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sFA_p:
	j	plain
sFA_i:
	l8ui	a15, a3, 0
	addi.n	a2, a2, 5
	sub	a13, a13, a11
	add.n	a15, a15, a9
	l8ui	a15, a15, 0
	call0	wr_io
	j	fin3
	.align	4
sFB:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a5
	extui	a13, a13, 0, 8
	addi	a14, a13, 16
	add.n	a13, a13, a9
	bbsi	a14, 8, sFB_i
	l8ui	a6, a13, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 4
	sext	a7, a6, 7
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sFB_i:
	addi.n	a2, a2, 4
	sub	a13, a13, a11
	call0	rd_io
	mov.n	a6, a15
	sext	a7, a6, 7
	j	fin2
	.align	4
sFC:
	l8ui	a12, a3, 0
	addi.n	a6, a6, 1
	extui	a6, a6, 0, 8
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
sFD:
	l8ui	a12, a3, 0
	mov.n	a6, a4
	sext	a7, a6, 7
	addx4	a12, a12, a10
	addi.n	a2, a2, 2
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
sFE:
	addi.n	a6, a6, -1
	extui	a6, a6, 0, 8
	beqz	a6, sFE_n
	l8ui	a15, a3, 0
	addi.n	a13, a3, 1
	addi.n	a2, a2, 6
	sext	a15, a15, 7
	add.n	a14, a13, a15
	l8ui	a12, a14, 0
	addi.n	a3, a14, 1
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
sFE_n:
	l8ui	a12, a3, 1
	addi.n	a2, a2, 4
	addi.n	a3, a3, 2
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.end	no-transform
	.section .dram1.spcx, "aw"
	.align	4
sn_spcx_tab:
	.word	s00, plain, s02, s03, s04, s05, s06, s07
	.word	s08, s09, s0A, s0B, s0C, s0D, s0E, plain
	.word	s10, plain, s12, s13, s14, s15, s16, s17
	.word	s18, plain, s1A, s1B, s1C, s1D, s1E, s1F
	.word	s20, plain, s22, s23, s24, s25, s26, s27
	.word	s28, s29, s2A, s2B, s2C, s2D, s2E, s2F
	.word	s30, plain, s32, s33, s34, s35, s36, s37
	.word	s38, plain, s3A, s3B, s3C, s3D, s3E, s3F
	.word	s40, plain, s42, s43, s44, s45, s46, s47
	.word	s48, s49, s4A, s4B, s4C, s4D, s4E, s4F
	.word	s50, plain, s52, s53, s54, s55, s56, s57
	.word	s58, plain, s5A, s5B, s5C, s5D, s5E, s5F
	.word	s60, plain, s62, s63, s64, s65, s66, s67
	.word	s68, s69, s6A, s6B, s6C, s6D, s6E, s6F
	.word	s70, plain, s72, s73, s74, s75, s76, s77
	.word	s78, plain, s7A, s7B, s7C, s7D, s7E, plain
	.word	s80, plain, s82, s83, s84, s85, s86, s87
	.word	s88, plain, s8A, s8B, s8C, s8D, s8E, s8F
	.word	s90, plain, s92, s93, s94, s95, s96, s97
	.word	plain, plain, s9A, s9B, s9C, s9D, plain, s9F
	.word	sA0, plain, sA2, sA3, sA4, sA5, sA6, sA7
	.word	sA8, plain, sAA, sAB, sAC, sAD, sAE, sAF
	.word	sB0, plain, sB2, sB3, sB4, sB5, sB6, sB7
	.word	plain, plain, sBA, sBB, sBC, sBD, plain, sBF
	.word	sC0, plain, sC2, sC3, sC4, sC5, sC6, sC7
	.word	sC8, sC9, sCA, sCB, sCC, sCD, sCE, sCF
	.word	sD0, plain, sD2, sD3, sD4, sD5, sD6, sD7
	.word	sD8, sD9, sDA, sDB, sDC, sDD, sDE, plain
	.word	sE0, plain, sE2, sE3, sE4, sE5, sE6, sE7
	.word	sE8, sE9, sEA, sEB, sEC, sED, sEE, plain
	.word	sF0, plain, sF2, sF3, sF4, sF5, sF6, sF7
	.word	sF8, sF9, sFA, sFB, sFC, sFD, sFE, plain
