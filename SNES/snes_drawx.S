/* ============================================================================
 *  snescore - SNES core for the ESP32
 *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
 *
 *  snes_drawx.S: the inner loops of the drawing in the machine language of the ESP32. What they do is written in C
 *  in snes_draw.c (tilepass, m7_line, sn_out_plain). They only use internal RAM.
 *  The instructions are in an order in which no value is needed in the two cycles after its load.
 * ============================================================================ */
#if defined(__XTENSA__)

#define KC 0                                   
#define KA 132
#define KU 264

        .section .iram1.sn_drawx, "ax"

 
        .macro  SOLID d, s, t
        srli    \d, \s, 1
        or      \d, \d, \s
        srli    \t, \d, 2
        or      \d, \d, \t
        and     \d, \d, a5
        slli    \t, \d, 4
        sub     \d, \t, \d
        .endm

        .align  4
.Lk1:   .word   0x11111111
.Lke:   .word   0x0F0F0F0F




        .global sn_pass4
        .type   sn_pass4, @function
        .align  4
sn_pass4:
        entry   a1, 48
        s32i.n  a0, a1, 0
        ssr     a5
        l32r    a5, .Lk1
        movi.n  a6, 0
        movi.n  a7, 0
        movi.n  a8, 0
        addi    a2, a2, -4
        movi.n  a9, 33
        loop    a9, .L4end
        l32i.n  a9, a3, 0
        l32i    a15, a2, KU + 4
        movi.n  a11, 0
        movi.n  a0, 0
        xor     a9, a9, a4
        or      a10, a8, a15
        bltz    a9, .L4skip                    
        bbsi    a9, 0, .L4skip                 
        beqz    a10, .L4skip                   
        l16ui   a10, a9, 0
        l16ui   a11, a9, 16
        l32i.n  a12, a3, 4
        l32i.n  a0, a3, 8
        extui   a13, a10, 0, 8
        extui   a10, a10, 8, 8
        extui   a14, a11, 0, 8
        extui   a11, a11, 8, 8
        addx4   a13, a13, a12
        addx4   a10, a10, a12
        addx4   a14, a14, a12
        addx4   a11, a11, a12
        l32i.n  a11, a11, 0
        l32i.n  a14, a14, 0
        l32i.n  a10, a10, 0
        l32i.n  a13, a13, 0
        addx2   a11, a11, a14
        addx2   a11, a11, a10
        addx2   a11, a11, a13
.L4merge:
        src     a12, a11, a6
        beqz    a12, .L4next
        SOLID   a13, a12, a14
        and     a13, a13, a8
        beqz    a13, .L4next
        l32i.n  a14, a2, 0
        l32i    a10, a2, KA
        and     a12, a12, a13
        or      a14, a14, a12
        src     a12, a0, a7
        and     a12, a12, a13
        or      a10, a10, a12
        s32i.n  a14, a2, 0
        s32i    a10, a2, KA
        xor     a8, a8, a13
        s32i    a8, a2, KU
.L4next:
        mov.n   a6, a11
        mov.n   a7, a0
        mov.n   a8, a15
        addi    a3, a3, 16
        addi.n  a2, a2, 4
.L4end:
        l32i.n  a0, a1, 0
        retw.n
.L4skip:
        bnez    a6, .L4merge
        j       .L4next
        .size   sn_pass4, . - sn_pass4

 
        .global sn_pass2
        .type   sn_pass2, @function
        .align  4
sn_pass2:
        entry   a1, 48
        s32i.n  a0, a1, 0
        ssr     a5
        l32r    a5, .Lk1
        movi.n  a6, 0
        movi.n  a7, 0
        movi.n  a8, 0
        movi.n  a14, 0
        addi    a2, a2, -4
        movi.n  a9, 33
        loop    a9, .L2end
        l32i.n  a13, a3, 0
        l32i    a15, a2, KU + 4
        movi.n  a11, 0
        movi.n  a0, 0
        xor     a13, a13, a4
        or      a10, a8, a15
        movi.n  a9, 0
        bltz    a13, .L2skip
        bbsi    a13, 0, .L2skip
        beqz    a10, .L2skip
        l16ui   a10, a13, 0
        l32i.n  a12, a3, 4
        l32i.n  a0, a3, 8
        l32i.n  a9, a3, 12
        extui   a13, a10, 0, 8
        extui   a10, a10, 8, 8
        addx4   a13, a13, a12
        addx4   a10, a10, a12
        l32i.n  a11, a10, 0
        l32i.n  a13, a13, 0
        nop.n
        nop.n
        addx2   a11, a11, a13
.L2merge:
        src     a12, a11, a6
        beqz    a12, .L2next
        SOLID   a13, a12, a10
        and     a13, a13, a8
        beqz    a13, .L2next
        src     a10, a9, a14
        or      a12, a12, a10
        l32i.n  a14, a2, 0
        l32i    a10, a2, KA
        and     a12, a12, a13
        or      a14, a14, a12
        src     a12, a0, a7
        and     a12, a12, a13
        or      a10, a10, a12
        s32i.n  a14, a2, 0
        s32i    a10, a2, KA
        xor     a8, a8, a13
        s32i    a8, a2, KU
.L2next:
        mov.n   a6, a11
        mov.n   a7, a0
        mov.n   a14, a9
        mov.n   a8, a15
        addi    a3, a3, 16
        addi.n  a2, a2, 4
.L2end:
        l32i.n  a0, a1, 0
        retw.n
.L2skip:
        bnez    a6, .L2merge
        j       .L2next
        .size   sn_pass2, . - sn_pass2



        .macro  M7 last=0
        extui   a11, a5, 11, 7
        extui   a12, a4, 11, 7
        slli    a11, a11, 8
        addx2   a11, a12, a11
        add.n   a11, a11, a8
        l8ui    a11, a11, 0                    
        extui   a13, a5, 8, 3
        extui   a14, a4, 8, 3
        addx8   a13, a13, a14
        slli    a11, a11, 7
        addx2   a11, a13, a11
        add.n   a11, a11, a8
        l8ui    a11, a11, 1                    
        add.n   a4, a4, a6
        add.n   a5, a5, a7
        src     a9, a11, a9
        srli    a11, a11, 4
        src     a10, a11, a10
        .endm
        .global sn_m7_line
        .type   sn_m7_line, @function
        .align  4
sn_m7_line:
        entry   a1, 48
        s32i.n  a0, a1, 0
        l32i.n  a8, a1, 48
        ssai    4
        movi.n  a0, 32
.L7word:
        .rept   8
        M7
        .endr
        s32i.n  a9, a2, 0
        addi.n  a2, a2, 4
        s32i.n  a10, a3, 0
        addi.n  a3, a3, 4
        addi.n  a0, a0, -1
        bnez    a0, .L7word
        l32i.n  a0, a1, 0
        retw.n
        .size   sn_m7_line, . - sn_m7_line



        .global sn_out_plain
        .type   sn_out_plain, @function
        .align  4
sn_out_plain:
        entry   a1, 32
        l32r    a6, .Lke
        movi.n  a9, 32
        loop    a9, .Loend
        l32i.n  a8, a2, 0                      
        l32i.n  a10, a3, 0                     
        addi.n  a2, a2, 4
        addi.n  a3, a3, 4
        and     a7, a8, a6
        srli    a8, a8, 4
        and     a11, a10, a6
        and     a8, a8, a6
        sub     a10, a10, a11
        slli    a11, a11, 4
        or      a7, a7, a11
        or      a8, a8, a10
        extui   a10, a7, 0, 8
        extui   a11, a8, 0, 8
        extui   a12, a7, 8, 8
        extui   a13, a8, 8, 8
        addx4   a10, a10, a4
        addx4   a11, a11, a4
        addx4   a12, a12, a4
        addx4   a13, a13, a4
        l8ui    a10, a10, 0
        l8ui    a11, a11, 1
        l8ui    a12, a12, 0
        l8ui    a13, a13, 1
        s8i     a10, a5, 2
        s8i     a11, a5, 3
        s8i     a12, a5, 0
        s8i     a13, a5, 1
        extui   a10, a7, 16, 8
        extui   a11, a8, 16, 8
        extui   a12, a7, 24, 8
        extui   a13, a8, 24, 8
        addx4   a10, a10, a4
        addx4   a11, a11, a4
        addx4   a12, a12, a4
        addx4   a13, a13, a4
        l8ui    a10, a10, 0
        l8ui    a11, a11, 1
        l8ui    a12, a12, 0
        l8ui    a13, a13, 1
        s8i     a10, a5, 6
        s8i     a11, a5, 7
        s8i     a12, a5, 4
        s8i     a13, a5, 5
        addi.n  a5, a5, 8
.Loend:
        retw.n
        .size   sn_out_plain, . - sn_out_plain





#define DM_C 0
#define DM_A 132
#define DS_C 396
#define DS_A 528
#define DS_U 660
#define D_MATH 792

 
        .macro  NUMBERS e, o, c, a, t, u
        l32i    \o, a2, \c
        l32i    \u, a2, \a
        and     \e, \o, \t
        srli    \o, \o, 4
        and     \o, \o, \t
        and     \t, \u, \t
        sub     \u, \u, \t
        slli    \t, \t, 4
        or      \e, \e, \t
        or      \o, \o, \u
        .endm
 
        .macro  BLEND2 k, p, kind
        extui   a0, a6, \k, 8
        extui   a12, a7, \k, 8
    .if \kind < 2
        extui   a10, a8, \k, 8
        extui   a13, a9, \k, 8
        addx4   a10, a10, a4
        addx4   a13, a13, a4
    .endif
        addx4   a0, a0, a4
        addx4   a12, a12, a4
    .if \kind < 2
        l32i.n  a10, a10, 0
        l32i.n  a0, a0, 0
        l32i.n  a13, a13, 0
        l32i.n  a12, a12, 0
    .if \kind == 1
        sub     a10, a11, a10
    .endif
        add.n   a0, a0, a10
    .if \kind == 1
        sub     a13, a11, a13
    .endif
        extui   a10, a0, 0, 6
        add.n   a12, a12, a13
    .else
        l32i.n  a0, a0, 0
        l32i.n  a12, a12, 0
        addx4   a10, a0, a0                    
        add.n   a0, a0, a8
        extui   a10, a0, 0, 6
        add.n   a12, a12, a8
    .endif
        extui   a13, a0, 10, 6
        extui   a0, a0, 20, 6
        addx4   a10, a10, a5
        addx4   a13, a13, a5
        addx4   a0, a0, a5
        l8ui    a10, a10, 0
        l8ui    a13, a13, 0
        l8ui    a0, a0, 0
        extui   a14, a12, 0, 6
        addx4   a14, a14, a5
        addx4   a0, a0, a13
        extui   a13, a12, 10, 6
        extui   a12, a12, 20, 6
        addx4   a13, a13, a5
        addx4   a12, a12, a5
        l8ui    a14, a14, 1
        l8ui    a13, a13, 1
        l8ui    a12, a12, 1
        addx4   a0, a0, a10
        s8i     a0, a3, \p
        addx4   a12, a12, a13
        addx4   a12, a12, a14
        s8i     a12, a3, \p + 1
        .endm

        .align  4
.Lbk:   .word   0x0F0F0F0F
.Lbg:   .word   0x02008020
        .global sn_out_blend
        .type   sn_out_blend, @function
        .align  4
sn_out_blend:
        entry   a1, 64
        s32i.n  a0, a1, 0
        s32i.n  a3, a1, 4                      
        mov.n   a10, a3
        mov.n   a3, a4
        l32i.n  a4, a10, 4
        addi    a15, a2, 127
        addi.n  a15, a15, 1
.Lb_word:
        l32i.n  a10, a1, 4
        l32i    a11, a2, D_MATH
        l32i    a14, a2, DS_U
        l32i.n  a13, a10, 32                   
        l32r    a12, .Lbk
        and     a0, a11, a14
        and     a0, a0, a13
        l32i.n  a13, a10, 28                   
        xor     a11, a11, a0
        beqz    a11, .Lb_plain
        addi.n  a0, a11, 1
        beqz.n  a13, .Lb_onlyfix
        bnez    a0, .Lb_mix                    
        beqz.n  a14, .Lb_other
        addi.n  a0, a14, 1
        bnez    a0, .Lb_mix
        j       .Lb_fix
.Lb_onlyfix:
        beqz    a0, .Lb_fix
        movi.n  a14, -1
        j       .Lb_mix
.Lb_other:
        l32i.n  a5, a10, 8                     
        l32i.n  a13, a10, 24                   
        mov.n   a0, a12
        NUMBERS a6, a7, DM_C, DM_A, a12, a11
        NUMBERS a8, a9, DS_C, DS_A, a0, a11
        bnez    a13, .Lb_sub
        BLEND2  0, 2, 0
        BLEND2  8, 0, 0
        BLEND2  16, 6, 0
        BLEND2  24, 4, 0
        addi.n  a2, a2, 4
        addi.n  a3, a3, 8
        beq     a2, a15, .Lb_end
        j       .Lb_word
.Lb_sub:
        l32r    a11, .Lbg
        BLEND2  0, 2, 1
        BLEND2  8, 0, 1
        BLEND2  16, 6, 1
        BLEND2  24, 4, 1
        addi.n  a2, a2, 4
        addi.n  a3, a3, 8
        beq     a2, a15, .Lb_end
        j       .Lb_word
.Lb_fix:
        l32i.n  a5, a10, 12                    
        l32i.n  a8, a10, 16                    
        NUMBERS a6, a7, DM_C, DM_A, a12, a11
        BLEND2  0, 2, 2
        BLEND2  8, 0, 2
        BLEND2  16, 6, 2
        BLEND2  24, 4, 2
.Lb_next:
        addi.n  a2, a2, 4
        addi.n  a3, a3, 8
        beq     a2, a15, .Lb_end
        j       .Lb_word
.Lb_plain:
        l32i.n  a5, a10, 0                     
        NUMBERS a6, a7, DM_C, DM_A, a12, a11
        extui   a10, a6, 0, 8
        extui   a11, a7, 0, 8
        extui   a12, a6, 8, 8
        extui   a13, a7, 8, 8
        addx4   a10, a10, a5
        addx4   a11, a11, a5
        addx4   a12, a12, a5
        addx4   a13, a13, a5
        l8ui    a10, a10, 0
        l8ui    a11, a11, 1
        l8ui    a12, a12, 0
        l8ui    a13, a13, 1
        s8i     a10, a3, 2
        s8i     a11, a3, 3
        s8i     a12, a3, 0
        s8i     a13, a3, 1
        extui   a10, a6, 16, 8
        extui   a11, a7, 16, 8
        extui   a12, a6, 24, 8
        extui   a13, a7, 24, 8
        addx4   a10, a10, a5
        addx4   a11, a11, a5
        addx4   a12, a12, a5
        addx4   a13, a13, a5
        l8ui    a10, a10, 0
        l8ui    a11, a11, 1
        l8ui    a12, a12, 0
        l8ui    a13, a13, 1
        s8i     a10, a3, 6
        s8i     a11, a3, 7
        s8i     a12, a3, 4
        s8i     a13, a3, 5
        j       .Lb_next
.Lb_end:
        l32i.n  a0, a1, 0
        retw.n

 
        .macro  MIX1 n, m, x, p                
        extui   a12, \n, 0, 8
        bbci    a11, \x * 4, 1f
        addx4   a12, a12, a4
        l32i.n  a0, a12, 0
        bbsi    a14, \x * 4, 2f
        extui   a13, \m, 0, 8
        addx4   a13, a13, a4
        l32i.n  a13, a13, 0
        l32i.n  a5, a1, 12                     
        l32i.n  a12, a1, 16                    
        xor     a13, a13, a5
        sub     a13, a13, a5
        add.n   a0, a0, a12
        l32i.n  a5, a10, 8                     
        add.n   a0, a0, a13
        j       3f
2:      l32i.n  a12, a10, 16                   
        l32i.n  a5, a10, 12                    
        nop.n
        add.n   a0, a0, a12
3:      extui   a12, a0, 0, 6
        extui   a13, a0, 10, 6
        extui   a0, a0, 20, 6
        addx4   a12, a12, a5
        addx4   a13, a13, a5
        addx4   a0, a0, a5
        l8ui    a13, a13, \x
        l8ui    a0, a0, \x
        l8ui    a12, a12, \x
        nop.n
        addx4   a0, a0, a13
        addx4   a12, a0, a12
        j       4f
1:      l32i.n  a5, a10, 0                     
        nop.n
        nop.n
        addx4   a12, a12, a5
        l8ui    a12, a12, \x
        nop.n
        nop.n
4:      s8i     a12, a3, \p
        .endm
.Lb_mix:
        mov.n   a0, a12
        NUMBERS a6, a7, DM_C, DM_A, a12, a13
        NUMBERS a8, a9, DS_C, DS_A, a0, a13
        l32i.n  a12, a10, 24                   
        l32i.n  a13, a10, 20                   
        addi.n  a3, a3, 2                      
        s32i.n  a12, a1, 12
        s32i.n  a13, a1, 16
        movi.n  a0, 4
.Lb_mix2:
        s32i.n  a0, a1, 20
        MIX1    a6, a8, 0, 0
        MIX1    a7, a9, 1, 1
        l32i.n  a0, a1, 20
        srli    a6, a6, 8
        srli    a7, a7, 8
        srli    a8, a8, 8
        srli    a9, a9, 8
        srli    a11, a11, 8
        srli    a14, a14, 8
        addi.n  a0, a0, -1
        movi.n  a12, 2
        bbsi    a0, 0, 5f                      
        addi.n  a3, a3, 4                      
5:      xor     a3, a3, a12
        beqz    a0, 6f
        j       .Lb_mix2
6:      addi    a3, a3, -2                     
        addi.n  a2, a2, 4
        beq     a2, a15, .Lb_end2
        j       .Lb_word
.Lb_end2:
        l32i.n  a0, a1, 0
        retw.n
        .size   sn_out_blend, . - sn_out_blend
#endif
