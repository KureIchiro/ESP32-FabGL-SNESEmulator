/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_dspx.S: the inner loops of the S-DSP in the machine language of the ESP32. What they do is written in C in
 *  snes_dsp.c (run_, brr4, advance, output). The sound memory is the only thing outside of the internal RAM.
 *  The instructions are in an order in which no value is needed in the two cycles after its load.
 * ============================================================================ */
#if defined(__XTENSA__)

 
#define X_PITCH 0
#define X_VL    4
#define X_VR    8
#define X_V     12
#define X_RAM   16
#define X_D     20
#define X_N     24
#define X_ECHO  28
#define X_GAUSS 32
#define X_LAST  36
 
#define V_INTERP 48
#define V_POS   60
#define V_ADDR  64
#define V_OFF   68
#define V_HD    74
 
#define D_ENDX  836
#define ECH     256                            

        .section .iram1.sn_dspx, "ax"





        .macro  SAMPLE
        extui   a11, a3, 12, 3
        extui   a12, a3, 4, 8
        addx2   a11, a11, a9
        addx8   a12, a12, a10
        l16si   a13, a11, 0
        l16si   a14, a12, 0
        l16si   a15, a11, 2
        l16si   a0, a12, 2
        mul16s  a13, a13, a14
        l16si   a14, a11, 4
        mul16s  a15, a15, a0
        l16si   a0, a12, 4
        srai    a13, a13, 11
        srai    a15, a15, 11
        l16si   a11, a11, 6
        mul16s  a14, a14, a0
        l16si   a12, a12, 6
        add.n   a13, a13, a15
        srai    a14, a14, 11
        add.n   a13, a13, a14
        mul16s  a11, a11, a12
        sext    a13, a13, 15
        l16si   a15, a2, 0
        srai    a11, a11, 11
        l16si   a14, a2, 2
        add.n   a13, a13, a11
        clamps  a13, a13, 15
        srai    a13, a13, 1
        mul16s  a13, a13, a5
        add.n   a5, a5, a6
        srai    a13, a13, 11                   
        mul16s  a11, a13, a7
        mul16s  a12, a13, a8
        srai    a11, a11, 6
        srai    a12, a12, 6
        add.n   a15, a15, a11
        add.n   a14, a14, a12
        clamps  a15, a15, 15
        clamps  a14, a14, 15
        s16i    a15, a2, 0
        s16i    a14, a2, 2
        .endm

        .align  4
.L8888: .word   0x8888
        .global sn_dspx_run
        .type   sn_dspx_run, @function
        .align  4
sn_dspx_run:
        entry   a1, 80
        s32i.n  a0, a1, 0
        l32i.n  a11, a2, X_V
        l32i.n  a12, a2, X_RAM
        s32i.n  a2, a1, 32
        s32i.n  a3, a1, 36
        s32i.n  a11, a1, 4
        s32i.n  a12, a1, 24
        l32i.n  a9, a11, V_POS
        l32i.n  a13, a2, X_ECHO
        l32i.n  a7, a2, X_VL
        addx2   a9, a9, a11
        l32i.n  a8, a2, X_VR
        l32i.n  a10, a2, X_GAUSS
        mov.n   a14, a4
        l32i.n  a4, a2, X_PITCH
        mov.n   a2, a3
        l32i.n  a3, a11, V_INTERP
        bnez.n  a13, .Lwet
        loop    a14, .Ldend
        SAMPLE
        addi.n  a2, a2, 4
        bbsi    a3, 14, .Ldnew
.Ldback:
        add.n   a3, a3, a4
.Ldend:
        nop.n                                  
.Lout:
        l32i.n  a11, a1, 4
        l32i.n  a12, a1, 32
        l32i.n  a14, a1, 36
        slli    a13, a13, 1
        s32i.n  a3, a11, V_INTERP
        s32i.n  a13, a12, X_LAST
        l32i.n  a0, a1, 0
        sub     a2, a2, a14
        srli    a2, a2, 2
        retw.n
.Ldnew:
        call0   .Lnext4
        beqz    a11, .Ldback
        add.n   a3, a3, a4
        j       .Lout

        .align  4
.Lwet:
        loop    a14, .Lwend
        SAMPLE
        l16si   a15, a2, ECH
        l16si   a14, a2, ECH + 2
        addi.n  a2, a2, 4
        add.n   a15, a15, a11
        add.n   a14, a14, a12
        clamps  a15, a15, 15
        clamps  a14, a14, 15
        s16i    a15, a2, ECH - 4
        s16i    a14, a2, ECH - 2
        bbsi    a3, 14, .Lwnew
.Lwback:
        add.n   a3, a3, a4
.Lwend:
        j       .Lout
.Lwnew:
        call0   .Lnext4
        beqz    a11, .Lwback
        add.n   a3, a3, a4
        j       .Lout



        .macro  NIB n
        extui   a11, a6, 12 - 4 * \n, 4
        slli    a11, a11, 28
        sra     a11, a11
        .endm
        .macro  PUT n, new
        clamps  a11, a11, 15
        slli    a11, a11, 1
        sext    \new, a11, 15
        s16i    \new, a9, 2 * \n
        s16i    \new, a9, 2 * \n + 24
        .endm
        .macro  F1 n
        NIB     \n
        srai    a12, a7, 1
        neg     a7, a7
        srai    a7, a7, 5
        add.n   a11, a11, a12
        add.n   a11, a11, a7
        PUT     \n, a7
        .endm
        .macro  F2 n, p1, p2
        NIB     \n
        addx2   a12, \p1, \p1
        add.n   a11, a11, \p1
        sub     a11, a11, \p2
        neg     a12, a12
        srai    \p2, \p2, 4
        srai    a12, a12, 6
        add.n   a11, a11, \p2
        add.n   a11, a11, a12
        PUT     \n, \p2
        srai    \p1, \p1, 1
        .endm
        .macro  F3 n, p1, p2
        NIB     \n
        addx4   a12, \p1, \p1
        add.n   a11, a11, \p1
        addx8   a12, \p1, a12
        sub     a11, a11, \p2
        neg     a12, a12
        addx2   \p2, \p2, \p2
        srai    a12, a12, 7
        srai    \p2, \p2, 4
        add.n   a11, a11, a12
        add.n   a11, a11, \p2
        PUT     \n, \p2
        srai    \p1, \p1, 1
        .endm

        .align  4
.Lnext4:
        s32i.n  a5, a1, 8
        s32i.n  a6, a1, 12
        s32i.n  a7, a1, 16
        s32i.n  a8, a1, 20
        l32i.n  a5, a1, 4
        l32i.n  a14, a1, 24
        s32i.n  a13, a1, 28
        l32i    a11, a5, V_ADDR
        l32i    a12, a5, V_OFF
        l8ui    a15, a5, V_HD
        addmi   a3, a3, -0x4000
        add.n   a11, a11, a12
        addi.n  a12, a11, 1
        extui   a11, a11, 0, 16
        extui   a12, a12, 0, 16
        add.n   a11, a11, a14
        add.n   a12, a12, a14
        l8ui    a6, a11, 0
        l8ui    a12, a12, 0
        srli    a13, a15, 4
        extui   a15, a15, 2, 2
        slli    a6, a6, 8
        or      a6, a6, a12
        movi.n  a12, 29
        sub     a12, a12, a13
        addi    a13, a13, -13
        bgez    a13, .Lbig
.Lshift:
        ssr     a12                            
        l16si   a7, a9, 22
        l16si   a8, a9, 20
        beqi    a15, 2, .Lf2
        beqi    a15, 1, .Lf1
        srai    a8, a8, 1
        bnez.n  a15, .Lf3
        .irp    n, 0, 1, 2, 3
        NIB     \n
        slli    a11, a11, 1
        s16i    a11, a9, 2 * \n
        s16i    a11, a9, 2 * \n + 24
        .endr
        j       .Lplace
.Lf1:
        F1      0
        F1      1
        F1      2
        F1      3
        j       .Lplace
.Lf2:
        srai    a8, a8, 1
        F2      0, a7, a8
        F2      1, a8, a7
        F2      2, a7, a8
        F2      3, a8, a7
        j       .Lplace
.Lf3:
        F3      0, a7, a8
        F3      1, a8, a7
        F3      2, a7, a8
        F3      3, a8, a7
.Lplace:
        l32i.n  a11, a5, V_POS
        l32i    a12, a5, V_OFF
        l32i.n  a13, a1, 28
        addi.n  a11, a11, 4
        bltui   a11, 12, 1f
        movi.n  a11, 0
1:      addi.n  a12, a12, 2
        s32i.n  a11, a5, V_POS
        addx2   a9, a11, a5
        movi.n  a11, 0
        bgeui   a12, 8, .Lblock
        s32i    a12, a5, V_OFF
.Lplaced:
        l32i.n  a5, a1, 8
        l32i.n  a6, a1, 12
        l32i.n  a7, a1, 16
        l32i.n  a8, a1, 20
        ret.n
.Lbig:                                         
        l32r    a12, .L8888
        and     a6, a6, a12
        movi.n  a12, 20
        j       .Lshift
.Lblock:                                       
        movi.n  a12, 1
        l32i    a11, a5, V_ADDR
        l8ui    a15, a5, V_HD
        s32i    a12, a5, V_OFF
        addi.n  a11, a11, 9
        bbsi    a15, 0, .Lloop
.Laddr:
        extui   a11, a11, 0, 16
        s32i    a11, a5, V_ADDR
        add.n   a11, a11, a14
        l8ui    a11, a11, 0
        nop.n
        nop.n
        s8i     a11, a5, V_HD
        extui   a11, a11, 0, 2
        addi.n  a11, a11, -1
        beqz.n  a11, 1f
        movi.n  a11, 0
        j       .Lplaced
1:      movi.n  a11, 1
        j       .Lplaced
.Lloop:                                        
        l32i.n  a15, a1, 32
        l32i.n  a6, a15, X_N
        l32i.n  a15, a15, X_D
        ssl     a6
        sll     a12, a12
        l32i    a7, a15, D_ENDX
        slli    a6, a6, 4
        add.n   a6, a6, a15
        or      a7, a7, a12
        s32i    a7, a15, D_ENDX
        l8ui    a6, a6, 4                      
        l8ui    a7, a15, 0x5D                  
        nop.n
        nop.n
        slli    a7, a7, 8
        addx4   a6, a6, a7
        addi.n  a7, a6, 3
        addi.n  a6, a6, 2
        extui   a6, a6, 0, 16
        extui   a7, a7, 0, 16
        add.n   a6, a6, a14
        add.n   a7, a7, a14
        l8ui    a11, a6, 0
        l8ui    a7, a7, 0
        nop.n
        nop.n
        slli    a7, a7, 8
        or      a11, a11, a7
        j       .Laddr
        .size   sn_dspx_run, . - sn_dspx_run

 
#define E_MVL   16
#define E_MVR   20
#define E_EVL   24
#define E_EVR   28
#define E_EFB   32
#define E_WR    36
#define E_HIST  40
#define E_HPOS  44




        .macro  TAP2 j                         
        l16si   a8, a2, 2 * \j
        l16si   a9, a5, 2 * \j + 2
        l16si   a10, a5, 2 * \j + 34
        l16si   a11, a2, 2 * \j + 2
        mul16s  a9, a9, a8
        l16si   a12, a5, 2 * \j + 4
        mul16s  a10, a10, a8
        l16si   a13, a5, 2 * \j + 36
        srai    a9, a9, 6
        mul16s  a12, a12, a11
        srai    a10, a10, 6
        mul16s  a13, a13, a11
        add.n   a14, a14, a9
        srai    a12, a12, 6
        add.n   a15, a15, a10
        srai    a13, a13, 6
        add.n   a14, a14, a12
        add.n   a15, a15, a13
        .endm

        .global sn_dspx_echo
        .type   sn_dspx_echo, @function
        .align  4
sn_dspx_echo:
        entry   a1, 48
        s32i.n  a0, a1, 0
        mov.n   a0, a5
.Lesample:
        l32i.n  a8, a4, 0
        l32i.n  a9, a2, E_HPOS
        l32i.n  a10, a2, E_HIST
        movi.n  a14, 0
        addi.n  a9, a9, 1
        extui   a9, a9, 0, 3
        addx2   a5, a9, a10
        s32i.n  a9, a2, E_HPOS
        slli    a6, a8, 16
        srai    a7, a8, 17
        srai    a6, a6, 17
        s16i    a7, a5, 32
        s16i    a7, a5, 48
        s16i    a6, a5, 0
        s16i    a6, a5, 16
        movi.n  a15, 0
        TAP2    0
        TAP2    2
        TAP2    4
        l16si   a8, a2, 12
        l16si   a9, a5, 14
        l16si   a10, a5, 46
        l16si   a11, a2, 14
        mul16s  a9, a9, a8
        l32i.n  a12, a2, E_EVL
        mul16s  a10, a10, a8
        mul16s  a6, a6, a11
        srai    a9, a9, 6
        mul16s  a7, a7, a11
        srai    a10, a10, 6
        add.n   a14, a14, a9
        srai    a6, a6, 6
        add.n   a15, a15, a10
        srai    a7, a7, 6
        sext    a14, a14, 15
        sext    a6, a6, 15
        sext    a15, a15, 15
        sext    a7, a7, 15
        add.n   a14, a14, a6
        l32i.n  a13, a2, E_EVR
        add.n   a15, a15, a7
        clamps  a14, a14, 15
        clamps  a15, a15, 15
        srai    a14, a14, 1                    
        srai    a15, a15, 1
        l16si   a6, a3, 0
        l32i.n  a8, a2, E_MVL
        l16si   a7, a3, 2
        l32i.n  a9, a2, E_MVR
        mul16s  a12, a14, a12
        mul16s  a6, a6, a8
        mul16s  a13, a15, a13
        mul16s  a7, a7, a9
        srai    a12, a12, 6
        srai    a6, a6, 7
        srai    a13, a13, 6
        srai    a7, a7, 7
        sext    a12, a12, 15
        sext    a6, a6, 15
        sext    a13, a13, 15
        sext    a7, a7, 15
        add.n   a6, a6, a12
        add.n   a7, a7, a13
        l32i.n  a10, a2, E_WR
        clamps  a6, a6, 15
        clamps  a7, a7, 15
        s16i    a6, a3, 0
        s16i    a7, a3, 2
        beqz.n  a10, .Lenext
        l32i.n  a11, a2, E_EFB
        l16si   a8, a3, ECH
        l16si   a9, a3, ECH + 2
        mul16s  a14, a14, a11
        mul16s  a15, a15, a11
        srai    a14, a14, 6
        srai    a15, a15, 6
        sext    a14, a14, 15
        sext    a15, a15, 15
        add.n   a8, a8, a14
        add.n   a9, a9, a15
        clamps  a8, a8, 15
        clamps  a9, a9, 15
        srai    a8, a8, 1
        srai    a9, a9, 1
        extui   a8, a8, 0, 15
        slli    a9, a9, 17
        addx2   a8, a8, a9
        s32i.n  a8, a4, 0
.Lenext:
        addi.n  a0, a0, -1
        addi.n  a3, a3, 4
        addi.n  a4, a4, 4
        beqz.n  a0, 1f
        j       .Lesample
1:      l32i.n  a0, a1, 0
        retw.n
        .size   sn_dspx_echo, . - sn_dspx_echo
#endif
