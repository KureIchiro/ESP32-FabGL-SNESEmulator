/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_cpux.S: the fast 65C816. Made by tools/gen_cpux.py: do not change it here
 *
 *  a2 clocks (negative: time left)   a3 host address of the program   a4 A   a5 X   a6 Y   a7 N and Z   a8 carry
 *  (a3 is one byte behind the opcode)   a9 2 = slow program memory   a10 table of handlers   a11 sn_core   a12 next handler   a13-a15, a0 free
 * ============================================================================ */
	.section .iram1.cpux, "ax"
	.begin	no-transform
	.align	4
.Lcore:	.word	sn_core
.Lc_0x1FFF:	.word	0x1FFF
.Lc_sn_cpux_tab:	.word	sn_cpux_tab
.Lc_0x1F01:	.word	0x1F01



plain:	movi.n	a12, 1
	j	store
leave:	movi.n	a12, 0
store:	s32i.n	a2, a11, 0
	s32i	a3, a11, 72
	s32i.n	a4, a11, 4
	s32i.n	a5, a11, 8
	s32i.n	a6, a11, 12
	s32i	a7, a11, 64
	s32i	a8, a11, 68
	s32i	a9, a11, 76
	s32i	a10, a11, 80
	l32i.n	a0, a1, 0
	mov.n	a2, a12
	retw.n

 
	.align	4
	.global	sn_cpux_run
	.type	sn_cpux_run, @function
sn_cpux_run:
	entry	a1, 48
	l32r	a11, .Lcore
	s32i.n	a0, a1, 0
	movi.n	a14, 15
	l32i	a3, a11, 72
	l32i	a10, a11, 80
	l32i	a15, a11, 92
	addi.n	a12, a3, -1
	l32i.n	a2, a11, 0
	l8ui	a12, a12, 0
	min	a15, a15, a14               
	s32i	a15, a11, 92
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	l32i.n	a4, a11, 4
	l32i.n	a5, a11, 8
	l32i.n	a6, a11, 12
	l32i	a7, a11, 64
	l32i	a8, a11, 68
	l32i	a9, a11, 76
	jx	a12

 
	.macro	IOIN
	slli	a12, a14, 3
	addx2	a10, a14, a14
	s32i.n	a8, a1, 4
	s32i.n	a9, a1, 8
	add.n	a10, a10, a10
	moveqz	a12, a10, a9                
	s32i	a14, a11, 148
	add.n	a2, a2, a12
	s32i.n	a2, a11, 0
	.endm
	.macro	IOOUT
	l32r	a11, .Lcore
	l32i.n	a8, a1, 4
	l32i.n	a9, a1, 8
	l32i	a10, a11, 80
	l32i.n	a2, a11, 0
	l32i	a14, a11, 148
	.endm
	.align	4
io_r8:	s32i	a10, a11, 80
	IOIN
	mov.n	a10, a13
	call8	sn_io_read
	extui	a15, a10, 0, 8
	IOOUT
	ret.n
	.align	4
io_r16:	s32i	a10, a11, 80
	IOIN
	s32i	a13, a11, 148 + 4
	mov.n	a10, a13
	call8	sn_io_read
	l32r	a11, .Lcore
	extui	a2, a10, 0, 8               
	l32i	a10, a11, 148 + 4
	addi.n	a10, a10, 1
	call8	sn_io_read
	extui	a15, a10, 0, 8
	slli	a15, a15, 8
	or	a15, a15, a2
	IOOUT
	ret.n
	.align	4
io_w8:	s32i	a10, a11, 80
	IOIN
	mov.n	a10, a13
	extui	a11, a15, 0, 8
	call8	sn_io_write
	j	1f
	.align	4
io_w16:	s32i	a10, a11, 80
	IOIN
	s32i	a13, a11, 148 + 4
	mov.n	a2, a15
	mov.n	a10, a13
	extui	a11, a15, 0, 8
	call8	sn_io_write
	l32r	a11, .Lcore
	l32i	a10, a11, 148 + 4
	extui	a11, a2, 8, 8
	addi.n	a10, a10, 1
	call8	sn_io_write
1:	IOOUT
	l32i	a15, a11, 52          
	beqz.n	a15, io_fin
	add.n	a3, a3, a14
	movi.n	a12, 4
	j	store
io_fin:	add.n	a3, a3, a14                 
	addi.n	a12, a3, -1
	l8ui	a12, a12, 0
	bgez	a2, 1f
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	jx	a12
1:	j	leave

 
	.align	4
go16:	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	extui	a15, a13, 0, 16
	extui	a9, a13, 8, 5
	addx8	a3, a14, a13                
	bltz	a14, nomem
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
	sub	a15, a3, a15
	s32i.n	a15, a11, 32
	addi.n	a15, a9, 1
	extui	a9, a14, 29, 1
	addx4	a13, a12, a10
	l32i.n	a13, a13, 0
	add.n	a9, a9, a9
	bbsi	a15, 5, wchk
	bgez	a2, 1f
	jx	a13
1:	j	leave
nomem:	movi.n	a14, 0                      
	s32i.n	a14, a11, 32
	mov.n	a3, a15
	movi.n	a9, 0
slow:	movi.n	a12, 3
	j	store

 
wchk:	l32i.n	a14, a11, 32
	sub	a14, a3, a14
	extui	a15, a14, 13, 3
	beqi	a15, 7, 2f
	l32i.n	a15, a11, 36
	add.n	a14, a14, a15
	extui	a14, a14, 13, 11
	addx4	a14, a14, a11
	l32i	a15, a14, 160
	l32i	a14, a14, 160 + 4
	bne	a15, a14, slow
2:	bgez	a2, 1b
	jx	a13

 
	.align	4
back:	l32i	a15, a11, 88
	l32i	a14, a11, 92
	bgez	a2, 6f
	bne	a15, a3, 3f
	addi.n	a14, a14, 1
	s32i	a14, a11, 92
	bgei	a14, 8, 4f                  
	jx	a13
3:	movi.n	a14, 0
	s32i	a3, a11, 88
	s32i	a14, a11, 92
	jx	a13
6:	j	leave
4:	beqi	a14, 8, 7f
	beqi	a14, 16, 8f
	 
	l32i	a15, a11, 100
	l32i	a14, a11, 104
	bne	a15, a4, 8f
	l32i	a15, a11, 108
	bne	a14, a5, 8f
	l32i	a14, a11, 112
	bne	a15, a6, 8f
	l32i	a15, a11, 116
	bne	a14, a7, 8f
	bne	a15, a8, 8f
	l32i	a14, a11, 96
	neg	a15, a2
	addi.n	a15, a15, -1
	sub	a14, a2, a14                
	quou	a15, a15, a14
	mull	a15, a15, a14
	movi.n	a14, 15
	s32i	a14, a11, 92
	add.n	a2, a2, a15
	jx	a13
8:	s32i	a4, a11, 100
	s32i	a5, a11, 104
	s32i	a6, a11, 108
	s32i	a7, a11, 112
	s32i	a8, a11, 116
	s32i	a2, a11, 96
	movi.n	a14, 16
	s32i	a14, a11, 92
	jx	a13
7:	movi.n	a12, 2
	j	store

	.align	4
.Li_leave_0_0:
	j	leave
	.align	4
x04m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x04m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a0, a7, 31, 1
	and	a14, a15, a4
	or	a15, a15, a4
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	slli	a0, a0, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 50
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x04m0_p:
	j	plain
	.align	4
x04m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x04m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a0, a7, 31, 1
	and	a14, a15, a4
	or	a15, a15, a4
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	slli	a0, a0, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x04m1_p:
	j	plain
	.align	4
x05m0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x05m0_i
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x05m0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r16
	or	a4, a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
x05m1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x05m1_i
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x05m1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r8
	or	a4, a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
x06m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x06m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	slli	a0, a15, 1
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi	a2, a2, 50
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x06m0_p:
	j	plain
	.align	4
x06m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x06m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	slli	a0, a15, 1
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi	a2, a2, 34
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x06m1_p:
	j	plain
	.align	4
x08m0x0:
	movi.n	a13, 0
	extui	a14, a7, 31, 1
	l32i.n	a15, a11, 48
	add.n	a13, a13, a8
	slli	a14, a14, 7
	add.n	a13, a13, a14
	add.n	a13, a13, a15
	l32i.n	a15, a11, 44
	slli	a14, a7, 1
	movi.n	a0, 0
	extui	a15, a15, 31, 1
	slli	a15, a15, 6
	add.n	a13, a13, a15
	movi.n	a15, 2
	movnez	a15, a0, a14
	l32i.n	a14, a11, 28
	add.n	a13, a13, a15
	add.n	a2, a9, a2
	s8i	a13, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
#else
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 20
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x08m0x1:
	movi.n	a13, 16
	extui	a14, a7, 31, 1
	l32i.n	a15, a11, 48
	add.n	a13, a13, a8
	slli	a14, a14, 7
	add.n	a13, a13, a14
	add.n	a13, a13, a15
	l32i.n	a15, a11, 44
	slli	a14, a7, 1
	movi.n	a0, 0
	extui	a15, a15, 31, 1
	slli	a15, a15, 6
	add.n	a13, a13, a15
	movi.n	a15, 2
	movnez	a15, a0, a14
	l32i.n	a14, a11, 28
	add.n	a13, a13, a15
	add.n	a2, a9, a2
	s8i	a13, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
#else
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 20
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x08m1x0:
	movi.n	a13, 32
	extui	a14, a7, 31, 1
	l32i.n	a15, a11, 48
	add.n	a13, a13, a8
	slli	a14, a14, 7
	add.n	a13, a13, a14
	add.n	a13, a13, a15
	l32i.n	a15, a11, 44
	slli	a14, a7, 1
	movi.n	a0, 0
	extui	a15, a15, 31, 1
	slli	a15, a15, 6
	add.n	a13, a13, a15
	movi.n	a15, 2
	movnez	a15, a0, a14
	l32i.n	a14, a11, 28
	add.n	a13, a13, a15
	add.n	a2, a9, a2
	s8i	a13, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
#else
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 20
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x08m1x1:
	movi.n	a13, 48
	extui	a14, a7, 31, 1
	l32i.n	a15, a11, 48
	add.n	a13, a13, a8
	slli	a14, a14, 7
	add.n	a13, a13, a14
	add.n	a13, a13, a15
	l32i.n	a15, a11, 44
	slli	a14, a7, 1
	movi.n	a0, 0
	extui	a15, a15, 31, 1
	slli	a15, a15, 6
	add.n	a13, a13, a15
	movi.n	a15, 2
	movnez	a15, a0, a14
	l32i.n	a14, a11, 28
	add.n	a13, a13, a15
	add.n	a2, a9, a2
	s8i	a13, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
#else
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 20
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x09m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x09m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	or	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x0Am0:
	l8ui	a12, a3, 0
	slli	a0, a4, 1
	extui	a8, a4, 15, 1
	extui	a4, a0, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x0Am1:
	l8ui	a12, a3, 0
	slli	a0, a4, 1
	extui	a8, a4, 7, 1
	extui	a4, a0, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x0B:
	l32i.n	a14, a11, 28
	l32i	a13, a11, 124
	add.n	a2, a9, a2
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a13, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 0
#ifndef BOARD_HAS_PSRAM
	addi	a14, a14, -2
	s32i.n	a14, a11, 28
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 28
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x0Cm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	extui	a0, a7, 31, 1
	slli	a0, a0, 31
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x0Cm0_p
	bbsi	a14, 30, x0Cm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	and	a14, a15, a4
	or	a15, a15, a4
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x0Cm0_p:
	j	plain
	.align	4
x0Cm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	extui	a0, a7, 31, 1
	slli	a0, a0, 31
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x0Cm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a14, a15, a4
	or	a15, a15, a4
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x0Cm1_p:
	j	plain
	.align	4
x0Dm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x0Dm0_p
	bltz	a14, x0Dm0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x0Dm0_p:
	j	plain
x0Dm0_i:
	movi.n	a14, 3
	call0	io_r16
	or	a4, a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
x0Dm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x0Dm1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_0
	jx	a12
x0Dm1_i:
	movi.n	a14, 3
	call0	io_r8
	or	a4, a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
x10:
	l8ui	a12, a3, 1
	bltz	a7, x10_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, x10_wchk
	bltui	a15, 12, x10_back
	bgez	a2, .Li_leave_0_0
	jx	a13
x10_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_0
	jx	a12
x10_wchk:
	j	wchk
x10_back:
	j	back
	.align	4
x14m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x14m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a0, a7, 31, 1
	and	a14, a15, a4
	xor	a15, a15, a14
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	slli	a0, a0, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 50
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x14m0_p:
	j	plain
	.align	4
x14m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x14m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a0, a7, 31, 1
	and	a14, a15, a4
	xor	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	slli	a0, a0, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x14m1_p:
	j	plain
	.align	4
x18:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	movi.n	a8, 0
	addx4	a12, a12, a10
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x1Am0:
	l8ui	a12, a3, 0
	addi.n	a4, a4, 1
	extui	a4, a4, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x1Am1:
	l8ui	a12, a3, 0
	addi.n	a4, a4, 1
	extui	a4, a4, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
	.align	4
x1Bm0:
	mov.n	a13, a4
	extui	a15, a13, 8, 8
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	beqz	a15, x1Bm0_p
	bgeui	a15, 32, x1Bm0_p
	add.n	a14, a14, a13
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x1Bm0_p:
	j	plain
	.align	4
x1Bm1:
	l32i.n	a15, a11, 40
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	slli	a15, a15, 8
	or	a13, a15, a4
	extui	a15, a13, 8, 8
	beqz	a15, x1Bm1_p
	bgeui	a15, 32, x1Bm1_p
	add.n	a14, a14, a13
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x1Bm1_p:
	j	plain
	.align	4
x1Cm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	extui	a0, a7, 31, 1
	slli	a0, a0, 31
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x1Cm0_p
	bbsi	a14, 30, x1Cm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	and	a14, a15, a4
	xor	a15, a15, a14
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x1Cm0_p:
	j	plain
	.align	4
x1Cm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	extui	a0, a7, 31, 1
	slli	a0, a0, 31
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x1Cm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a14, a15, a4
	xor	a15, a15, a14
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a14, a0
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x1Cm1_p:
	j	plain
	.align	4
x1Dm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x1Dm0x0_p
	ball	a13, a15, x1Dm0x0_p
	bltz	a14, x1Dm0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_0
	jx	a12
x1Dm0x0_p:
	j	plain
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_1:
	j	leave
	.align	4
#endif
x1Dm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	bbsi	a13, 24, x1Dm0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x1Dm0x1_p
	addx2	a0, a0, a0
	bltz	a14, x1Dm0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_1
#else
	bgez	a2, .Li_leave_0_0
#endif
	jx	a12
x1Dm0x1_p:
	j	plain
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_1:
	j	leave
	.align	4
#endif
x1Dm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x1Dm1x0_p
	addx4	a12, a12, a10
	bltz	a14, x1Dm1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x1Dm1x0_p:
	j	plain
	.align	4
x1Dm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x1Dm1x1_p
	addx2	a0, a0, a0
	bltz	a14, x1Dm1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x1Dm1x1_p:
	j	plain
	.align	4
x20:
	l32i.n	a14, a11, 32
	addi.n	a0, a3, 2
	l16ui	a13, a3, 0
	sub	a0, a0, a14
	l32i.n	a14, a11, 28
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addi.n	a15, a14, -1
	addi	a14, a14, -2
	s32i.n	a14, a11, 28
	l32i.n	a14, a11, 36
	s16i	a0, a15, 0
	addi	a2, a2, 40
	add.n	a13, a13, a14
	j	go16
	.align	4
x22:
	l32i.n	a14, a11, 32
	addi.n	a0, a3, 3
	l32i.n	a15, a11, 36
	sub	a0, a0, a14
	l32i.n	a14, a11, 28
	l16ui	a13, a3, 0
	extui	a15, a15, 16, 8
	s8i	a15, a14, 0
	addi	a15, a14, -2
	addi	a14, a14, -3
	s16i	a0, a15, 0
	s32i.n	a14, a11, 28
	l8ui	a14, a3, 2
	addx4	a2, a9, a2
	addi	a2, a2, 54
	slli	a14, a14, 16
	s32i.n	a14, a11, 36
	add.n	a13, a13, a14
	j	go16
	.align	4
x24m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x24m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	and	a13, a15, a4
	extui	a0, a15, 15, 1
	slli	a0, a0, 31
	slli	a15, a15, 17
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x24m0_p:
	j	plain
	.align	4
x24m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x24m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	and	a13, a15, a4
	extui	a0, a15, 7, 1
	slli	a0, a0, 31
	slli	a15, a15, 25
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x24m1_p:
	j	plain
	.align	4
x25m0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x25m0_i
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x25m0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r16
	and	a4, a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
x25m1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x25m1_i
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x25m1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r8
	and	a4, a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
x26m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x26m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi	a2, a2, 50
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x26m0_p:
	j	plain
	.align	4
x26m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x26m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi	a2, a2, 34
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x26m1_p:
	j	plain
	.align	4
x28m0x0:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	addi.n	a14, a14, 1
	bbsi	a13, 3, x28m0x0_p
	bnez	a15, x28m0x0_p
	s32i.n	a14, a11, 28
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbci	a13, 4, x28m0x0_1
	extui	a5, a5, 0, 8
	extui	a6, a6, 0, 8
x28m0x0_1:
	bbci	a13, 5, x28m0x0_2
	extui	a14, a4, 8, 8
	s32i.n	a14, a11, 40
	extui	a4, a4, 0, 8
x28m0x0_2:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi	a2, a2, 26
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x28m0x0_p:
	j	plain
	.align	4
x28m0x1:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	addi.n	a14, a14, 1
	bbsi	a13, 3, x28m0x1_p
	bnez	a15, x28m0x1_p
	s32i.n	a14, a11, 28
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbci	a13, 5, x28m0x1_1
	extui	a14, a4, 8, 8
	s32i.n	a14, a11, 40
	extui	a4, a4, 0, 8
x28m0x1_1:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi	a2, a2, 26
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x28m0x1_p:
	j	plain
	.align	4
x28m1x0:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	addi.n	a14, a14, 1
	bbsi	a13, 3, x28m1x0_p
	bnez	a15, x28m1x0_p
	s32i.n	a14, a11, 28
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbci	a13, 4, x28m1x0_1
	extui	a5, a5, 0, 8
	extui	a6, a6, 0, 8
x28m1x0_1:
	bbsi	a13, 5, x28m1x0_2
	l32i.n	a14, a11, 40
	slli	a14, a14, 8
	or	a4, a4, a14
x28m1x0_2:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi	a2, a2, 26
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x28m1x0_p:
	j	plain
	.align	4
x28m1x1:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	addi.n	a14, a14, 1
	bbsi	a13, 3, x28m1x1_p
	bnez	a15, x28m1x1_p
	s32i.n	a14, a11, 28
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbsi	a13, 5, x28m1x1_1
	l32i.n	a14, a11, 40
	slli	a14, a14, 8
	or	a4, a4, a14
x28m1x1_1:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi	a2, a2, 26
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x28m1x1_p:
	j	plain
	.align	4
x29m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
x29m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	and	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
x2Am0:
	slli	a0, a4, 1
	l8ui	a12, a3, 0
	add.n	a0, a0, a8
	extui	a8, a4, 15, 1
	extui	a4, a0, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
x2Am1:
	slli	a0, a4, 1
	l8ui	a12, a3, 0
	add.n	a0, a0, a8
	extui	a8, a4, 7, 1
	extui	a4, a0, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
x2B:
	l32i.n	a14, a11, 28
	movi.n	a0, 0
	l8ui	a12, a3, 0
	addi.n	a15, a14, 1
	addi.n	a14, a14, 2
	l16ui	a13, a15, 0
	s32i.n	a14, a11, 28
	l32i.n	a14, a11, 60
	l32r	a15, .Lc_0x1F01
	add.n	a2, a9, a2
	add.n	a14, a14, a13
	sub	a15, a13, a15
	movgez	a14, a0, a15
	s32i.n	a14, a11, 20
	extui	a15, a13, 0, 8
	movi.n	a14, 6
	moveqz	a14, a0, a15
	addx4	a12, a12, a10
	s32i	a13, a11, 124
	sext	a7, a13, 15
	s32i.n	a14, a11, 24
	addi	a2, a2, 34
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
x2Cm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x2Cm0_p
	bltz	a14, x2Cm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 15, 1
	addx2	a2, a9, a2
	slli	a0, a0, 31
	slli	a15, a15, 17
	add.n	a2, a9, a2
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x2Cm0_p:
	j	plain
x2Cm0_i:
	movi.n	a14, 3
	call0	io_r16
	and	a13, a15, a4
	extui	a0, a15, 15, 1
	slli	a0, a0, 31
	slli	a15, a15, 17
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	j	io_fin
	.align	4
x2Cm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x2Cm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 7, 1
	addx2	a2, a9, a2
	slli	a0, a0, 31
	slli	a15, a15, 25
	add.n	a2, a9, a2
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_1
	jx	a12
x2Cm1_i:
	movi.n	a14, 3
	call0	io_r8
	and	a13, a15, a4
	extui	a0, a15, 7, 1
	slli	a0, a0, 31
	slli	a15, a15, 25
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	j	io_fin
	.align	4
x2Dm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x2Dm0_p
	bltz	a14, x2Dm0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
x2Dm0_p:
	j	plain
x2Dm0_i:
	movi.n	a14, 3
	call0	io_r16
	and	a4, a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
x2Dm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x2Dm1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_1
	jx	a12
x2Dm1_i:
	movi.n	a14, 3
	call0	io_r8
	and	a4, a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
x30:
	l8ui	a12, a3, 1
	bgez	a7, x30_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, x30_wchk
	bltui	a15, 12, x30_back
	bgez	a2, .Li_leave_0_1
	jx	a13
x30_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_1
	jx	a12
x30_wchk:
	j	wchk
x30_back:
	j	back
	.align	4
x38:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	movi.n	a8, 1
	addx4	a12, a12, a10
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
x3Am0:
	l8ui	a12, a3, 0
	addi.n	a4, a4, -1
	extui	a4, a4, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_1
	jx	a12
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_2:
	j	leave
	.align	4
#endif
x3Am1:
	l8ui	a12, a3, 0
	addi.n	a4, a4, -1
	extui	a4, a4, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_2
#else
	bgez	a2, .Li_leave_0_1
#endif
	jx	a12
	.align	4
x3Bm0:
	l32i.n	a15, a11, 28
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	sub	a13, a15, a14
	addx4	a12, a12, a10
	mov.n	a4, a13
	sext	a7, a13, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_2
#else
	bgez	a2, .Li_leave_0_1
#endif
	jx	a12
	.align	4
x3Bm1:
	l32i.n	a15, a11, 28
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	sub	a13, a15, a14
	extui	a14, a13, 8, 8
	addx4	a12, a12, a10
	s32i.n	a14, a11, 40
	extui	a4, a13, 0, 8
	sext	a7, a13, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_2
#else
	bgez	a2, .Li_leave_0_1
#endif
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_2:
	j	leave
	.align	4
#endif
x3Cm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	bbsi	a13, 24, x3Cm1x1_p
	extui	a0, a0, 8, 1
	bltz	a14, x3Cm1x1_p
	addx8	a13, a14, a13
	addx2	a0, a0, a0
	l8ui	a15, a13, 0
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 7, 1
	addx2	a2, a9, a2
	slli	a0, a0, 31
	slli	a15, a15, 25
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x3Cm1x1_p:
	j	plain
	.align	4
x3Dm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Dm0x0_p
	ball	a13, a15, x3Dm0x0_p
	bltz	a14, x3Dm0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x3Dm0x0_p:
	j	plain
	.align	4
x3Dm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	bbsi	a13, 24, x3Dm0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x3Dm0x1_p
	addx2	a0, a0, a0
	bltz	a14, x3Dm0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x3Dm0x1_p:
	j	plain
	.align	4
x3Dm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Dm1x0_p
	addx4	a12, a12, a10
	bltz	a14, x3Dm1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x3Dm1x0_p:
	j	plain
	.align	4
x3Dm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x3Dm1x1_p
	addx2	a0, a0, a0
	bltz	a14, x3Dm1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x3Dm1x1_p:
	j	plain
	.align	4
x40m0x0:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	bbsi	a13, 3, x40m0x0_p
	bnez	a15, x40m0x0_p
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbci	a13, 4, x40m0x0_1
	extui	a5, a5, 0, 8
	extui	a6, a6, 0, 8
x40m0x0_1:
	bbci	a13, 5, x40m0x0_2
	extui	a14, a4, 8, 8
	s32i.n	a14, a11, 40
	extui	a4, a4, 0, 8
x40m0x0_2:
	l32i.n	a14, a11, 28
	add.n	a2, a2, a9
	addi	a2, a2, 50
	l8ui	a15, a14, 4
	l16ui	a13, a14, 2
	addi.n	a14, a14, 4
	slli	a15, a15, 16
	s32i.n	a14, a11, 28
	s32i.n	a15, a11, 36
	add.n	a13, a13, a15
	j	go16
x40m0x0_p:
	j	plain
	.align	4
x40m0x1:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	bbsi	a13, 3, x40m0x1_p
	bnez	a15, x40m0x1_p
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbci	a13, 5, x40m0x1_1
	extui	a14, a4, 8, 8
	s32i.n	a14, a11, 40
	extui	a4, a4, 0, 8
x40m0x1_1:
	l32i.n	a14, a11, 28
	add.n	a2, a2, a9
	addi	a2, a2, 50
	l8ui	a15, a14, 4
	l16ui	a13, a14, 2
	addi.n	a14, a14, 4
	slli	a15, a15, 16
	s32i.n	a14, a11, 28
	s32i.n	a15, a11, 36
	add.n	a13, a13, a15
	j	go16
x40m0x1_p:
	j	plain
	.align	4
x40m1x0:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	bbsi	a13, 3, x40m1x0_p
	bnez	a15, x40m1x0_p
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbci	a13, 4, x40m1x0_1
	extui	a5, a5, 0, 8
	extui	a6, a6, 0, 8
x40m1x0_1:
	bbsi	a13, 5, x40m1x0_2
	l32i.n	a14, a11, 40
	slli	a14, a14, 8
	or	a4, a4, a14
x40m1x0_2:
	l32i.n	a14, a11, 28
	add.n	a2, a2, a9
	addi	a2, a2, 50
	l8ui	a15, a14, 4
	l16ui	a13, a14, 2
	addi.n	a14, a14, 4
	slli	a15, a15, 16
	s32i.n	a14, a11, 28
	s32i.n	a15, a11, 36
	add.n	a13, a13, a15
	j	go16
x40m1x0_p:
	j	plain
	.align	4
x40m1x1:
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 56
	l8ui	a13, a14, 1
	bbsi	a13, 3, x40m1x1_p
	bnez	a15, x40m1x1_p
	extui	a15, a13, 1, 1
	extui	a14, a13, 7, 1
	addi.n	a15, a15, -1
	slli	a14, a14, 31
	extui	a15, a15, 1, 16
	or	a7, a14, a15
	slli	a14, a13, 25
	s32i.n	a14, a11, 44
	l32r	a10, .Lc_sn_cpux_tab
	movi.n	a15, 4
	extui	a14, a13, 4, 2
	and	a15, a15, a13
	slli	a14, a14, 10
	extui	a8, a13, 0, 1
	s32i.n	a15, a11, 48
	add.n	a10, a10, a14
	bbsi	a13, 5, x40m1x1_1
	l32i.n	a14, a11, 40
	slli	a14, a14, 8
	or	a4, a4, a14
x40m1x1_1:
	l32i.n	a14, a11, 28
	add.n	a2, a2, a9
	addi	a2, a2, 50
	l8ui	a15, a14, 4
	l16ui	a13, a14, 2
	addi.n	a14, a14, 4
	slli	a15, a15, 16
	s32i.n	a14, a11, 28
	s32i.n	a15, a11, 36
	add.n	a13, a13, a15
	j	go16
x40m1x1_p:
	j	plain
	.align	4
x44:
	l8ui	a13, a3, 0
	l8ui	a14, a3, 1
	slli	a13, a13, 16
	slli	a14, a14, 16
	or	a0, a13, a6
	or	a15, a14, a5
	extui	a12, a0, 13, 11
	addx4	a12, a12, a11
	extui	a14, a15, 13, 11
	l32i	a12, a12, 160
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a12, 30, x44_p
	addx8	a0, a12, a0
	bltz	a14, x44_p
	addx8	a15, a14, a15
	extui	a12, a12, 29, 1
	extui	a14, a14, 29, 1
	add.n	a12, a12, a14
	slli	a12, a12, 1
	addi	a12, a12, 42
	addx2	a12, a9, a12
	s32i.n	a13, a11, 16
	add.n	a12, a12, a9
x44_1:
	l8ui	a13, a15, 0
	addi.n	a5, a5, -1
	addi.n	a6, a6, -1
	s8i	a13, a0, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	add.n	a2, a2, a12
	extui	a5, a5, 0, 16
	extui	a6, a6, 0, 16
	addi.n	a15, a15, -1
	addi.n	a0, a0, -1
	addi.n	a4, a4, -1
	bltz	a4, x44_2
	bgez	a2, .Li_leave_0_2
	addi.n	a13, a5, 1
	addi.n	a14, a6, 1
	extui	a13, a13, 0, 13
	extui	a14, a14, 0, 13
	beqz	a13, x44_3
	bnez	a14, x44_1
	j	x44_3
x44_2:
	extui	a4, a4, 0, 16
	addi.n	a3, a3, 3
x44_3:
	addi.n	a13, a3, -1
	l8ui	a12, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x44_p:
	j	plain
	.align	4
x45m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x45m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x45m0_p:
	j	plain
	.align	4
x45m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x45m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x45m1_p:
	j	plain
	.align	4
x46m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x46m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi	a2, a2, 50
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x46m0_p:
	j	plain
	.align	4
x46m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x46m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi	a2, a2, 34
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x46m1_p:
	j	plain
	.align	4
x48m0:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 28
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a4, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 0
#ifdef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#else
	addi	a14, a14, -2
	s32i.n	a14, a11, 28
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x48m1:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 20
	s8i	a4, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x49m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x49m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	xor	a4, a4, a15
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x4Am0:
	l8ui	a12, a3, 0
	extui	a8, a4, 0, 1
	extui	a4, a4, 1, 15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x4Am1:
	l8ui	a12, a3, 0
	extui	a8, a4, 0, 1
	extui	a4, a4, 1, 15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x4B:
	l32i.n	a13, a11, 36
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	extui	a13, a13, 16, 8
	s8i	a13, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
#else
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 20
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
	.align	4
x4C:
	l16ui	a13, a3, 0
	l32i.n	a14, a11, 36
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	add.n	a13, a13, a14
	addi	a2, a2, 18
	j	go16
	.align	4
x4Dm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x4Dm0_p
	bltz	a14, x4Dm0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_2
	jx	a12
x4Dm0_p:
	j	plain
	.align	4
x4Dm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x4Dm1_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_2
	jx	a12
x4Dm1_p:
	j	plain
	.align	4
x50:
	l32i.n	a13, a11, 44
	l8ui	a12, a3, 1
	bltz	a13, x50_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, x50_wchk
	bltui	a15, 12, x50_back
	bgez	a2, .Li_leave_0_2
	jx	a13
x50_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_2
	jx	a12
x50_wchk:
	j	wchk
x50_back:
	j	back
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_3:
	j	leave
	.align	4
#endif
x54:
	l8ui	a13, a3, 0
	l8ui	a14, a3, 1
	slli	a13, a13, 16
	slli	a14, a14, 16
	or	a0, a13, a6
	or	a15, a14, a5
	extui	a12, a0, 13, 11
	addx4	a12, a12, a11
	extui	a14, a15, 13, 11
	l32i	a12, a12, 160
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a12, 30, x54_p
	addx8	a0, a12, a0
	bltz	a14, x54_p
	addx8	a15, a14, a15
	extui	a12, a12, 29, 1
	extui	a14, a14, 29, 1
	add.n	a12, a12, a14
	slli	a12, a12, 1
	addi	a12, a12, 42
	addx2	a12, a9, a12
	s32i.n	a13, a11, 16
	add.n	a12, a12, a9
x54_1:
	l8ui	a13, a15, 0
	addi.n	a5, a5, 1
	addi.n	a6, a6, 1
	s8i	a13, a0, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	add.n	a2, a2, a12
	extui	a5, a5, 0, 16
	extui	a6, a6, 0, 16
	addi.n	a15, a15, 1
	addi.n	a0, a0, 1
	addi.n	a4, a4, -1
	bltz	a4, x54_2
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_3
#else
	bgez	a2, .Li_leave_0_2
#endif
	extui	a13, a5, 0, 13
	extui	a14, a6, 0, 13
	beqz	a13, x54_3
	bnez	a14, x54_1
	j	x54_3
x54_2:
	extui	a4, a4, 0, 16
	addi.n	a3, a3, 3
x54_3:
	addi.n	a13, a3, -1
	l8ui	a12, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_3
#else
	bgez	a2, .Li_leave_0_2
#endif
	jx	a12
x54_p:
	j	plain
	.align	4
x58:
	l32i.n	a13, a11, 56
	l8ui	a12, a3, 0
	bnez	a13, x58_p
	movi.n	a13, 0
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a13, a11, 48
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_3
#else
	bgez	a2, .Li_leave_0_2
#endif
	jx	a12
x58_p:
	j	plain
	.align	4
x5Ax0:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 28
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a6, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 0
#ifdef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#else
	addi	a14, a14, -2
	s32i.n	a14, a11, 28
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_3
#else
	bgez	a2, .Li_leave_0_2
#endif
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_3:
	j	leave
	.align	4
#endif
x5Ax1:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 20
	s8i	a6, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x5Bm0:
	l32i.n	a14, a11, 60
	l32r	a15, .Lc_0x1F01
	mov.n	a13, a4
	add.n	a14, a14, a13
	sub	a15, a13, a15
	movi.n	a0, 0
	movgez	a14, a0, a15
	l8ui	a12, a3, 0
	s32i.n	a14, a11, 20
	extui	a15, a13, 0, 8
	movi.n	a14, 6
	moveqz	a14, a0, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i	a13, a11, 124
	sext	a7, a13, 15
	s32i.n	a14, a11, 24
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x5Bm1:
	l32i.n	a15, a11, 40
	l32i.n	a14, a11, 60
	movi.n	a0, 0
	slli	a15, a15, 8
	or	a13, a15, a4
	l32r	a15, .Lc_0x1F01
	add.n	a14, a14, a13
	l8ui	a12, a3, 0
	sub	a15, a13, a15
	movgez	a14, a0, a15
	s32i.n	a14, a11, 20
	extui	a15, a13, 0, 8
	movi.n	a14, 6
	moveqz	a14, a0, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i	a13, a11, 124
	sext	a7, a13, 15
	s32i.n	a14, a11, 24
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x5C:
	l8ui	a14, a3, 2
	l16ui	a13, a3, 0
	addx4	a2, a9, a2
	slli	a14, a14, 16
	s32i.n	a14, a11, 36
	add.n	a13, a13, a14
	addi	a2, a2, 24
	j	go16
	.align	4
x60:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 40
	addi.n	a15, a14, 1
	l16ui	a13, a15, 0
	addi.n	a14, a14, 2
	s32i.n	a14, a11, 28
	l32i.n	a14, a11, 36
	addi.n	a13, a13, 1
	extui	a13, a13, 0, 16
	add.n	a13, a13, a14
	j	go16
	.align	4
x64m0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	movi.n	a15, 0
	beqz	a14, x64m0_i
	add.n	a13, a13, a14
	l32i.n	a0, a11, 24
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x64m0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	movi.n	a15, 0
	j	io_w16
	.align	4
x64m1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	movi.n	a15, 0
	beqz	a14, x64m1_i
	add.n	a13, a13, a14
	l32i.n	a0, a11, 24
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x64m1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	movi.n	a15, 0
	j	io_w8
	.align	4
x65m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x65m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x65m0_p:
	j	plain
	.align	4
x65m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x65m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x65m1_p:
	j	plain
	.align	4
x66m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x66m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	slli	a0, a8, 15
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	sext	a7, a15, 15
	addx4	a12, a12, a10
	addi	a2, a2, 50
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x66m0_p:
	j	plain
	.align	4
x66m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x66m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	slli	a0, a8, 7
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	sext	a7, a15, 7
	addx4	a12, a12, a10
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x66m1_p:
	j	plain
	.align	4
x68m0:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi.n	a15, a14, 1
	l16ui	a4, a15, 0
	addi.n	a14, a14, 2
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	sext	a7, a4, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x68m1:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	l8ui	a4, a14, 1
	addi.n	a14, a14, 1
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	sext	a7, a4, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x69m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x69m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x6Am0:
	slli	a0, a8, 15
	l8ui	a12, a3, 0
	extui	a8, a4, 0, 1
	extui	a4, a4, 1, 15
	add.n	a4, a4, a0
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x6Am1:
	slli	a0, a8, 7
	l8ui	a12, a3, 0
	extui	a8, a4, 0, 1
	extui	a4, a4, 1, 15
	add.n	a4, a4, a0
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x6B:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 42
	addi.n	a15, a14, 1
	l16ui	a13, a15, 0
	l8ui	a15, a14, 3
	addi.n	a14, a14, 3
	addi.n	a13, a13, 1
	extui	a13, a13, 0, 16
	slli	a15, a15, 16
	s32i.n	a14, a11, 28
	s32i.n	a15, a11, 36
	add.n	a13, a13, a15
	j	go16
	.align	4
x6C:
	l16ui	a13, a3, 0
	l32r	a15, .Lc_0x1FFF
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x6C_p
	bltz	a14, x6C_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a13, a13, 0
	l32i.n	a14, a11, 36
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	add.n	a13, a13, a14
	addi	a2, a2, 30
	j	go16
x6C_p:
	j	plain
	.align	4
x6Dm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x6Dm0_p
	bltz	a14, x6Dm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x6Dm0_p:
	j	plain
	.align	4
x6Dm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x6Dm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_3
	jx	a12
x6Dm1_p:
	j	plain
	.align	4
x70:
	l32i.n	a13, a11, 44
	l8ui	a12, a3, 1
	bgez	a13, x70_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, x70_wchk
	bltui	a15, 12, x70_back
	bgez	a2, .Li_leave_0_3
	jx	a13
x70_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_3
	jx	a12
x70_wchk:
	j	wchk
x70_back:
	j	back
	.align	4
x74m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lc_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x74m0_p
#ifdef BOARD_HAS_PSRAM
	movi.n	a15, 0
#else
	l32i.n	a0, a11, 24
#endif
	bbsi	a14, 30, x74m0_p
	addx8	a13, a14, a13
#ifdef BOARD_HAS_PSRAM
	l32i.n	a0, a11, 24
#else
	movi.n	a15, 0
#endif
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x74m0_p:
	j	plain
	.align	4
x74m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
#ifdef BOARD_HAS_PSRAM
	movi.n	a15, 0
#else
	l32i.n	a0, a11, 24
#endif
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
#ifdef BOARD_HAS_PSRAM
	l32i.n	a0, a11, 24
#else
	movi.n	a15, 0
#endif
	bbsi	a14, 30, x74m1_p
	addx8	a13, a14, a13
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x74m1_p:
	j	plain
	.align	4
x78:
	l8ui	a12, a3, 0
	movi.n	a13, 4
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a13, a11, 48
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
	.align	4
x79m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x79m0x0_p
	ball	a13, a15, x79m0x0_p
	bltz	a14, x79m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x79m0x0_p:
	j	plain
	.align	4
x79m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x79m0x1_p
	ball	a13, a15, x79m0x1_p
	bltz	a14, x79m0x1_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	add.n	a13, a4, a15
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a13, a8
	addx4	a2, a14, a2
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_3
	jx	a12
x79m0x1_p:
	j	plain
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_4:
	j	leave
	.align	4
#endif
x79m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x79m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x79m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_4
#else
	bgez	a2, .Li_leave_0_3
#endif
	jx	a12
x79m1x0_p:
	j	plain
	.align	4
x79m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x79m1x1_p
	add.n	a0, a0, a6
	bltz	a14, x79m1x1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	add.n	a13, a4, a15
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a13, a8
	addx2	a2, a14, a2
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_4
#else
	bgez	a2, .Li_leave_0_3
#endif
	jx	a12
x79m1x1_p:
	j	plain
	.align	4
x7Ax0:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi.n	a15, a14, 1
	l16ui	a6, a15, 0
	addi.n	a14, a14, 2
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	sext	a7, a6, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_4
#else
	bgez	a2, .Li_leave_0_3
#endif
	jx	a12
	.align	4
x7Ax1:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	l8ui	a6, a14, 1
	addi.n	a14, a14, 1
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	sext	a7, a6, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_4
#else
	bgez	a2, .Li_leave_0_3
#endif
	jx	a12
	.align	4
x7Bm0:
	l8ui	a12, a3, 0
	l32i	a13, a11, 124
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	mov.n	a4, a13
	sext	a7, a13, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_4
#else
	bgez	a2, .Li_leave_0_3
#endif
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_4:
	j	leave
	.align	4
#endif
x7Bm1:
	l32i	a13, a11, 124
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	extui	a14, a13, 8, 8
	addx4	a12, a12, a10
	s32i.n	a14, a11, 40
	extui	a4, a13, 0, 8
	sext	a7, a13, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x7C:
	l16ui	a13, a3, 0
	l32i.n	a14, a11, 36
	l32r	a15, .Lc_0x1FFF
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	add.n	a13, a13, a14
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x7C_p
	bltz	a14, x7C_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a13, a13, 0
	l32i.n	a14, a11, 36
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	add.n	a13, a13, a14
	addi	a2, a2, 36
	j	go16
x7C_p:
	j	plain
	.align	4
x7Dm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Dm0x0_p
	ball	a13, a15, x7Dm0x0_p
	bltz	a14, x7Dm0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x7Dm0x0_p:
	j	plain
	.align	4
x7Dm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Dm0x1_p
	ball	a13, a15, x7Dm0x1_p
	bltz	a14, x7Dm0x1_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	add.n	a13, a4, a15
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a13, a8
	addx4	a2, a14, a2
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x7Dm0x1_p:
	j	plain
	.align	4
x7Dm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Dm1x0_p
	addx4	a12, a12, a10
	bltz	a14, x7Dm1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x7Dm1x0_p:
	j	plain
	.align	4
x7Dm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Dm1x1_p
	add.n	a0, a0, a5
	bltz	a14, x7Dm1x1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	add.n	a13, a4, a15
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a13, a8
	addx2	a2, a14, a2
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x7Dm1x1_p:
	j	plain
	.align	4
x80:
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, x80_wchk
	bltui	a15, 12, x80_back
	bgez	a2, .Li_leave_0_4
	jx	a13
x80_wchk:
	j	wchk
x80_back:
	j	back
	.align	4
x82:
	l32i.n	a14, a11, 32
	l16ui	a13, a3, 0
	addx2	a2, a9, a2
	sub	a14, a3, a14
	addi.n	a14, a14, 3
	add.n	a13, a13, a14
	l32i.n	a14, a11, 36
	extui	a13, a13, 0, 16
	add.n	a2, a9, a2
	add.n	a13, a13, a14
	addi	a2, a2, 24
	j	go16
	.align	4
x84x0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x84x0_i
	add.n	a13, a13, a14
	s16i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x84x0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	mov.n	a15, a6
	j	io_w16
	.align	4
x84x1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x84x1_i
	add.n	a13, a13, a14
	s8i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x84x1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	mov.n	a15, a6
	j	io_w8
	.align	4
x85m0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x85m0_i
	add.n	a13, a13, a14
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x85m0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	mov.n	a15, a4
	j	io_w16
	.align	4
x85m1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x85m1_i
	add.n	a13, a13, a14
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x85m1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	mov.n	a15, a4
	j	io_w8
	.align	4
x86x0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x86x0_i
	add.n	a13, a13, a14
	s16i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x86x0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	mov.n	a15, a5
	j	io_w16
	.align	4
x86x1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, x86x1_i
	add.n	a13, a13, a14
	s8i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x86x1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	add.n	a2, a2, a15
	extui	a13, a13, 0, 16
	movi.n	a14, 2
	mov.n	a15, a5
	j	io_w8
	.align	4
x87m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x87m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x87m0_p
	bbsi	a14, 30, x87m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x87m0_p:
	j	plain
	.align	4
x87m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x87m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x87m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x87m1_p:
	j	plain
	.align	4
x88x0:
	l8ui	a12, a3, 0
	addi.n	a6, a6, -1
	extui	a6, a6, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x88x1:
	l8ui	a12, a3, 0
	addi.n	a6, a6, -1
	extui	a6, a6, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x89m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	extui	a0, a7, 31, 1
	addx2	a2, a9, a2
	and	a13, a15, a4
	slli	a0, a0, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x89m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	extui	a0, a7, 31, 1
	and	a13, a15, a4
	slli	a0, a0, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x8Am0:
	l8ui	a12, a3, 0
	mov.n	a4, a5
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x8Am1:
	l8ui	a12, a3, 0
	extui	a4, a5, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x8B:
	l32i.n	a13, a11, 16
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	extui	a13, a13, 16, 8
	s8i	a13, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
#else
	addx4	a12, a12, a10
#endif
	addi	a2, a2, 20
	addi.n	a3, a3, 1
#ifdef BOARD_HAS_PSRAM
	addx4	a12, a12, a10
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
	.align	4
x8Cx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x8Cx0_p
	bbsi	a14, 30, x8Cx0_i
	addx8	a13, a14, a13
	s16i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x8Cx0_p:
	j	plain
x8Cx0_i:
	movi.n	a14, 3
	mov.n	a15, a6
	j	io_w16
	.align	4
x8Cx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x8Cx1_i
	addx8	a13, a14, a13
	s8i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_4
	jx	a12
x8Cx1_i:
	movi.n	a14, 3
	mov.n	a15, a6
	j	io_w8
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_5:
	j	leave
	.align	4
#endif
x8Dm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x8Dm0_p
	bbsi	a14, 30, x8Dm0_i
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
x8Dm0_p:
	j	plain
x8Dm0_i:
	movi.n	a14, 3
	mov.n	a15, a4
	j	io_w16
	.align	4
x8Dm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x8Dm1_i
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
x8Dm1_i:
	movi.n	a14, 3
	mov.n	a15, a4
	j	io_w8
	.align	4
x8Ex0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x8Ex0_p
	bbsi	a14, 30, x8Ex0_i
	addx8	a13, a14, a13
	s16i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
x8Ex0_p:
	j	plain
x8Ex0_i:
	movi.n	a14, 3
	mov.n	a15, a5
	j	io_w16
	.align	4
x8Ex1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x8Ex1_i
	addx8	a13, a14, a13
	s8i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
x8Ex1_i:
	movi.n	a14, 3
	mov.n	a15, a5
	j	io_w8
	.align	4
x8Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x8Fm0_p
	bbsi	a14, 30, x8Fm0_i
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 3
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_5
#else
	bgez	a2, .Li_leave_0_4
#endif
	jx	a12
x8Fm0_p:
	j	plain
x8Fm0_i:
	movi.n	a14, 4
	mov.n	a15, a4
	j	io_w16
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_5:
	j	leave
	.align	4
#endif
x8Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x8Fm1_i
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 3
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x8Fm1_i:
	movi.n	a14, 4
	mov.n	a15, a4
	j	io_w8
	.align	4
x90:
	l8ui	a12, a3, 1
	bnez	a8, x90_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, x90_wchk
	bltui	a15, 12, x90_back
	bgez	a2, .Li_leave_0_5
	jx	a13
x90_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_5
	jx	a12
x90_wchk:
	j	wchk
x90_back:
	j	back
	.align	4
x91m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x91m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x91m0_p
	ball	a13, a15, x91m0_p
	bbsi	a14, 30, x91m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x91m0_p:
	j	plain
	.align	4
x91m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x91m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x91m1_p
	bbsi	a14, 30, x91m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x91m1_p:
	j	plain
	.align	4
x95m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lc_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x95m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x95m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x95m0_p:
	j	plain
	.align	4
x95m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x95m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x95m1_p:
	j	plain
	.align	4
x97m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x97m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x97m0_p
	ball	a13, a15, x97m0_p
	bbsi	a14, 30, x97m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x97m0_p:
	j	plain
	.align	4
x97m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, x97m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x97m1_p
	bbsi	a14, 30, x97m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x97m1_p:
	j	plain
	.align	4
x98m0:
	l8ui	a12, a3, 0
	mov.n	a4, a6
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
x98m1:
	l8ui	a12, a3, 0
	extui	a4, a6, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
x99m0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x99m0_p
	ball	a13, a15, x99m0_p
	bbsi	a14, 30, x99m0_i
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x99m0_p:
	j	plain
x99m0_i:
	addi.n	a2, a2, 6
	movi.n	a14, 3
	mov.n	a15, a4
	j	io_w16
	.align	4
x99m1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x99m1_p
	bbsi	a14, 30, x99m1_i
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x99m1_p:
	j	plain
x99m1_i:
	addi.n	a2, a2, 6
	movi.n	a14, 3
	mov.n	a15, a4
	j	io_w8
	.align	4
x9A:
	extui	a15, a5, 8, 8
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	beqz	a15, x9A_p
	bgeui	a15, 32, x9A_p
	add.n	a14, a14, a5
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9A_p:
	j	plain
	.align	4
x9Bx0:
	l8ui	a12, a3, 0
	mov.n	a6, a5
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
x9Bx1:
	l8ui	a12, a3, 0
	mov.n	a6, a5
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
	.align	4
x9Cm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x9Cm0_p
	bbsi	a14, 30, x9Cm0_i
	addx8	a13, a14, a13
	movi.n	a15, 0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Cm0_p:
	j	plain
x9Cm0_i:
	movi.n	a14, 3
	movi.n	a15, 0
	j	io_w16
	.align	4
x9Cm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	movi.n	a15, 0
	bbsi	a14, 30, x9Cm1_i
	addx8	a13, a14, a13
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Cm1_i:
	movi.n	a14, 3
	movi.n	a15, 0
	j	io_w8
	.align	4
x9Dm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x9Dm0_p
	ball	a13, a15, x9Dm0_p
	bbsi	a14, 30, x9Dm0_i
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Dm0_p:
	j	plain
x9Dm0_i:
	addi.n	a2, a2, 6
	movi.n	a14, 3
	mov.n	a15, a4
	j	io_w16
	.align	4
x9Dm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x9Dm1_p
	bbsi	a14, 30, x9Dm1_i
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Dm1_p:
	j	plain
x9Dm1_i:
	addi.n	a2, a2, 6
	movi.n	a14, 3
	mov.n	a15, a4
	j	io_w8
	.align	4
x9Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x9Em0_p
	ball	a13, a15, x9Em0_p
	bbsi	a14, 30, x9Em0_i
	addx8	a13, a14, a13
	movi.n	a15, 0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Em0_p:
	j	plain
x9Em0_i:
	addi.n	a2, a2, 6
	movi.n	a14, 3
	movi.n	a15, 0
	j	io_w16
	.align	4
x9Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x9Em1_p
	movi.n	a15, 0
	bbsi	a14, 30, x9Em1_i
	addx8	a13, a14, a13
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	extui	a14, a14, 29, 1
	l8ui	a12, a3, 2
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Em1_p:
	j	plain
x9Em1_i:
	addi.n	a2, a2, 6
	movi.n	a14, 3
	movi.n	a15, 0
	j	io_w8
	.align	4
x9Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x9Fm0_p
	ball	a13, a15, x9Fm0_p
	bbsi	a14, 30, x9Fm0_i
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 3
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_5
	jx	a12
x9Fm0_p:
	j	plain
x9Fm0_i:
	movi.n	a14, 4
	mov.n	a15, a4
	j	io_w16
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_6:
	j	leave
	.align	4
#endif
x9Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x9Fm1_p
	bbsi	a14, 30, x9Fm1_i
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 3
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
x9Fm1_p:
	j	plain
x9Fm1_i:
	movi.n	a14, 4
	mov.n	a15, a4
	j	io_w8
	.align	4
xA0x0:
	l8ui	a12, a3, 2
	l16ui	a6, a3, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
xA0x1:
	l8ui	a12, a3, 1
	l8ui	a6, a3, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
xA2x0:
	l8ui	a12, a3, 2
	l16ui	a5, a3, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
xA2x1:
	l8ui	a12, a3, 1
	l8ui	a5, a3, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
	.align	4
xA4x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xA4x0_p
	add.n	a13, a13, a14
	l16ui	a6, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
xA4x0_p:
	j	plain
	.align	4
xA4x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xA4x1_p
	add.n	a13, a13, a14
	l8ui	a6, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
xA4x1_p:
	j	plain
	.align	4
xA5m0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, xA5m0_i
	add.n	a13, a13, a14
	l8ui	a12, a3, 1
	l16ui	a4, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_6
#else
	bgez	a2, .Li_leave_0_5
#endif
	jx	a12
xA5m0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r16
	mov.n	a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_6:
	j	leave
	.align	4
#endif
xA5m1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, xA5m1_i
	add.n	a13, a13, a14
	l8ui	a12, a3, 1
	l8ui	a4, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xA5m1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r8
	mov.n	a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
xA6x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xA6x0_p
	add.n	a13, a13, a14
	l16ui	a5, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xA6x0_p:
	j	plain
	.align	4
xA6x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xA6x1_p
	add.n	a13, a13, a14
	l8ui	a5, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xA6x1_p:
	j	plain
	.align	4
xA7m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xA7m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, xA7m0_p
	bltz	a14, xA7m0_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_0_6
	jx	a12
xA7m0_p:
	j	plain
	.align	4
xA7m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xA7m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, xA7m1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_0_6
	jx	a12
xA7m1_p:
	j	plain
	.align	4
xA8m0x0:
	l8ui	a12, a3, 0
	mov.n	a6, a4
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xA8m0x1:
	l8ui	a12, a3, 0
	extui	a6, a4, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xA8m1x0:
	l32i.n	a15, a11, 40
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	slli	a15, a15, 8
	or	a6, a15, a4
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xA8m1x1:
	l8ui	a12, a3, 0
	extui	a6, a4, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xA9m0:
	l8ui	a12, a3, 2
	l16ui	a4, a3, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xA9m1:
	l8ui	a12, a3, 1
	l8ui	a4, a3, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xAAm0x0:
	l8ui	a12, a3, 0
	mov.n	a5, a4
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xAAm0x1:
	l8ui	a12, a3, 0
	extui	a5, a4, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xAAm1x0:
	l32i.n	a15, a11, 40
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	slli	a15, a15, 8
	or	a5, a15, a4
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xAAm1x1:
	l8ui	a12, a3, 0
	extui	a5, a4, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xAB:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	l8ui	a13, a14, 1
	addi.n	a14, a14, 1
	addx4	a12, a12, a10
	sext	a7, a13, 7
	slli	a13, a13, 16
	s32i.n	a14, a11, 28
	s32i.n	a13, a11, 16
	addi	a2, a2, 26
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
	.align	4
xACx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xACx0_p
	bltz	a14, xACx0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a6, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a6, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xACx0_p:
	j	plain
xACx0_i:
	movi.n	a14, 3
	call0	io_r16
	mov.n	a6, a15
	sext	a7, a6, 15
	j	io_fin
	.align	4
xACx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xACx1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a6, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a6, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_6
	jx	a12
xACx1_i:
	movi.n	a14, 3
	call0	io_r8
	mov.n	a6, a15
	sext	a7, a6, 7
	j	io_fin
	.align	4
xADm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xADm0_p
	bltz	a14, xADm0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xADm0_p:
	j	plain
xADm0_i:
	movi.n	a14, 3
	call0	io_r16
	mov.n	a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
xADm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xADm1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_6
	jx	a12
xADm1_i:
	movi.n	a14, 3
	call0	io_r8
	mov.n	a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
xAEx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xAEx0_p
	bltz	a14, xAEx0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a5, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a5, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xAEx0_p:
	j	plain
xAEx0_i:
	movi.n	a14, 3
	call0	io_r16
	mov.n	a5, a15
	sext	a7, a5, 15
	j	io_fin
	.align	4
xAEx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xAEx1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a5, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a5, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_6
	jx	a12
xAEx1_i:
	movi.n	a14, 3
	call0	io_r8
	mov.n	a5, a15
	sext	a7, a5, 7
	j	io_fin
	.align	4
xAFm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xAFm0_p
	bltz	a14, xAFm0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx4	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xAFm0_p:
	j	plain
xAFm0_i:
	movi.n	a14, 4
	call0	io_r16
	mov.n	a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
xAFm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xAFm1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	bgez	a2, .Li_leave_0_6
	jx	a12
xAFm1_i:
	movi.n	a14, 4
	call0	io_r8
	mov.n	a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
xB0:
	l8ui	a12, a3, 1
	beqz	a8, xB0_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, xB0_wchk
	bltui	a15, 12, xB0_back
	bgez	a2, .Li_leave_0_6
	jx	a13
xB0_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_6
	jx	a12
xB0_wchk:
	j	wchk
xB0_back:
	j	back
	.align	4
xB1m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xB1m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xB1m0x0_p
	ball	a13, a15, xB1m0x0_p
	bltz	a14, xB1m0x0_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_6
	jx	a12
xB1m0x0_p:
	j	plain
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_7:
	j	leave
	.align	4
#endif
xB1m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, xB1m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, xB1m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, xB1m0x1_p
	addx2	a0, a0, a0
	bltz	a14, xB1m0x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	add.n	a2, a0, a2
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
xB1m0x1_p:
	j	plain
	.align	4
xB1m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xB1m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xB1m1x0_p
	addx4	a12, a12, a10
	bltz	a14, xB1m1x0_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
xB1m1x0_p:
	j	plain
	.align	4
xB1m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, xB1m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xB1m1x1_p
	addx2	a0, a0, a0
	bltz	a14, xB1m1x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	add.n	a2, a0, a2
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
xB1m1x1_p:
	j	plain
	.align	4
xB5m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lc_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a0, a11, 24
	ball	a13, a15, xB5m0_p
	bltz	a14, xB5m0_p
	addx8	a13, a14, a13
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
xB5m0_p:
	j	plain
	.align	4
xB5m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, xB5m1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_7
#else
	bgez	a2, .Li_leave_0_6
#endif
	jx	a12
xB5m1_p:
	j	plain
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_7:
	j	leave
	.align	4
#endif
xB7m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xB7m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xB7m0_p
	ball	a13, a15, xB7m0_p
	bltz	a14, xB7m0_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xB7m0_p:
	j	plain
	.align	4
xB7m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xB7m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xB7m1_p
	l32i.n	a12, a12, 0
	bltz	a14, xB7m1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_0_7
	jx	a12
xB7m1_p:
	j	plain
	.align	4
xB8:
	l8ui	a12, a3, 0
	movi.n	a13, 0
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a13, a11, 44
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
xB9m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xB9m0x0_p
	ball	a13, a15, xB9m0x0_p
	bltz	a14, xB9m0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xB9m0x0_p:
	j	plain
	.align	4
xB9m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, xB9m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, xB9m0x1_p
	addx2	a0, a0, a0
	bltz	a14, xB9m0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xB9m0x1_p:
	j	plain
	.align	4
xB9m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xB9m1x0_p
	addx4	a12, a12, a10
	bltz	a14, xB9m1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xB9m1x0_p:
	j	plain
	.align	4
xB9m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xB9m1x1_p
	addx2	a0, a0, a0
	bltz	a14, xB9m1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xB9m1x1_p:
	j	plain
	.align	4
xBAx0:
	l32i.n	a15, a11, 28
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	sub	a5, a15, a14
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
xBAx1:
	l32i.n	a15, a11, 28
	l32i.n	a14, a11, 60
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	sub	a5, a15, a14
	extui	a5, a5, 0, 8
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
xBBx0:
	l8ui	a12, a3, 0
	mov.n	a5, a6
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
xBBx1:
	l8ui	a12, a3, 0
	mov.n	a5, a6
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
xBCx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xBCx0_p
	ball	a13, a15, xBCx0_p
	bltz	a14, xBCx0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a6, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBCx0_p:
	j	plain
	.align	4
xBCx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xBCx1_p
	addx2	a0, a0, a0
	bltz	a14, xBCx1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a6, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBCx1_p:
	j	plain
	.align	4
xBDm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xBDm0x0_p
	ball	a13, a15, xBDm0x0_p
	bltz	a14, xBDm0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBDm0x0_p:
	j	plain
	.align	4
xBDm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	bbsi	a13, 24, xBDm0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, xBDm0x1_p
	addx2	a0, a0, a0
	bltz	a14, xBDm0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBDm0x1_p:
	j	plain
	.align	4
xBDm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xBDm1x0_p
	addx4	a12, a12, a10
	bltz	a14, xBDm1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBDm1x0_p:
	j	plain
	.align	4
xBDm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xBDm1x1_p
	addx2	a0, a0, a0
	bltz	a14, xBDm1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a4, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBDm1x1_p:
	j	plain
	.align	4
xBEx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xBEx0_p
	ball	a13, a15, xBEx0_p
	bltz	a14, xBEx0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l16ui	a5, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBEx0_p:
	j	plain
	.align	4
xBEx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xBEx1_p
	addx2	a0, a0, a0
	bltz	a14, xBEx1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	l8ui	a5, a13, 0
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBEx1_p:
	j	plain
	.align	4
xBFm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xBFm0_p
	ball	a13, a15, xBFm0_p
	bltz	a14, xBFm0_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBFm0_p:
	j	plain
xBFm0_i:
	movi.n	a14, 4
	call0	io_r16
	mov.n	a4, a15
	sext	a7, a4, 15
	j	io_fin
	.align	4
xBFm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xBFm1_p
	addx4	a12, a12, a10
	bltz	a14, xBFm1_i
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
xBFm1_p:
	j	plain
xBFm1_i:
	movi.n	a14, 4
	call0	io_r8
	mov.n	a4, a15
	sext	a7, a4, 7
	j	io_fin
	.align	4
xC0x0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	sub	a13, a6, a15
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_7
	jx	a12
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_8:
	j	leave
	.align	4
#endif
xC0x1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	sub	a13, a6, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
	.align	4
xC2m0x0:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	movi	a14, 207
	bany	a13, a14, xC2m0x0_p
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 18
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC2m0x0_p:
	j	plain
	.align	4
xC2m0x1:
	l8ui	a13, a3, 0
	movi	a14, 207
	bany	a13, a14, xC2m0x1_p
	bbci	a13, 4, xC2m0x1_1
	addmi	a10, a10, -1024
xC2m0x1_1:
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 18
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC2m0x1_p:
	j	plain
	.align	4
xC2m1x0:
	l8ui	a13, a3, 0
	movi	a14, 207
	bany	a13, a14, xC2m1x0_p
	bbci	a13, 5, xC2m1x0_1
	l32i.n	a14, a11, 40
	addmi	a10, a10, -2048
	slli	a14, a14, 8
	or	a4, a4, a14
xC2m1x0_1:
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 18
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC2m1x0_p:
	j	plain
	.align	4
xC2m1x1:
	l8ui	a13, a3, 0
	movi	a14, 207
	bany	a13, a14, xC2m1x1_p
	bbci	a13, 4, xC2m1x1_1
	addmi	a10, a10, -1024
xC2m1x1_1:
	bbci	a13, 5, xC2m1x1_2
	l32i.n	a14, a11, 40
	addmi	a10, a10, -2048
	slli	a14, a14, 8
	or	a4, a4, a14
xC2m1x1_2:
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 18
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC2m1x1_p:
	j	plain
	.align	4
xC4x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xC4x0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	sub	a13, a6, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC4x0_p:
	j	plain
	.align	4
xC4x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xC4x1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	sub	a13, a6, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC4x1_p:
	j	plain
	.align	4
xC5m0:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, xC5m0_i
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_8
#else
	bgez	a2, .Li_leave_0_7
#endif
	jx	a12
xC5m0_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r16
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	j	io_fin
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_8:
	j	leave
	.align	4
#endif
xC5m1:
	l32i.n	a14, a11, 20
	l8ui	a13, a3, 0
	l32i.n	a0, a11, 24
	beqz	a14, xC5m1_i
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xC5m1_i:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a15, a11, 24
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	add.n	a2, a2, a15
	movi.n	a14, 2
	call0	io_r8
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	j	io_fin
	.align	4
xC6m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, xC6m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addi.n	a15, a15, -1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi	a2, a2, 50
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xC6m0_p:
	j	plain
	.align	4
xC6m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, xC6m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addi.n	a15, a15, -1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi	a2, a2, 34
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xC6m1_p:
	j	plain
	.align	4
xC8x0:
	l8ui	a12, a3, 0
	addi.n	a6, a6, 1
	extui	a6, a6, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xC8x1:
	l8ui	a12, a3, 0
	addi.n	a6, a6, 1
	extui	a6, a6, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xC9m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xC9m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xCAx0:
	l8ui	a12, a3, 0
	addi.n	a5, a5, -1
	extui	a5, a5, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xCAx1:
	l8ui	a12, a3, 0
	addi.n	a5, a5, -1
	extui	a5, a5, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xCCx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xCCx0_p
	bltz	a14, xCCx0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a6, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xCCx0_p:
	j	plain
xCCx0_i:
	movi.n	a14, 3
	call0	io_r16
	sub	a13, a6, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	j	io_fin
	.align	4
xCCx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xCCx1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a6, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_8
	jx	a12
xCCx1_i:
	movi.n	a14, 3
	call0	io_r8
	sub	a13, a6, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	j	io_fin
	.align	4
xCDm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xCDm0_p
	bltz	a14, xCDm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xCDm0_p:
	j	plain
xCDm0_i:
	movi.n	a14, 3
	call0	io_r16
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	j	io_fin
	.align	4
xCDm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xCDm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_8
	jx	a12
xCDm1_i:
	movi.n	a14, 3
	call0	io_r8
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	j	io_fin
	.align	4
xCEm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, xCEm0_p
	bbsi	a14, 30, xCEm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	addi.n	a15, a15, -1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xCEm0_p:
	j	plain
	.align	4
xCEm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, xCEm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addi.n	a15, a15, -1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xCEm1_p:
	j	plain
	.align	4
xD0:
	slli	a13, a7, 1
	l8ui	a12, a3, 1
	beqz	a13, xD0_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, xD0_wchk
	bltui	a15, 12, xD0_back
	bgez	a2, .Li_leave_0_8
	jx	a13
xD0_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_8
	jx	a12
xD0_wchk:
	j	wchk
xD0_back:
	j	back
	.align	4
xD9m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xD9m0x0_p
	ball	a13, a15, xD9m0x0_p
	bltz	a14, xD9m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xD9m0x0_p:
	j	plain
	.align	4
xD9m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xD9m0x1_p
	add.n	a0, a0, a6
	ball	a13, a15, xD9m0x1_p
	extui	a0, a0, 8, 1
	bltz	a14, xD9m0x1_p
	addx8	a13, a14, a13
	addx2	a0, a0, a0
	l16ui	a15, a13, 0
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xD9m0x1_p:
	j	plain
	.align	4
xD9m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xD9m1x0_p
	addx4	a12, a12, a10
	bltz	a14, xD9m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xD9m1x0_p:
	j	plain
	.align	4
xD9m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, xD9m1x1_p
	extui	a0, a0, 8, 1
	bltz	a14, xD9m1x1_p
	addx8	a13, a14, a13
	addx2	a0, a0, a0
	l8ui	a15, a13, 0
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
xD9m1x1_p:
	j	plain
	.align	4
xDAx0:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 28
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a5, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 0
#ifdef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#else
	addi	a14, a14, -2
	s32i.n	a14, a11, 28
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
xDAx1:
	l32i.n	a14, a11, 28
	add.n	a2, a9, a2
	addi	a2, a2, 20
	s8i	a5, a14, 0
#ifndef BOARD_HAS_PSRAM
	l8ui	a12, a3, 0
#endif
	addi.n	a14, a14, -1
	s32i.n	a14, a11, 28
#ifdef BOARD_HAS_PSRAM
	memw	
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	addi.n	a3, a3, 1
#endif
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_8
	jx	a12
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_9:
	j	leave
	.align	4
#endif
xDDm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xDDm0x0_p
	ball	a13, a15, xDDm0x0_p
	bltz	a14, xDDm0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
xDDm0x0_p:
	j	plain
	.align	4
xDDm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xDDm0x1_p
	add.n	a0, a0, a5
	ball	a13, a15, xDDm0x1_p
	extui	a0, a0, 8, 1
	bltz	a14, xDDm0x1_p
	addx8	a13, a14, a13
	addx2	a0, a0, a0
	l16ui	a15, a13, 0
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
xDDm0x1_p:
	j	plain
	.align	4
xDDm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xDDm1x0_p
	addx4	a12, a12, a10
	bltz	a14, xDDm1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
xDDm1x0_p:
	j	plain
	.align	4
xDDm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	bbsi	a13, 24, xDDm1x1_p
	extui	a0, a0, 8, 1
	bltz	a14, xDDm1x1_p
	addx8	a13, a14, a13
	addx2	a0, a0, a0
	l8ui	a15, a13, 0
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
xDDm1x1_p:
	j	plain
	.align	4
xE0x0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	sub	a13, a5, a15
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
	.align	4
xE0x1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	sub	a13, a5, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
	.align	4
xE2m0x0:
	l8ui	a13, a3, 0
	movi	a14, 207
	bany	a13, a14, xE2m0x0_p
	bbci	a13, 4, xE2m0x0_1
	extui	a5, a5, 0, 8
	extui	a6, a6, 0, 8
	addmi	a10, a10, 1024
xE2m0x0_1:
	bbci	a13, 5, xE2m0x0_2
	extui	a14, a4, 8, 8
	s32i.n	a14, a11, 40
	extui	a4, a4, 0, 8
	addmi	a10, a10, 2048
xE2m0x0_2:
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 18
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_9
#else
	bgez	a2, .Li_leave_0_8
#endif
	jx	a12
xE2m0x0_p:
	j	plain
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_9:
	j	leave
	.align	4
#endif
xE2m0x1:
	l8ui	a13, a3, 0
	movi	a14, 207
	bany	a13, a14, xE2m0x1_p
	bbci	a13, 5, xE2m0x1_1
	extui	a14, a4, 8, 8
	s32i.n	a14, a11, 40
	extui	a4, a4, 0, 8
	addmi	a10, a10, 2048
xE2m0x1_1:
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 18
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE2m0x1_p:
	j	plain
	.align	4
xE2m1x0:
	l8ui	a13, a3, 0
	movi	a14, 207
	bany	a13, a14, xE2m1x0_p
	bbci	a13, 4, xE2m1x0_1
	extui	a5, a5, 0, 8
	extui	a6, a6, 0, 8
	addmi	a10, a10, 1024
xE2m1x0_1:
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 18
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE2m1x0_p:
	j	plain
	.align	4
xE2m1x1:
	l8ui	a13, a3, 0
	l8ui	a12, a3, 1
	movi	a14, 207
	bany	a13, a14, xE2m1x1_p
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 18
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE2m1x1_p:
	j	plain
	.align	4
xE4x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xE4x0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	sub	a13, a5, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE4x0_p:
	j	plain
	.align	4
xE4x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xE4x1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	sub	a13, a5, a15
	srai	a8, a13, 31
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE4x1_p:
	j	plain
	.align	4
xE5m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xE5m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 28
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE5m0_p:
	j	plain
	.align	4
xE5m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xE5m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 20
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE5m1_p:
	j	plain
	.align	4
xE6m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, xE6m0_p
	add.n	a13, a13, a14
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addi.n	a15, a15, 1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 15
	addi	a2, a2, 50
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE6m0_p:
	j	plain
	.align	4
xE6m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, xE6m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	addx2	a2, a9, a2
	addi.n	a15, a15, 1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	sext	a7, a15, 7
	addi	a2, a2, 34
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xE6m1_p:
	j	plain
	.align	4
xE8x0:
	l8ui	a12, a3, 0
	addi.n	a5, a5, 1
	extui	a5, a5, 0, 16
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xE8x1:
	l8ui	a12, a3, 0
	addi.n	a5, a5, 1
	extui	a5, a5, 0, 8
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xE9m0:
	l16ui	a15, a3, 0
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 18
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xE9m1:
	l8ui	a15, a3, 0
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi.n	a2, a2, 12
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xEA:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi.n	a2, a2, 12
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xEBm0:
	l8ui	a12, a3, 0
	extui	a13, a4, 8, 8
	slli	a14, a4, 8
	add.n	a13, a13, a14
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	extui	a4, a13, 0, 16
	sext	a7, a13, 7
	addi	a2, a2, 18
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xEBm1:
	l8ui	a12, a3, 0
	l32i.n	a13, a11, 40
	s32i.n	a4, a11, 40
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	mov.n	a4, a13
	sext	a7, a13, 7
	addi	a2, a2, 18
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
	.align	4
xECx0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xECx0_p
	bltz	a14, xECx0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a5, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xECx0_p:
	j	plain
xECx0_i:
	movi.n	a14, 3
	call0	io_r16
	sub	a13, a5, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	j	io_fin
	.align	4
xECx1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xECx1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a5, a15
	addx2	a2, a9, a2
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_9
	jx	a12
xECx1_i:
	movi.n	a14, 3
	call0	io_r8
	sub	a13, a5, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	j	io_fin
	.align	4
xEDm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xEDm0_p
	bltz	a14, xEDm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	srai	a8, a13, 31
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xEDm0_p:
	j	plain
	.align	4
xEDm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xEDm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	srai	a8, a13, 31
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	bgez	a2, .Li_leave_0_9
	jx	a12
xEDm1_p:
	j	plain
	.align	4
xEEm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, xEEm0_p
	bbsi	a14, 30, xEEm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	addi.n	a15, a15, 1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xEEm0_p:
	j	plain
	.align	4
xEEm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, xEEm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addi.n	a15, a15, 1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_9
	jx	a12
xEEm1_p:
	j	plain
	.align	4
xF0:
	slli	a13, a7, 1
	l8ui	a12, a3, 1
	bnez	a13, xF0_n
	l8ui	a15, a3, 0
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	sext	a15, a15, 7
	add.n	a13, a3, a15
	l8ui	a12, a13, 1
	addi.n	a3, a13, 2
	sub	a14, a3, a14
	extui	a14, a14, 8, 5
	addx4	a13, a12, a10
	addi	a2, a2, 18
	addi.n	a14, a14, 1
	addi.n	a15, a15, 13
	l32i.n	a13, a13, 0
	bbsi	a14, 5, xF0_wchk
	bltui	a15, 12, xF0_back
	bgez	a2, .Li_leave_0_9
	jx	a13
xF0_n:
	addx4	a12, a12, a10
	addx2	a2, a9, a2
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	addi.n	a2, a2, 12
	bgez	a2, .Li_leave_0_9
	jx	a12
xF0_wchk:
	j	wchk
xF0_back:
	j	back
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_0_10:
	j	leave
	.align	4
#endif
xF4:
	l32i.n	a14, a11, 28
	l16ui	a13, a3, 0
	addx2	a2, a9, a2
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a13, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 2
#ifndef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	add.n	a2, a9, a2
#ifdef BOARD_HAS_PSRAM
	addi	a2, a2, 34
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	addi	a2, a2, 34
#endif
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_10
#else
	bgez	a2, .Li_leave_0_9
#endif
	jx	a12
	.align	4
xF9m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xF9m0x0_p
	ball	a13, a15, xF9m0x0_p
	bltz	a14, xF9m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_10
#else
	bgez	a2, .Li_leave_0_9
#endif
	jx	a12
xF9m0x0_p:
	j	plain
	.align	4
xF9m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xF9m0x1_p
	ball	a13, a15, xF9m0x1_p
	bltz	a14, xF9m0x1_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	sub	a13, a4, a15
	addx2	a2, a0, a2
	add.n	a13, a13, a8
	extui	a14, a14, 29, 1
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	addx4	a2, a14, a2
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_10
#else
	bgez	a2, .Li_leave_0_9
#endif
	jx	a12
xF9m0x1_p:
	j	plain
	.align	4
xF9m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xF9m1x0_p
	addx4	a12, a12, a10
	bltz	a14, xF9m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	srai	a8, a13, 31
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_10
#else
	bgez	a2, .Li_leave_0_9
#endif
	jx	a12
xF9m1x0_p:
	j	plain
	.align	4
xF9m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xF9m1x1_p
	add.n	a0, a0, a6
	bltz	a14, xF9m1x1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	sub	a13, a4, a15
	addx2	a2, a0, a2
	add.n	a13, a13, a8
	extui	a14, a14, 29, 1
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	addx2	a2, a14, a2
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_10
#else
	bgez	a2, .Li_leave_0_9
#endif
	jx	a12
xF9m1x1_p:
	j	plain
	.align	4
xFAx0:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi.n	a15, a14, 1
	l16ui	a5, a15, 0
	addi.n	a14, a14, 2
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	sext	a7, a5, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_0_10
#else
	bgez	a2, .Li_leave_0_9
#endif
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_0_10:
	j	leave
	.align	4
#endif
xFAx1:
	l32i.n	a14, a11, 28
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	l8ui	a5, a14, 1
	addi.n	a14, a14, 1
	addx4	a12, a12, a10
	s32i.n	a14, a11, 28
	sext	a7, a5, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_10
	jx	a12
	.align	4
xFC:
	l16ui	a13, a3, 0
	l32i.n	a14, a11, 36
	l32r	a15, .Lc_0x1FFF
	add.n	a13, a13, a5
	extui	a13, a13, 0, 16
	add.n	a13, a13, a14
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, xFC_p
	addi.n	a0, a3, 2
	bltz	a14, xFC_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	l32i.n	a14, a11, 32
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	sub	a0, a0, a14
	l32i.n	a14, a11, 28
	addi	a2, a2, 52
	addi.n	a15, a14, -1
	addi	a14, a14, -2
	s16i	a0, a15, 0
	s32i.n	a14, a11, 28
	l16ui	a13, a13, 0
	l32i.n	a14, a11, 36
	add.n	a13, a13, a14
	j	go16
xFC_p:
	j	plain
	.align	4
xFDm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xFDm0x0_p
	ball	a13, a15, xFDm0x0_p
	bltz	a14, xFDm0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_10
	jx	a12
xFDm0x0_p:
	j	plain
	.align	4
xFDm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lc_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xFDm0x1_p
	ball	a13, a15, xFDm0x1_p
	bltz	a14, xFDm0x1_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	sub	a13, a4, a15
	addx2	a2, a0, a2
	add.n	a13, a13, a8
	extui	a14, a14, 29, 1
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	addx4	a2, a14, a2
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 16
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_10
	jx	a12
xFDm0x1_p:
	j	plain
	.align	4
xFDm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xFDm1x0_p
	addx4	a12, a12, a10
	bltz	a14, xFDm1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	srai	a8, a13, 31
	add.n	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_10
	jx	a12
xFDm1x0_p:
	j	plain
	.align	4
xFDm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xFDm1x1_p
	add.n	a0, a0, a5
	bltz	a14, xFDm1x1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a0, a0, 8, 1
	addx2	a0, a0, a0
	sub	a13, a4, a15
	addx2	a2, a0, a2
	add.n	a13, a13, a8
	extui	a14, a14, 29, 1
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	addx2	a2, a14, a2
	xor	a15, a4, a13
	and	a15, a15, a0
	addx2	a2, a9, a2
	slli	a15, a15, 24
	srai	a8, a13, 31
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_0_10
	jx	a12
xFDm1x1_p:
	j	plain
	.end	no-transform
	.section .text.cpux, "ax"
	.begin	no-transform
	.align	4
.Lf_0x1FFF:	.word	0x1FFF
.Lf_leave:	.word	leave
.Lf_plain:	.word	plain
.Lf_wchk:	.word	wchk
.Lf_back:	.word	back
.Lf_io_r8:	.word	io_r8
.Lf_io_r16:	.word	io_r16
.Lf_io_w8:	.word	io_w8
.Lf_io_w16:	.word	io_w16
.Lf_io_fin:	.word	io_fin
	.align	4
.Li_leave_1_0:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x01m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x01m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x01m0_p
	bltz	a14, x01m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x01m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x01m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x01m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, x01m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x01m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x03m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x03m0_p
	l16ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a4, a4, a15
	sext	a7, a4, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x03m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x03m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x03m1_p
	l8ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a4, a4, a15
	sext	a7, a4, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x03m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x07m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x07m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, x07m0_p
	bltz	a14, x07m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x07m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x07m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x07m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, x07m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x07m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x0Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x0Em0_p
	bbsi	a14, 30, x0Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	slli	a0, a15, 1
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x0Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x0Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x0Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	slli	a0, a15, 1
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x0Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x0Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x0Fm0_p
	bltz	a14, x0Fm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x0Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
x0Fm0_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r16
	callx0	a0
	or	a4, a4, a15
	sext	a7, a4, 15
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x0Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x0Fm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	bgez	a2, .Li_leave_1_0
	jx	a12
x0Fm1_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r8
	callx0	a0
	or	a4, a4, a15
	sext	a7, a4, 7
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x11m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x11m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x11m0x0_p
	ball	a13, a15, x11m0x0_p
	bltz	a14, x11m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x11m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x11m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x11m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x11m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x11m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x11m0x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x11m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x11m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x11m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x11m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x11m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x11m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x11m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x11m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x11m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x11m1x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x11m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x12m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x12m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x12m0_p
	bltz	a14, x12m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x12m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x12m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x12m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x12m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x12m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x13m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x13m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x13m0_p
	ball	a13, a15, x13m0_p
	bltz	a14, x13m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x13m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x13m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x13m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x13m1_p
	bltz	a14, x13m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_0
	jx	a12
x13m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x15m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x15m0_p
	l32i.n	a0, a11, 24
	bltz	a14, x15m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x15m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x15m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, x15m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x15m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x16m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x16m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x16m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	slli	a0, a15, 1
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx8	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_0
	jx	a12
x16m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
.Li_leave_1_1:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x16m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x16m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	slli	a0, a15, 1
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x16m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x17m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x17m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x17m0_p
	ball	a13, a15, x17m0_p
	bltz	a14, x17m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x17m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x17m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x17m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x17m1_p
	l32i.n	a12, a12, 0
	bltz	a14, x17m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_1
	jx	a12
x17m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x19m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x19m0x0_p
	ball	a13, a15, x19m0x0_p
	bltz	a14, x19m0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x19m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x19m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x19m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x19m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x19m0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x19m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x19m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x19m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x19m1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x19m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x19m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x19m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x19m1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	or	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x19m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x1Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x1Em0_p
	ball	a13, a15, x1Em0_p
	bbsi	a14, 30, x1Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	slli	a0, a15, 1
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 54
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x1Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x1Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x1Em1_p
	bbsi	a14, 30, x1Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	slli	a0, a15, 1
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x1Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x1Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x1Fm0_p
	ball	a13, a15, x1Fm0_p
	bltz	a14, x1Fm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	or	a4, a4, a15
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x1Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
x1Fm0_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r16
	callx0	a0
	or	a4, a4, a15
	sext	a7, a4, 15
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x1Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x1Fm1_p
	addx4	a12, a12, a10
	bltz	a14, x1Fm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	or	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x1Fm1_p:
	l32r	a12, .Lf_plain
	jx	a12
x1Fm1_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r8
	callx0	a0
	or	a4, a4, a15
	sext	a7, a4, 7
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x21m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x21m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x21m0_p
	bltz	a14, x21m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_1
	jx	a12
x21m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x21m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x21m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, x21m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_1
	jx	a12
x21m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x23m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x23m0_p
	l16ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	and	a4, a4, a15
	sext	a7, a4, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x23m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x23m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x23m1_p
	l8ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	and	a4, a4, a15
	sext	a7, a4, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x23m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x27m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x27m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, x27m0_p
	bltz	a14, x27m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_1
	jx	a12
x27m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x27m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x27m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, x27m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_1
	jx	a12
x27m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x2Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x2Em0_p
	bbsi	a14, 30, x2Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x2Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x2Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x2Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x2Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x2Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x2Fm0_p
	bltz	a14, x2Fm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_1
	jx	a12
x2Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
x2Fm0_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r16
	callx0	a0
	and	a4, a4, a15
	sext	a7, a4, 15
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x2Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x2Fm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	bgez	a2, .Li_leave_1_1
	jx	a12
x2Fm1_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r8
	callx0	a0
	and	a4, a4, a15
	sext	a7, a4, 7
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
.Li_leave_1_2:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x31m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x31m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x31m0x0_p
	ball	a13, a15, x31m0x0_p
	bltz	a14, x31m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x31m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x31m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x31m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x31m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x31m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x31m0x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_2
	jx	a12
x31m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x31m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x31m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x31m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x31m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x31m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x31m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x31m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x31m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x31m1x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_2
	jx	a12
x31m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x32m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x32m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x32m0_p
	bltz	a14, x32m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x32m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x32m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x32m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x32m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_2
	jx	a12
x32m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x33m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x33m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x33m0_p
	ball	a13, a15, x33m0_p
	bltz	a14, x33m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_2
	jx	a12
x33m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x33m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x33m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x33m1_p
	bltz	a14, x33m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_2
	jx	a12
x33m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x34m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x34m0_p
	l32i.n	a0, a11, 24
	bltz	a14, x34m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 15, 1
	slli	a0, a0, 31
	slli	a15, a15, 17
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x34m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x34m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, x34m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 7, 1
	slli	a0, a0, 31
	slli	a15, a15, 25
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x34m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x35m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x35m0_p
	l32i.n	a0, a11, 24
	bltz	a14, x35m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x35m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x35m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, x35m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x35m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x36m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x36m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x36m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx8	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x36m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x36m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x36m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x36m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x37m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x37m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x37m0_p
	ball	a13, a15, x37m0_p
	bltz	a14, x37m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x37m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x37m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x37m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x37m1_p
	l32i.n	a12, a12, 0
	bltz	a14, x37m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_2
	jx	a12
x37m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x39m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x39m0x0_p
	ball	a13, a15, x39m0x0_p
	bltz	a14, x39m0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x39m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x39m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x39m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x39m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x39m0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x39m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x39m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x39m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x39m1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x39m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x39m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x39m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x39m1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	and	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x39m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x3Cm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Cm0x0_p
	ball	a13, a15, x3Cm0x0_p
	bltz	a14, x3Cm0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 15, 1
	addx2	a2, a9, a2
	slli	a0, a0, 31
	slli	a15, a15, 17
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_2
	jx	a12
x3Cm0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
.Li_leave_1_3:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x3Cm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Cm0x1_p
	add.n	a0, a0, a5
	ball	a13, a15, x3Cm0x1_p
	extui	a0, a0, 8, 1
	bltz	a14, x3Cm0x1_p
	addx8	a13, a14, a13
	addx2	a0, a0, a0
	l16ui	a15, a13, 0
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 15, 1
	addx2	a2, a9, a2
	slli	a0, a0, 31
	slli	a15, a15, 17
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x3Cm0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x3Cm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Cm1x0_p
	addx4	a12, a12, a10
	bltz	a14, x3Cm1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a13, a15, a4
	extui	a0, a15, 7, 1
	addx2	a2, a9, a2
	slli	a0, a0, 31
	slli	a15, a15, 25
	add.n	a2, a9, a2
	or	a7, a13, a0
	s32i.n	a15, a11, 44
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x3Cm1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x3Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Em0_p
	ball	a13, a15, x3Em0_p
	bbsi	a14, 30, x3Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 15, 1
	mov.n	a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 54
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x3Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x3Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Em1_p
	bbsi	a14, 30, x3Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	slli	a0, a15, 1
	add.n	a0, a0, a8
	extui	a8, a15, 7, 1
	mov.n	a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x3Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x3Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Fm0_p
	ball	a13, a15, x3Fm0_p
	bltz	a14, x3Fm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	and	a4, a4, a15
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x3Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
x3Fm0_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r16
	callx0	a0
	and	a4, a4, a15
	sext	a7, a4, 15
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x3Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x3Fm1_p
	addx4	a12, a12, a10
	bltz	a14, x3Fm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	and	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x3Fm1_p:
	l32r	a12, .Lf_plain
	jx	a12
x3Fm1_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r8
	callx0	a0
	and	a4, a4, a15
	sext	a7, a4, 7
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
x41m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x41m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x41m0_p
	bltz	a14, x41m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_3
	jx	a12
x41m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x41m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x41m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, x41m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_3
	jx	a12
x41m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x43m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x43m0_p
	l16ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	xor	a4, a4, a15
	sext	a7, a4, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x43m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x43m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x43m1_p
	l8ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	xor	a4, a4, a15
	sext	a7, a4, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x43m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x47m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x47m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, x47m0_p
	bltz	a14, x47m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_3
	jx	a12
x47m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x47m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x47m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, x47m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_3
	jx	a12
x47m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x4Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x4Em0_p
	bbsi	a14, 30, x4Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x4Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x4Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x4Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x4Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x4Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x4Fm0_p
	bltz	a14, x4Fm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x4Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x4Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x4Fm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	bgez	a2, .Li_leave_1_3
	jx	a12
x4Fm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x51m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x51m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x51m0x0_p
	ball	a13, a15, x51m0x0_p
	bltz	a14, x51m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x51m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x51m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x51m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x51m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x51m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x51m0x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_3
	jx	a12
x51m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x51m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x51m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x51m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x51m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x51m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x51m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x51m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x51m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x51m1x1_p
	addx2	a2, a0, a2
	l32i.n	a0, a11, 24
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_3
	jx	a12
x51m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x52m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x52m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x52m0_p
	bltz	a14, x52m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_3
	jx	a12
x52m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
.Li_leave_1_4:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x52m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x52m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x52m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_4
	jx	a12
x52m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x53m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x53m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x53m0_p
	ball	a13, a15, x53m0_p
	bltz	a14, x53m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_4
	jx	a12
x53m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x53m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x53m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x53m1_p
	bltz	a14, x53m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_4
	jx	a12
x53m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x55m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x55m0_p
	l32i.n	a0, a11, 24
	bltz	a14, x55m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x55m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x55m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, x55m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x55m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x56m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x56m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x56m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx8	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x56m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x56m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x56m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x56m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x57m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x57m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x57m0_p
	ball	a13, a15, x57m0_p
	bltz	a14, x57m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x57m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x57m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x57m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x57m1_p
	l32i.n	a12, a12, 0
	bltz	a14, x57m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_4
	jx	a12
x57m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x59m0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x59m0x0_p
	ball	a13, a15, x59m0x0_p
	bltz	a14, x59m0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x59m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x59m0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x59m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x59m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x59m0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x59m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x59m1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x59m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x59m1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x59m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x59m1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x59m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x59m1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x59m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Dm0x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x5Dm0x0_p
	ball	a13, a15, x5Dm0x0_p
	bltz	a14, x5Dm0x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Dm0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Dm0x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	bbsi	a13, 24, x5Dm0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x5Dm0x1_p
	addx2	a0, a0, a0
	bltz	a14, x5Dm0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a15, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Dm0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Dm1x0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x5Dm1x0_p
	addx4	a12, a12, a10
	bltz	a14, x5Dm1x0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Dm1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Dm1x1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 2
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a5
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x5Dm1x1_p
	addx2	a0, a0, a0
	bltz	a14, x5Dm1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a15, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	xor	a4, a4, a15
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Dm1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x5Em0_p
	ball	a13, a15, x5Em0_p
	bbsi	a14, 30, x5Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 54
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x5Em1_p
	bbsi	a14, 30, x5Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x5Fm0_p
	ball	a13, a15, x5Fm0_p
	bltz	a14, x5Fm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	xor	a4, a4, a15
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x5Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x5Fm1_p
	addx4	a12, a12, a10
	bltz	a14, x5Fm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	xor	a4, a4, a15
	addx4	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_4
	jx	a12
x5Fm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
.Li_leave_1_5:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x61m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x61m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x61m0_p
	bltz	a14, x61m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x61m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x61m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x61m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, x61m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x61m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x62:
	l32i.n	a14, a11, 32
	l16ui	a13, a3, 0
	addx2	a2, a9, a2
	sub	a15, a3, a14
	l32i.n	a14, a11, 28
	addi.n	a15, a15, 3
	add.n	a13, a13, a15
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a13, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 2
#ifndef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	add.n	a2, a9, a2
#ifdef BOARD_HAS_PSRAM
	addi	a2, a2, 40
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	addi	a2, a2, 40
#endif
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
	.align	4
x63m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x63m0_p
	l16ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x63m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x63m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x63m1_p
	l8ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x63m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x67m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x67m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, x67m0_p
	bltz	a14, x67m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x67m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x67m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x67m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, x67m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x67m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x6Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	slli	a0, a8, 15
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x6Em0_p
	bbsi	a14, 30, x6Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x6Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x6Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	slli	a0, a8, 7
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x6Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x6Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x6Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x6Fm0_p
	bltz	a14, x6Fm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	addx4	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x6Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x6Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x6Fm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	addx4	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	bgez	a2, .Li_leave_1_5
	jx	a12
x6Fm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x71m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x71m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x71m0x0_p
	ball	a13, a15, x71m0x0_p
	bltz	a14, x71m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x71m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x71m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x71m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, x71m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, x71m0x1_p
	addx2	a0, a0, a0
	bltz	a14, x71m0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	l16ui	a15, a13, 0
	l32i.n	a0, a11, 24
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a2, a0, a2
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x71m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x71m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x71m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x71m1x0_p
	addx4	a12, a12, a10
	bltz	a14, x71m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x71m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x71m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, x71m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, x71m1x1_p
	addx2	a0, a0, a0
	bltz	a14, x71m1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	l8ui	a15, a13, 0
	l32i.n	a0, a11, 24
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a2, a0, a2
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x71m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x72m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x72m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, x72m0_p
	bltz	a14, x72m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_5
	jx	a12
x72m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x72m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x72m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, x72m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x72m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x73m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x73m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x73m0_p
	ball	a13, a15, x73m0_p
	bltz	a14, x73m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_5
	jx	a12
x73m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
.Li_leave_1_6:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
x73m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x73m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x73m1_p
	bltz	a14, x73m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_6
	jx	a12
x73m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x75m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x75m0_p
	l32i.n	a0, a11, 24
	bltz	a14, x75m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	l8ui	a12, a3, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	extui	a14, a14, 29, 1
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x75m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x75m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, x75m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x75m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x76m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x76m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x76m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	slli	a0, a8, 15
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x76m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x76m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x76m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	slli	a0, a8, 7
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x76m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x77m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x77m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x77m0_p
	ball	a13, a15, x77m0_p
	bltz	a14, x77m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x77m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x77m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, x77m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x77m1_p
	l32i.n	a12, a12, 0
	bltz	a14, x77m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_6
	jx	a12
x77m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x7Em0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	slli	a0, a8, 15
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Em0_p
	ball	a13, a15, x7Em0_p
	bbsi	a14, 30, x7Em0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 54
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x7Em0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x7Em1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	slli	a0, a8, 7
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Em1_p
	bbsi	a14, 30, x7Em1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	extui	a8, a15, 0, 1
	extui	a15, a15, 1, 15
	add.n	a15, a15, a0
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x7Em1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x7Fm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Fm0_p
	ball	a13, a15, x7Fm0_p
	bltz	a14, x7Fm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	extui	a8, a13, 16, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x7Fm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x7Fm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x7Fm1_p
	addx4	a12, a12, a10
	bltz	a14, x7Fm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	add.n	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a13
	xor	a15, a15, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	addx4	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	extui	a8, a13, 8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x7Fm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x81m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x81m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x81m0_p
	bbsi	a14, 30, x81m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x81m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x81m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, x81m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x81m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x81m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x83m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x83m0_p
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 34
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x83m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x83m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x83m1_p
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx2	a2, a9, a2
	addi	a2, a2, 26
	addx4	a12, a12, a10
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x83m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x92m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x92m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, x92m0_p
	bbsi	a14, 30, x92m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x92m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x92m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, x92m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x92m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x92m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x93m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x93m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, x93m0_p
	ball	a13, a15, x93m0_p
	bbsi	a14, 30, x93m0_p
	addx8	a13, a14, a13
	s16i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x93m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x93m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, x93m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, x93m1_p
	bbsi	a14, 30, x93m1_p
	addx8	a13, a14, a13
	s8i	a4, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x93m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x94x0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x94x0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x94x0_p
	addx8	a13, a14, a13
	s16i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_6
	jx	a12
x94x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_1_7:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
#endif
x94x1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x94x1_p
	addx8	a13, a14, a13
	s8i	a6, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_1_7
#else
	bgez	a2, .Li_leave_1_6
#endif
	jx	a12
x94x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_1_7:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
#endif
x96x0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a6
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, x96x0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, x96x0_p
	addx8	a13, a14, a13
	s16i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
x96x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
x96x1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a6
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, x96x1_p
	addx8	a13, a14, a13
	s8i	a5, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
x96x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xA1m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, xA1m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, xA1m0_p
	bltz	a14, xA1m0_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xA1m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xA1m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, xA1m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, xA1m1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xA1m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xA3m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xA3m0_p
	l16ui	a4, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xA3m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xA3m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xA3m1_p
	l8ui	a4, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a4, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xA3m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB2m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xB2m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xB2m0_p
	bltz	a14, xB2m0_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xB2m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB2m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xB2m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xB2m1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xB2m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB3m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xB3m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xB3m0_p
	ball	a13, a15, xB3m0_p
	bltz	a14, xB3m0_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l16ui	a4, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xB3m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB3m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xB3m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xB3m1_p
	bltz	a14, xB3m1_p
	addx8	a13, a14, a13
	extui	a14, a14, 29, 1
	l8ui	a4, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	sext	a7, a4, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xB3m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB4x0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a0, a11, 24
	ball	a13, a15, xB4x0_p
	bltz	a14, xB4x0_p
	addx8	a13, a14, a13
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a6, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xB4x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB4x1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, xB4x1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a6, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a6, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xB4x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB6x0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a6
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a0, a11, 24
	ball	a13, a15, xB6x0_p
	bltz	a14, xB6x0_p
	addx8	a13, a14, a13
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l16ui	a5, a13, 0
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xB6x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xB6x1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a6
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, xB6x1_p
	addx8	a13, a14, a13
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	l8ui	a5, a13, 0
	addx2	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a5, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xB6x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xC1m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, xC1m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, xC1m0_p
	bltz	a14, xC1m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xC1m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xC1m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, xC1m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, xC1m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xC1m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xC3m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xC3m0_p
	l16ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xC3m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xC3m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xC3m1_p
	l8ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xC3m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xC7m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xC7m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, xC7m0_p
	bltz	a14, xC7m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xC7m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xC7m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xC7m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, xC7m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_7
	jx	a12
xC7m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xCFm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xCFm0_p
	bltz	a14, xCFm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx4	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_7
	jx	a12
xCFm0_p:
	l32r	a12, .Lf_plain
	jx	a12
xCFm0_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r16
	callx0	a0
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
#ifdef BOARD_HAS_PSRAM
.Li_leave_1_8:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
#endif
xCFm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xCFm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx4	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
#ifdef BOARD_HAS_PSRAM
	bgez	a2, .Li_leave_1_8
#else
	bgez	a2, .Li_leave_1_7
#endif
	jx	a12
xCFm1_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r8
	callx0	a0
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
#ifndef BOARD_HAS_PSRAM
.Li_leave_1_8:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
#endif
xD1m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xD1m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xD1m0x0_p
	ball	a13, a15, xD1m0x0_p
	bltz	a14, xD1m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD1m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD1m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, xD1m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, xD1m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, xD1m0x1_p
	addx2	a0, a0, a0
	bltz	a14, xD1m0x1_p
	addx2	a2, a0, a2
	addx8	a13, a14, a13
	l32i.n	a0, a11, 24
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	add.n	a2, a0, a2
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_8
	jx	a12
xD1m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD1m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xD1m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xD1m1x0_p
	addx4	a12, a12, a10
	bltz	a14, xD1m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD1m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD1m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, xD1m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xD1m1x1_p
	addx2	a0, a0, a0
	bltz	a14, xD1m1x1_p
	addx2	a2, a0, a2
	addx8	a13, a14, a13
	l32i.n	a0, a11, 24
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	add.n	a2, a0, a2
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_8
	jx	a12
xD1m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD2m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xD2m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xD2m0_p
	bltz	a14, xD2m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD2m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD2m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xD2m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xD2m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_8
	jx	a12
xD2m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD3m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xD3m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xD3m0_p
	ball	a13, a15, xD3m0_p
	bltz	a14, xD3m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_8
	jx	a12
xD3m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD3m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xD3m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xD3m1_p
	bltz	a14, xD3m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_8
	jx	a12
xD3m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD4:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	beqz	a14, xD4_p
	add.n	a13, a13, a14
	l32i.n	a14, a11, 28
	l16ui	a13, a13, 0
	add.n	a2, a0, a2
	addi.n	a15, a14, -1
#ifdef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	s16i	a13, a15, 0
#ifdef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	memw	
#endif
	l8ui	a12, a3, 1
#ifndef BOARD_HAS_PSRAM
	addi	a14, a14, -2
#endif
	addx2	a2, a9, a2
#ifdef BOARD_HAS_PSRAM
	addi	a2, a2, 44
#endif
	addx4	a12, a12, a10
#ifndef BOARD_HAS_PSRAM
	s32i.n	a14, a11, 28
	addi	a2, a2, 44
#endif
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD4_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD5m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, xD5m0_p
	l32i.n	a0, a11, 24
	bltz	a14, xD5m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	l8ui	a12, a3, 1
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD5m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD5m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, xD5m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD5m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD6m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, xD6m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, xD6m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addi.n	a15, a15, -1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx8	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD6m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD6m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, xD6m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addi.n	a15, a15, -1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD6m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD7m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xD7m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xD7m0_p
	ball	a13, a15, xD7m0_p
	bltz	a14, xD7m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xD7m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD7m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xD7m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xD7m1_p
	l32i.n	a12, a12, 0
	bltz	a14, xD7m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_8
	jx	a12
xD7m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xD8:
	l8ui	a12, a3, 0
	add.n	a2, a9, a2
	addi.n	a2, a2, 12
	addx4	a12, a12, a10
	addi.n	a3, a3, 1
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
	.align	4
xDEm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xDEm0_p
	ball	a13, a15, xDEm0_p
	bbsi	a14, 30, xDEm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	addi.n	a15, a15, -1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 54
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xDEm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xDEm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xDEm1_p
	bbsi	a14, 30, xDEm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addi.n	a15, a15, -1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xDEm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xDFm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xDFm0_p
	ball	a13, a15, xDFm0_p
	bltz	a14, xDFm0_i
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xDFm0_p:
	l32r	a12, .Lf_plain
	jx	a12
xDFm0_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r16
	callx0	a0
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
xDFm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xDFm1_p
	addx4	a12, a12, a10
	bltz	a14, xDFm1_i
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	srai	a8, a13, 31
	addx4	a2, a9, a2
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_8
	jx	a12
xDFm1_p:
	l32r	a12, .Lf_plain
	jx	a12
xDFm1_i:
	movi.n	a14, 4
	l32r	a0, .Lf_io_r8
	callx0	a0
	sub	a13, a4, a15
	srai	a8, a13, 31
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	l32r	a12, .Lf_io_fin
	jx	a12
	.align	4
.Li_leave_1_9:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
xE1m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, xE1m0_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	ball	a13, a15, xE1m0_p
	bltz	a14, xE1m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xE1m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xE1m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	movi	a15, 508
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 4, 12
	bgeu	a14, a15, xE1m1_p
	l32i.n	a15, a11, 60
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bltz	a14, xE1m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xE1m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xE3m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xE3m0_p
	l16ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_9
	jx	a12
xE3m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xE3m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xE3m1_p
	l8ui	a15, a13, 0
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 26
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_9
	jx	a12
xE3m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xE7m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xE7m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	ball	a13, a15, xE7m0_p
	bltz	a14, xE7m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xE7m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xE7m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xE7m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l32i.n	a12, a12, 0
	bltz	a14, xE7m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xE7m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xEFm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xEFm0_p
	bltz	a14, xEFm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx4	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_9
	jx	a12
xEFm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xEFm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xEFm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx4	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	bgez	a2, .Li_leave_1_9
	jx	a12
xEFm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF1m0x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xF1m0x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xF1m0x0_p
	ball	a13, a15, xF1m0x0_p
	bltz	a14, xF1m0x0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_9
	jx	a12
xF1m0x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF1m0x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, xF1m0x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	bbsi	a13, 24, xF1m0x1_p
	extui	a0, a0, 8, 1
	ball	a13, a15, xF1m0x1_p
	addx2	a0, a0, a0
	bltz	a14, xF1m0x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	l16ui	a15, a13, 0
	l32i.n	a0, a11, 24
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a2, a0, a2
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xF1m0x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF1m1x0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xF1m1x0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xF1m1x0_p
	addx4	a12, a12, a10
	bltz	a14, xF1m1x0_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_9
	jx	a12
xF1m1x0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF1m1x1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l8ui	a12, a3, 1
	beqz	a14, xF1m1x1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	extui	a0, a13, 0, 8
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	add.n	a0, a0, a6
	extui	a0, a0, 8, 1
	bbsi	a13, 24, xF1m1x1_p
	addx2	a0, a0, a0
	bltz	a14, xF1m1x1_p
	addx8	a13, a14, a13
	addx2	a2, a0, a2
	l8ui	a15, a13, 0
	l32i.n	a0, a11, 24
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a2, a0, a2
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xF1m1x1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF2m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xF2m0_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	ball	a13, a15, xF2m0_p
	bltz	a14, xF2m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 40
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_9
	jx	a12
xF2m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF2m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a15, a11, 16
	l32i.n	a0, a11, 24
	beqz	a14, xF2m1_p
	add.n	a13, a13, a14
	l16ui	a13, a13, 0
	l8ui	a12, a3, 1
	add.n	a13, a13, a15
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	bltz	a14, xF2m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 34
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xF2m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF3m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xF3m0_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xF3m0_p
	ball	a13, a15, xF3m0_p
	bltz	a14, xF3m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 52
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xF3m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF3m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 28
	l32i.n	a15, a11, 60
	l8ui	a12, a3, 1
	add.n	a13, a13, a14
	sub	a14, a13, a15
	extui	a14, a14, 4, 16
	movi	a15, 511
	bgeu	a14, a15, xF3m1_p
	l16ui	a13, a13, 0
	l32i.n	a15, a11, 16
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xF3m1_p
	bltz	a14, xF3m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 46
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_9
	jx	a12
xF3m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
.Li_leave_1_10:
	l32r	a12, .Lf_leave
	jx	a12
	.align	4
xF5m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, xF5m0_p
	l32i.n	a0, a11, 24
	bltz	a14, xF5m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	l8ui	a12, a3, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	extui	a14, a14, 29, 1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 30
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xF5m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF5m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	l8ui	a12, a3, 1
	bltz	a14, xF5m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 24
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xF5m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF6m0:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32r	a15, .Lf_0x1FFF
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	ball	a13, a15, xF6m0_p
	l32i.n	a0, a11, 24
	bbsi	a14, 30, xF6m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addi.n	a15, a15, 1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx8	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xF6m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF6m1:
	l8ui	a13, a3, 0
	l32i	a14, a11, 124
	l32i.n	a0, a11, 24
	add.n	a13, a13, a5
	add.n	a13, a13, a14
	extui	a13, a13, 0, 16
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a14, 30, xF6m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	addi.n	a15, a15, 1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 1
	addx4	a2, a14, a2
	addx2	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 36
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xF6m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF7m0:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xF7m0_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xF7m0_p
	ball	a13, a15, xF7m0_p
	bltz	a14, xF7m0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx4	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 48
	addi.n	a3, a3, 2
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xF7m0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xF7m1:
	l8ui	a13, a3, 0
	l32i.n	a14, a11, 20
	l32i.n	a0, a11, 24
	l8ui	a12, a3, 1
	beqz	a14, xF7m1_p
	add.n	a13, a13, a14
	l8ui	a15, a13, 2
	l16ui	a13, a13, 0
	addx4	a12, a12, a10
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a6
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xF7m1_p
	l32i.n	a12, a12, 0
	bltz	a14, xF7m1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	add.n	a2, a0, a2
	extui	a14, a14, 29, 1
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	addx2	a2, a14, a2
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx2	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 2
	bgez	a2, .Li_leave_1_10
	jx	a12
xF7m1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xFEm0:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xFEm0_p
	ball	a13, a15, xFEm0_p
	bbsi	a14, 30, xFEm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx8	a2, a14, a2
	addi.n	a15, a15, 1
	s16i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 15
	addi	a2, a2, 54
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xFEm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xFEm1:
	l16ui	a13, a3, 0
	l32i.n	a15, a11, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xFEm1_p
	bbsi	a14, 30, xFEm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	addi.n	a15, a15, 1
	s8i	a15, a13, 0
#ifdef BOARD_HAS_PSRAM
	memw	
#endif
	l8ui	a12, a3, 2
	addx2	a2, a9, a2
	add.n	a2, a9, a2
	addx4	a12, a12, a10
	sext	a7, a15, 7
	addi	a2, a2, 42
	addi.n	a3, a3, 3
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xFEm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xFFm0:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32r	a15, .Lf_0x1FFF
	l32i	a14, a14, 160
	bbsi	a13, 24, xFFm0_p
	ball	a13, a15, xFFm0_p
	bltz	a14, xFFm0_p
	addx8	a13, a14, a13
	l16ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx4	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 16
	srai	a8, a13, 31
	addx4	a2, a9, a2
	addx4	a12, a12, a10
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 16
	addi.n	a8, a8, 1
	sext	a7, a13, 15
	addi	a2, a2, 36
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xFFm0_p:
	l32r	a12, .Lf_plain
	jx	a12
	.align	4
xFFm1:
	l8ui	a15, a3, 2
	l16ui	a13, a3, 0
	l8ui	a12, a3, 3
	slli	a15, a15, 16
	add.n	a13, a13, a15
	add.n	a13, a13, a5
	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, 160
	bbsi	a13, 24, xFFm1_p
	addx4	a12, a12, a10
	bltz	a14, xFFm1_p
	addx8	a13, a14, a13
	l8ui	a15, a13, 0
	extui	a14, a14, 29, 1
	addx2	a2, a14, a2
	sub	a13, a4, a15
	add.n	a13, a13, a8
	xor	a0, a4, a15
	addi.n	a13, a13, -1
	xor	a15, a4, a13
	and	a15, a15, a0
	slli	a15, a15, 24
	srai	a8, a13, 31
	addx4	a2, a9, a2
	s32i.n	a15, a11, 44
	extui	a4, a13, 0, 8
	addi.n	a8, a8, 1
	sext	a7, a13, 7
	addi	a2, a2, 30
	addi.n	a3, a3, 4
	l32i.n	a12, a12, 0
	bgez	a2, .Li_leave_1_10
	jx	a12
xFFm1_p:
	l32r	a12, .Lf_plain
	jx	a12
	.end	no-transform
	.section .dram1.cpux, "aw"
	.align	4
	.global	sn_cpux_tab
sn_cpux_tab:
	.word	plain, x01m0, plain, x03m0, x04m0, x05m0, x06m0, x07m0
	.word	x08m0x0, x09m0, x0Am0, x0B, x0Cm0, x0Dm0, x0Em0, x0Fm0
	.word	x10, x11m0x0, x12m0, x13m0, x14m0, x15m0, x16m0, x17m0
	.word	x18, x19m0x0, x1Am0, x1Bm0, x1Cm0, x1Dm0x0, x1Em0, x1Fm0
	.word	x20, x21m0, x22, x23m0, x24m0, x25m0, x26m0, x27m0
	.word	x28m0x0, x29m0, x2Am0, x2B, x2Cm0, x2Dm0, x2Em0, x2Fm0
	.word	x30, x31m0x0, x32m0, x33m0, x34m0, x35m0, x36m0, x37m0
	.word	x38, x39m0x0, x3Am0, x3Bm0, x3Cm0x0, x3Dm0x0, x3Em0, x3Fm0
	.word	x40m0x0, x41m0, plain, x43m0, x44, x45m0, x46m0, x47m0
	.word	x48m0, x49m0, x4Am0, x4B, x4C, x4Dm0, x4Em0, x4Fm0
	.word	x50, x51m0x0, x52m0, x53m0, x54, x55m0, x56m0, x57m0
	.word	x58, x59m0x0, x5Ax0, x5Bm0, x5C, x5Dm0x0, x5Em0, x5Fm0
	.word	x60, x61m0, x62, x63m0, x64m0, x65m0, x66m0, x67m0
	.word	x68m0, x69m0, x6Am0, x6B, x6C, x6Dm0, x6Em0, x6Fm0
	.word	x70, x71m0x0, x72m0, x73m0, x74m0, x75m0, x76m0, x77m0
	.word	x78, x79m0x0, x7Ax0, x7Bm0, x7C, x7Dm0x0, x7Em0, x7Fm0
	.word	x80, x81m0, x82, x83m0, x84x0, x85m0, x86x0, x87m0
	.word	x88x0, x89m0, x8Am0, x8B, x8Cx0, x8Dm0, x8Ex0, x8Fm0
	.word	x90, x91m0, x92m0, x93m0, x94x0, x95m0, x96x0, x97m0
	.word	x98m0, x99m0, x9A, x9Bx0, x9Cm0, x9Dm0, x9Em0, x9Fm0
	.word	xA0x0, xA1m0, xA2x0, xA3m0, xA4x0, xA5m0, xA6x0, xA7m0
	.word	xA8m0x0, xA9m0, xAAm0x0, xAB, xACx0, xADm0, xAEx0, xAFm0
	.word	xB0, xB1m0x0, xB2m0, xB3m0, xB4x0, xB5m0, xB6x0, xB7m0
	.word	xB8, xB9m0x0, xBAx0, xBBx0, xBCx0, xBDm0x0, xBEx0, xBFm0
	.word	xC0x0, xC1m0, xC2m0x0, xC3m0, xC4x0, xC5m0, xC6m0, xC7m0
	.word	xC8x0, xC9m0, xCAx0, plain, xCCx0, xCDm0, xCEm0, xCFm0
	.word	xD0, xD1m0x0, xD2m0, xD3m0, xD4, xD5m0, xD6m0, xD7m0
	.word	xD8, xD9m0x0, xDAx0, plain, plain, xDDm0x0, xDEm0, xDFm0
	.word	xE0x0, xE1m0, xE2m0x0, xE3m0, xE4x0, xE5m0, xE6m0, xE7m0
	.word	xE8x0, xE9m0, xEA, xEBm0, xECx0, xEDm0, xEEm0, xEFm0
	.word	xF0, xF1m0x0, xF2m0, xF3m0, xF4, xF5m0, xF6m0, xF7m0
	.word	plain, xF9m0x0, xFAx0, plain, xFC, xFDm0x0, xFEm0, xFFm0
	.word	plain, x01m0, plain, x03m0, x04m0, x05m0, x06m0, x07m0
	.word	x08m0x1, x09m0, x0Am0, x0B, x0Cm0, x0Dm0, x0Em0, x0Fm0
	.word	x10, x11m0x1, x12m0, x13m0, x14m0, x15m0, x16m0, x17m0
	.word	x18, x19m0x1, x1Am0, x1Bm0, x1Cm0, x1Dm0x1, x1Em0, x1Fm0
	.word	x20, x21m0, x22, x23m0, x24m0, x25m0, x26m0, x27m0
	.word	x28m0x1, x29m0, x2Am0, x2B, x2Cm0, x2Dm0, x2Em0, x2Fm0
	.word	x30, x31m0x1, x32m0, x33m0, x34m0, x35m0, x36m0, x37m0
	.word	x38, x39m0x1, x3Am0, x3Bm0, x3Cm0x1, x3Dm0x1, x3Em0, x3Fm0
	.word	x40m0x1, x41m0, plain, x43m0, plain, x45m0, x46m0, x47m0
	.word	x48m0, x49m0, x4Am0, x4B, x4C, x4Dm0, x4Em0, x4Fm0
	.word	x50, x51m0x1, x52m0, x53m0, plain, x55m0, x56m0, x57m0
	.word	x58, x59m0x1, x5Ax1, x5Bm0, x5C, x5Dm0x1, x5Em0, x5Fm0
	.word	x60, x61m0, x62, x63m0, x64m0, x65m0, x66m0, x67m0
	.word	x68m0, x69m0, x6Am0, x6B, x6C, x6Dm0, x6Em0, x6Fm0
	.word	x70, x71m0x1, x72m0, x73m0, x74m0, x75m0, x76m0, x77m0
	.word	x78, x79m0x1, x7Ax1, x7Bm0, x7C, x7Dm0x1, x7Em0, x7Fm0
	.word	x80, x81m0, x82, x83m0, x84x1, x85m0, x86x1, x87m0
	.word	x88x1, x89m0, x8Am0, x8B, x8Cx1, x8Dm0, x8Ex1, x8Fm0
	.word	x90, x91m0, x92m0, x93m0, x94x1, x95m0, x96x1, x97m0
	.word	x98m0, x99m0, x9A, x9Bx1, x9Cm0, x9Dm0, x9Em0, x9Fm0
	.word	xA0x1, xA1m0, xA2x1, xA3m0, xA4x1, xA5m0, xA6x1, xA7m0
	.word	xA8m0x1, xA9m0, xAAm0x1, xAB, xACx1, xADm0, xAEx1, xAFm0
	.word	xB0, xB1m0x1, xB2m0, xB3m0, xB4x1, xB5m0, xB6x1, xB7m0
	.word	xB8, xB9m0x1, xBAx1, xBBx1, xBCx1, xBDm0x1, xBEx1, xBFm0
	.word	xC0x1, xC1m0, xC2m0x1, xC3m0, xC4x1, xC5m0, xC6m0, xC7m0
	.word	xC8x1, xC9m0, xCAx1, plain, xCCx1, xCDm0, xCEm0, xCFm0
	.word	xD0, xD1m0x1, xD2m0, xD3m0, xD4, xD5m0, xD6m0, xD7m0
	.word	xD8, xD9m0x1, xDAx1, plain, plain, xDDm0x1, xDEm0, xDFm0
	.word	xE0x1, xE1m0, xE2m0x1, xE3m0, xE4x1, xE5m0, xE6m0, xE7m0
	.word	xE8x1, xE9m0, xEA, xEBm0, xECx1, xEDm0, xEEm0, xEFm0
	.word	xF0, xF1m0x1, xF2m0, xF3m0, xF4, xF5m0, xF6m0, xF7m0
	.word	plain, xF9m0x1, xFAx1, plain, xFC, xFDm0x1, xFEm0, xFFm0
	.word	plain, x01m1, plain, x03m1, x04m1, x05m1, x06m1, x07m1
	.word	x08m1x0, x09m1, x0Am1, x0B, x0Cm1, x0Dm1, x0Em1, x0Fm1
	.word	x10, x11m1x0, x12m1, x13m1, x14m1, x15m1, x16m1, x17m1
	.word	x18, x19m1x0, x1Am1, x1Bm1, x1Cm1, x1Dm1x0, x1Em1, x1Fm1
	.word	x20, x21m1, x22, x23m1, x24m1, x25m1, x26m1, x27m1
	.word	x28m1x0, x29m1, x2Am1, x2B, x2Cm1, x2Dm1, x2Em1, x2Fm1
	.word	x30, x31m1x0, x32m1, x33m1, x34m1, x35m1, x36m1, x37m1
	.word	x38, x39m1x0, x3Am1, x3Bm1, x3Cm1x0, x3Dm1x0, x3Em1, x3Fm1
	.word	x40m1x0, x41m1, plain, x43m1, plain, x45m1, x46m1, x47m1
	.word	x48m1, x49m1, x4Am1, x4B, x4C, x4Dm1, x4Em1, x4Fm1
	.word	x50, x51m1x0, x52m1, x53m1, plain, x55m1, x56m1, x57m1
	.word	x58, x59m1x0, x5Ax0, x5Bm1, x5C, x5Dm1x0, x5Em1, x5Fm1
	.word	x60, x61m1, x62, x63m1, x64m1, x65m1, x66m1, x67m1
	.word	x68m1, x69m1, x6Am1, x6B, x6C, x6Dm1, x6Em1, x6Fm1
	.word	x70, x71m1x0, x72m1, x73m1, x74m1, x75m1, x76m1, x77m1
	.word	x78, x79m1x0, x7Ax0, x7Bm1, x7C, x7Dm1x0, x7Em1, x7Fm1
	.word	x80, x81m1, x82, x83m1, x84x0, x85m1, x86x0, x87m1
	.word	x88x0, x89m1, x8Am1, x8B, x8Cx0, x8Dm1, x8Ex0, x8Fm1
	.word	x90, x91m1, x92m1, x93m1, x94x0, x95m1, x96x0, x97m1
	.word	x98m1, x99m1, x9A, x9Bx0, x9Cm1, x9Dm1, x9Em1, x9Fm1
	.word	xA0x0, xA1m1, xA2x0, xA3m1, xA4x0, xA5m1, xA6x0, xA7m1
	.word	xA8m1x0, xA9m1, xAAm1x0, xAB, xACx0, xADm1, xAEx0, xAFm1
	.word	xB0, xB1m1x0, xB2m1, xB3m1, xB4x0, xB5m1, xB6x0, xB7m1
	.word	xB8, xB9m1x0, xBAx0, xBBx0, xBCx0, xBDm1x0, xBEx0, xBFm1
	.word	xC0x0, xC1m1, xC2m1x0, xC3m1, xC4x0, xC5m1, xC6m1, xC7m1
	.word	xC8x0, xC9m1, xCAx0, plain, xCCx0, xCDm1, xCEm1, xCFm1
	.word	xD0, xD1m1x0, xD2m1, xD3m1, xD4, xD5m1, xD6m1, xD7m1
	.word	xD8, xD9m1x0, xDAx0, plain, plain, xDDm1x0, xDEm1, xDFm1
	.word	xE0x0, xE1m1, xE2m1x0, xE3m1, xE4x0, xE5m1, xE6m1, xE7m1
	.word	xE8x0, xE9m1, xEA, xEBm1, xECx0, xEDm1, xEEm1, xEFm1
	.word	xF0, xF1m1x0, xF2m1, xF3m1, xF4, xF5m1, xF6m1, xF7m1
	.word	plain, xF9m1x0, xFAx0, plain, xFC, xFDm1x0, xFEm1, xFFm1
	.word	plain, x01m1, plain, x03m1, x04m1, x05m1, x06m1, x07m1
	.word	x08m1x1, x09m1, x0Am1, x0B, x0Cm1, x0Dm1, x0Em1, x0Fm1
	.word	x10, x11m1x1, x12m1, x13m1, x14m1, x15m1, x16m1, x17m1
	.word	x18, x19m1x1, x1Am1, x1Bm1, x1Cm1, x1Dm1x1, x1Em1, x1Fm1
	.word	x20, x21m1, x22, x23m1, x24m1, x25m1, x26m1, x27m1
	.word	x28m1x1, x29m1, x2Am1, x2B, x2Cm1, x2Dm1, x2Em1, x2Fm1
	.word	x30, x31m1x1, x32m1, x33m1, x34m1, x35m1, x36m1, x37m1
	.word	x38, x39m1x1, x3Am1, x3Bm1, x3Cm1x1, x3Dm1x1, x3Em1, x3Fm1
	.word	x40m1x1, x41m1, plain, x43m1, plain, x45m1, x46m1, x47m1
	.word	x48m1, x49m1, x4Am1, x4B, x4C, x4Dm1, x4Em1, x4Fm1
	.word	x50, x51m1x1, x52m1, x53m1, plain, x55m1, x56m1, x57m1
	.word	x58, x59m1x1, x5Ax1, x5Bm1, x5C, x5Dm1x1, x5Em1, x5Fm1
	.word	x60, x61m1, x62, x63m1, x64m1, x65m1, x66m1, x67m1
	.word	x68m1, x69m1, x6Am1, x6B, x6C, x6Dm1, x6Em1, x6Fm1
	.word	x70, x71m1x1, x72m1, x73m1, x74m1, x75m1, x76m1, x77m1
	.word	x78, x79m1x1, x7Ax1, x7Bm1, x7C, x7Dm1x1, x7Em1, x7Fm1
	.word	x80, x81m1, x82, x83m1, x84x1, x85m1, x86x1, x87m1
	.word	x88x1, x89m1, x8Am1, x8B, x8Cx1, x8Dm1, x8Ex1, x8Fm1
	.word	x90, x91m1, x92m1, x93m1, x94x1, x95m1, x96x1, x97m1
	.word	x98m1, x99m1, x9A, x9Bx1, x9Cm1, x9Dm1, x9Em1, x9Fm1
	.word	xA0x1, xA1m1, xA2x1, xA3m1, xA4x1, xA5m1, xA6x1, xA7m1
	.word	xA8m1x1, xA9m1, xAAm1x1, xAB, xACx1, xADm1, xAEx1, xAFm1
	.word	xB0, xB1m1x1, xB2m1, xB3m1, xB4x1, xB5m1, xB6x1, xB7m1
	.word	xB8, xB9m1x1, xBAx1, xBBx1, xBCx1, xBDm1x1, xBEx1, xBFm1
	.word	xC0x1, xC1m1, xC2m1x1, xC3m1, xC4x1, xC5m1, xC6m1, xC7m1
	.word	xC8x1, xC9m1, xCAx1, plain, xCCx1, xCDm1, xCEm1, xCFm1
	.word	xD0, xD1m1x1, xD2m1, xD3m1, xD4, xD5m1, xD6m1, xD7m1
	.word	xD8, xD9m1x1, xDAx1, plain, plain, xDDm1x1, xDEm1, xDFm1
	.word	xE0x1, xE1m1, xE2m1x1, xE3m1, xE4x1, xE5m1, xE6m1, xE7m1
	.word	xE8x1, xE9m1, xEA, xEBm1, xECx1, xEDm1, xEEm1, xEFm1
	.word	xF0, xF1m1x1, xF2m1, xF3m1, xF4, xF5m1, xF6m1, xF7m1
	.word	plain, xF9m1x1, xFAx1, plain, xFC, xFDm1x1, xFEm1, xFFm1
