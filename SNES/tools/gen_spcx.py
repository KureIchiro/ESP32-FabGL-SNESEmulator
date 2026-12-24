# ============================================================================
#  snescore - SNES core for the ESP32
#  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
#
#  gen_spcx.py: writes snes_spcx.S, the fast SPC700 in the machine language of the ESP32
#
#  gen_spcx.py <output .S> [file with the hot handlers] [--fix]
#
#  The handlers are written and sorted as in gen_cpux.py. Accesses near the I/O registers (00F0h-00FFh, for absolute
#  addresses the whole page 0, for writes also FFxxh) have an end of their own; what is rare is left to the C version.
# ============================================================================
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_cpux as g
from gen_cpux import H, CYC, PC, A, X, Y, NZ, CF, TAB, T0, T1, T2, T3, T4
PAGE, RAM, FR = 'a9', 'a11', 'a1'                               # host addresses of the direct page and of the sound memory; the stack frame
g.CPU = FR
F = dict(ret=0, sp=4, stk=8, v=12, h=16, psw=20, clk=24, at=28, sig=32, s=36, no=40, cf=44, page=48, t1=52, ram=56, tm=60)
handlers, table = {}, [None] * 256

def go(h, K):                                                   # T2 = host address of the next instruction
    h.i('addi', CYC, CYC, K); h.i('l8ui', T0, T2, 0, mem='prog'); h.i('addi', PC, T2, 1); h.i('addx4', T0, T0, TAB); h.i('l32i', T0, T0, 0, mem='tab'); h.flush()
def fin(h, n, stored=False):
    h.i('addi', CYC, CYC, h.K)
    if stored and g.FIX: h.i('memw')
    h.i('l8ui', T0, PC, n - 1); h.i('addi', PC, PC, n); h.i('addx4', T0, T0, TAB); h.i('l32i', T0, T0, 0, mem='tab'); h.flush()
    h.raw('bgez', CYC, '@leave'); h.raw('jx', T0)
def stub(h):                                                    # the end for I/O: T1 = host address -> address
    s = h.stub = H(h.name + '_i'); s.i('addi', CYC, CYC, h.K); s.i('sub', T1, T1, RAM); return s
def s_read(s): s.raw('call0', '@com:rd_io'); s.loaded = True
def s_write(s): s.raw('call0', '@com:wr_io')
def s_fin(s, n): s.raw('j', '@com:fin%d' % n)

# ---- addresses: T1 = host address ----
def dpx(idx=None, at=0, word=False):
    def f(h, w=0):
        h.i('l8ui', T1, PC, at)
        if idx: h.i('add', T1, T1, idx); h.i('extui', T1, T1, 0, 8)
        h.i('addi', T2, T1, 17 if word else 16); h.i('add', T1, T1, PAGE)
        (h.bail if word else h.iobail)('bbsi', T2, 8)
    f.n = 2
    return f
def ix(r):                                                      # (X), (Y)
    def f(h, w=0): h.i('addi', T2, r, 16); h.i('add', T1, r, PAGE); h.iobail('bbsi', T2, 8)
    f.n = 1
    return f
def pages(h, w):                                                # T1: 16-bit address
    h.i('extui', T2, T1, 8, 8)
    if w: h.i('addi', T2, T2, 1); h.i('extui', T2, T2, 1, 7)
    h.i('add', T1, T1, RAM); h.iobail('beqz', T2)
def ab(idx=None):
    def f(h, w=0):
        h.i('l16ui', T1, PC, 0)
        if idx: h.i('add', T1, T1, idx); h.i('extui', T1, T1, 0, 16)
        pages(h, w)
    f.n = 3
    return f
def ind(pre=None, post=None):                                   # (dp+X), (dp)+Y
    def f(h, w=0):
        dpx(pre, 0, True)(h); h.i('l16ui', T1, T1, 0)
        if post: h.i('add', T1, T1, post); h.i('extui', T1, T1, 0, 16)
        pages(h, w)
    f.n = 2
    return f
dp, dp_x, dp_y = dpx(), dpx(X), dpx(Y)

# ---- what is done with the data ----
def nz(h, r): h.i('sext', NZ, r, 7)
def ld(h, r):
    if not h.loaded: h.i('l8ui', r, T1, 0)
    elif r != T3: h.i('mov', r, T3)
def f_mov(r):
    def f(h, imm=False):
        if imm: h.i('mov', r, T3)
        else: ld(h, r)
        nz(h, r)
    return f
def logic(op):
    def f(h, imm=False):
        if not imm: ld(h, T3)
        h.i(op, A, A, T3); nz(h, A)
    return f
def f_cmp(r):
    def f(h, imm=False):
        if not imm: ld(h, T3)
        h.i('sub', T2, r, T3); nz(h, T2); h.i('srai', CF, T2, 31); h.i('addi', CF, CF, 1)
    return f
def adc(h):                                                     # A + T3 + CF
    h.i('add', T4, A, T3); h.i('add', T4, T4, CF)
    h.i('xor', T2, A, T4); h.i('xor', T0, T2, T3); h.i('xor', T3, T3, T4); h.i('and', T3, T3, T2)
    h.i('s32i', T0, FR, F['h']); h.i('s32i', T3, FR, F['v'])
    h.i('extui', A, T4, 0, 8); h.i('extui', CF, T4, 8, 1); nz(h, T4)
def f_adc(h, imm=False):
    if not imm: ld(h, T3)
    adc(h)
def f_sbc(h, imm=False):
    if not imm: ld(h, T3)
    h.i('movi', T2, 255); h.i('xor', T3, T3, T2); adc(h)
def modify(op, r, dst):
    def f(h):
        if op == 'asl': h.i('slli', T2, r, 1); h.i('extui', CF, r, 7, 1); h.i('extui', dst, T2, 0, 8)
        elif op == 'rol': h.i('slli', T2, r, 1); h.i('add', T2, T2, CF); h.i('extui', CF, r, 7, 1); h.i('extui', dst, T2, 0, 8)
        elif op == 'lsr': h.i('extui', CF, r, 0, 1); h.i('extui', dst, r, 1, 7)
        elif op == 'ror': h.i('slli', T2, CF, 7); h.i('extui', CF, r, 0, 1); h.i('extui', dst, r, 1, 7); h.i('add', dst, dst, T2)
        else: h.i('addi', dst, r, 1 if op == 'inc' else -1); h.i('extui', dst, dst, 0, 8)
        nz(h, dst)
    return f

def put(op, K, make):
    n = 's%02X' % op; h = H(n); h.K = K; h.io = True; make(h); h.flush(); handlers[n] = h; table[op] = n
def load(op, K, am, f):
    def m(h):
        am(h); f(h); fin(h, am.n)
        s = stub(h); s_read(s); f(s); s_fin(s, am.n)
    put(op, K, m)
def store(op, K, am, r, after=None):
    def m(h):
        am(h, 1); h.i('s8i', r, T1, 0)
        if after: after(h)
        fin(h, am.n, True)
        s = stub(h); s.i('mov', T3, r)
        if after: after(s)
        s_write(s); s_fin(s, am.n)
    put(op, K, m)
def rmw(op, K, am, f):
    def m(h):
        am(h, 1); h.i('l8ui', T3, T1, 0); f(h); h.i('s8i', T3, T1, 0); fin(h, am.n, True)
        s = stub(h); s_read(s); f(s); s_write(s); s_fin(s, am.n)
    put(op, K, m)
def implied(op, K, f):
    def m(h): f(h); fin(h, 1)
    put(op, K, m)
def imm(op, f):
    def m(h): h.i('l8ui', T3, PC, 0); f(h, True); fin(h, 2)
    put(op, 2, m)

def taken(h, n, K, look=True):                                  # the displacement is the last byte
    h.i('l8ui', T3, PC, n - 2); h.i('sext', T3, T3, 7); h.i('addi', T1, PC, n - 1); h.i('add', T2, T1, T3)
    if look: h.i('addi', T3, T3, 16)
    go(h, K)
    if look: h.raw('bltui', T3, 16, '@back')
    h.raw('bgez', CYC, '@leave'); h.raw('jx', T0)
def branch(h, n, look, op, *a):                                 # op, a: the test that says "not taken"
    l = h.name + '_n'
    h.flush(); h.raw(op, *a, l)
    taken(h, n, h.K + 2, look)
    h.lab(l); fin(h, n)

def push(h, r):
    h.i('l32i', T1, FR, F['sp']); h.i('l32i', T2, FR, F['stk']); h.i('add', T2, T2, T1); h.i('s8i', r, T2, 0)
    h.i('addi', T1, T1, -1); h.i('extui', T1, T1, 0, 8); h.i('s32i', T1, FR, F['sp'])
def pop(h, r):
    h.i('l32i', T1, FR, F['sp']); h.i('l32i', T2, FR, F['stk']); h.i('addi', T1, T1, 1); h.i('extui', T1, T1, 0, 8); h.i('add', T2, T2, T1)
    h.i('l8ui', r, T2, 0); h.i('s32i', T1, FR, F['sp'])

def build():
    # A with memory
    for lo, f in ((0x00, logic('or')), (0x20, logic('and')), (0x40, logic('xor')), (0x60, f_cmp(A)), (0x80, f_adc), (0xA0, f_sbc), (0xE0, f_mov(A))):
        load(lo + 4, 3, dp, f); load(lo + 5, 4, ab(), f); load(lo + 6, 3, ix(X), f); load(lo + 7, 6, ind(pre=X), f); imm(lo + 8, f)
        load(lo + 0x14, 4, dp_x, f); load(lo + 0x15, 5, ab(X), f); load(lo + 0x16, 5, ab(Y), f); load(lo + 0x17, 6, ind(post=Y), f)
    for r, i, d, a, di, didx in ((X, 0xCD, 0xF8, 0xE9, 0xF9, dp_y), (Y, 0x8D, 0xEB, 0xEC, 0xFB, dp_x)):
        imm(i, f_mov(r)); load(d, 3, dp, f_mov(r)); load(a, 4, ab(), f_mov(r)); load(di, 4, didx, f_mov(r))
    for r, i, d, a in ((X, 0xC8, 0x3E, 0x1E), (Y, 0xAD, 0x7E, 0x5E)): imm(i, f_cmp(r)); load(d, 3, dp, f_cmp(r)); load(a, 4, ab(), f_cmp(r))
    for op, K, am, r in ((0xC4, 4, dp, A), (0xC5, 5, ab(), A), (0xC6, 4, ix(X), A), (0xC7, 7, ind(pre=X), A), (0xD4, 5, dp_x, A), (0xD5, 6, ab(X), A), (0xD6, 6, ab(Y), A), (0xD7, 7, ind(post=Y), A),
                         (0xD8, 4, dp, X), (0xC9, 5, ab(), X), (0xD9, 5, dp_y, X), (0xCB, 4, dp, Y), (0xCC, 5, ab(), Y), (0xDB, 5, dp_x, Y)): store(op, K, am, r)
    incx = lambda h: (h.i('addi', X, X, 1), h.i('extui', X, X, 0, 8))
    store(0xAF, 4, ix(X), A, incx)
    load(0xBF, 4, ix(X), lambda h: (f_mov(A)(h), incx(h)))
    # memory with memory or a number
    for op, name in ((0x18, 'or'), (0x38, 'and'), (0x58, 'xor'), (0x78, 'cmp')):
        def m(h, name=name):
            def f(q):
                q.i('l8ui', T2, PC, 0)
                if name == 'cmp': q.i('sub', T2, T3, T2); nz(q, T2); q.i('srai', CF, T2, 31); q.i('addi', CF, CF, 1)
                else: q.i(name, T3, T3, T2); nz(q, T3)
            dpx(None, 1)(h); h.i('l8ui', T3, T1, 0); f(h)
            if name != 'cmp': h.i('s8i', T3, T1, 0)
            fin(h, 3, name != 'cmp')
            s = stub(h); s_read(s); f(s)
            if name != 'cmp': s_write(s)
            s_fin(s, 3)
        put(op, 5, m)
        def m(h, name=name):                                    # dp, dp
            h.io = False
            h.i('l8ui', T3, PC, 0); h.i('addi', T2, T3, 16); h.i('add', T3, T3, PAGE); h.bail('bbsi', T2, 8)
            dpx(None, 1)(h); h.i('l8ui', T2, T3, 0); h.i('l8ui', T3, T1, 0)
            if name == 'cmp': h.i('sub', T2, T3, T2); nz(h, T2); h.i('srai', CF, T2, 31); h.i('addi', CF, CF, 1)
            else: h.i(name, T3, T3, T2); nz(h, T3); h.i('s8i', T3, T1, 0)
            fin(h, 3, name != 'cmp')
        put(op - 0x0F, 6, m)
    def m(h):                                                   # MOV dp, #
        dpx(None, 1)(h); h.i('l8ui', T3, PC, 0); h.i('s8i', T3, T1, 0); fin(h, 3, True)
        s = stub(h); s.i('l8ui', T3, PC, 0); s_write(s); s_fin(s, 3)
    put(0x8F, 5, m)
    def m(h):                                                   # MOV dp, dp
        h.i('l8ui', T3, PC, 0); h.i('addi', T2, T3, 16); h.i('add', T3, T3, PAGE); h.bail('bbsi', T2, 8)
        dpx(None, 1)(h); h.i('l8ui', T3, T3, 0); h.i('s8i', T3, T1, 0); fin(h, 3, True)
        s = stub(h); s.i('l8ui', T3, PC, 0); s.i('add', T3, T3, PAGE); s.i('l8ui', T3, T3, 0); s_write(s); s_fin(s, 3)
    put(0xFA, 5, m)
    # shifts, INC, DEC
    for lo, name in ((0x00, 'asl'), (0x20, 'rol'), (0x40, 'lsr'), (0x60, 'ror'), (0x80, 'dec'), (0xA0, 'inc')):
        f = modify(name, T3, T3)
        rmw(lo + 0x0B, 4, dp, f); rmw(lo + 0x0C, 5, ab(), f); rmw(lo + 0x1B, 5, dp_x, f); implied(lo + 0x1C, 2, modify(name, A, A))
    for op, name, r in ((0x1D, 'dec', X), (0x3D, 'inc', X), (0xDC, 'dec', Y), (0xFC, 'inc', Y)): implied(op, 2, modify(name, r, r))
    # bits
    for n in range(8):
        rmw(n * 32 + 2, 4, dp, lambda h, n=n: (h.i('movi', T2, 1 << n), h.i('or', T3, T3, T2)))
        rmw(n * 32 + 0x12, 4, dp, lambda h, n=n: (h.i('movi', T2, 255 ^ 1 << n), h.i('and', T3, T3, T2)))
        for op, t in ((n * 32 + 3, 'bbci'), (n * 32 + 0x13, 'bbsi')):
            def m(h, n=n, t=t):
                dp(h); h.i('l8ui', T3, T1, 0); branch(h, 3, True, t, T3, n)
                s = stub(h); s_read(s); l = h.name + '_t'; s.raw('bbsi' if t == 'bbci' else 'bbci', T3, n, l); s_fin(s, 3); s.lab(l); s.raw('j', '@com:take3')
            put(op, 5, m)
    for op, K, f in ((0x0A, 5, 'or'), (0x2A, 5, 'ornot'), (0x4A, 4, 'and'), (0x6A, 4, 'andnot'), (0x8A, 5, 'xor'), (0xAA, 4, 'mov')):
        def m(h, f=f):
            def bit(q):                                         # T3: the byte; bits 13-15 of the operand: which bit
                q.i('l16ui', T2, PC, 0); q.i('extui', T2, T2, 13, 3); q.i('ssr', T2); q.raw('srl', T3, T3); q.i('extui', T3, T3, 0, 1)
                if f.endswith('not'): q.i('movi', T2, 1); q.i('xor', T3, T3, T2)
                if f == 'mov': q.i('mov', CF, T3)
                else: q.i(f.replace('not', ''), CF, CF, T3)
            h.i('l16ui', T1, PC, 0); h.i('extui', T1, T1, 0, 13); pages(h, 0); h.i('l8ui', T3, T1, 0); bit(h); fin(h, 3)
            s = stub(h); s_read(s); bit(s); s_fin(s, 3)
        put(op, K, m)
    for op, K in ((0xCA, 6), (0xEA, 5)):                        # MOV1 m.b, C   NOT1 m.b
        def m(h, op=op):
            def bit(q):
                q.i('l16ui', T2, PC, 0); q.i('extui', T2, T2, 13, 3); q.i('ssl', T2); q.i('movi', T4, 1); q.raw('sll', T4, T4)
                if op == 0xEA: q.i('xor', T3, T3, T4)
                else: q.raw('sll', T2, CF); q.i('or', T3, T3, T4); q.i('xor', T3, T3, T4); q.i('or', T3, T3, T2)
            h.i('l16ui', T1, PC, 0); h.i('extui', T1, T1, 0, 13); pages(h, 1); h.i('l8ui', T3, T1, 0); bit(h); h.i('s8i', T3, T1, 0); fin(h, 3, True)
            s = stub(h); s_read(s); bit(s); s_write(s); s_fin(s, 3)
        put(op, K, m)
    def tst(op):
        def f(h):
            h.i('sub', T2, A, T3); nz(h, T2)
            h.i('or', T3, T3, A)
            if op == 0x4E: h.i('xor', T3, T3, A)
        return f
    for op in (0x0E, 0x4E): rmw(op, 6, ab(), tst(op))
    # 16 bits
    word = dpx(None, 0, True)
    def m(h): word(h); h.i('l16ui', T3, T1, 0); h.i('extui', A, T3, 0, 8); h.i('extui', Y, T3, 8, 8); h.i('sext', NZ, T3, 15); fin(h, 2)
    put(0xBA, 5, m)
    def m(h): word(h); h.i('slli', T3, Y, 8); h.i('add', T3, T3, A); h.i('s16i', T3, T1, 0); fin(h, 2, True)
    put(0xDA, 5, m)
    for op, k in ((0x1A, -1), (0x3A, 1)):
        def m(h, k=k): word(h); h.i('l16ui', T3, T1, 0); h.i('addi', T3, T3, k); h.i('sext', NZ, T3, 15); h.i('s16i', T3, T1, 0); fin(h, 2, True)
        put(op, 6, m)
    def m(h):                                                   # CMPW
        word(h); h.i('l16ui', T3, T1, 0); h.i('slli', T2, Y, 8); h.i('add', T2, T2, A); h.i('sub', T2, T2, T3)
        h.i('sext', NZ, T2, 15); h.i('srai', CF, T2, 31); h.i('addi', CF, CF, 1); fin(h, 2)
    put(0x5A, 4, m)
    for op, sub in ((0x7A, 0), (0x9A, 1)):                      # ADDW, SUBW
        def m(h, sub=sub):
            word(h); h.i('l16ui', T3, T1, 0); h.i('slli', T1, Y, 8); h.i('add', T1, T1, A)
            if sub: h.i('movi', T2, -1); h.i('xor', T3, T3, T2); h.i('extui', T3, T3, 0, 16)
            h.i('add', T4, T1, T3)
            if sub: h.i('addi', T4, T4, 1)
            h.i('xor', T2, T1, T4); h.i('xor', T0, T2, T3); h.i('xor', T3, T3, T4); h.i('and', T3, T3, T2)
            h.i('srli', T0, T0, 8); h.i('srli', T3, T3, 8); h.i('s32i', T0, FR, F['h']); h.i('s32i', T3, FR, F['v'])
            h.i('extui', A, T4, 0, 8); h.i('extui', Y, T4, 8, 8); h.i('extui', CF, T4, 16, 1); h.i('sext', NZ, T4, 15); fin(h, 2)
        put(op, 5, m)
    def m(h): h.i('mul16u', T3, Y, A); h.i('extui', A, T3, 0, 8); h.i('extui', Y, T3, 8, 8); nz(h, Y); fin(h, 1)
    put(0xCF, 9, m)
    # branches and jumps
    def z(op):
        def m(h): h.i('slli', T1, NZ, 1); branch(h, 2, True, op, T1)
        return m
    put(0xF0, 2, z('bnez')); put(0xD0, 2, z('beqz'))
    put(0x10, 2, lambda h: branch(h, 2, True, 'bltz', NZ)); put(0x30, 2, lambda h: branch(h, 2, True, 'bgez', NZ))
    put(0x90, 2, lambda h: branch(h, 2, True, 'bnez', CF)); put(0xB0, 2, lambda h: branch(h, 2, True, 'beqz', CF))
    def v(op):
        def m(h): h.i('l32i', T1, FR, F['v']); branch(h, 2, True, op, T1, 7)
        return m
    put(0x50, 2, v('bbsi')); put(0x70, 2, v('bbci'))
    put(0x2F, 4, lambda h: taken(h, 2, 4))
    for op, K, am, look in ((0x2E, 5, dp, True), (0xDE, 6, dp_x, False)):       # CBNE
        def m(h, am=am, look=look): h.io = False; am(h); h.i('l8ui', T3, T1, 0); branch(h, 3, look, 'beq', T3, A)
        put(op, K, m)
    def m(h):                                                   # DBNZ dp
        h.io = False; dp(h); h.i('l8ui', T3, T1, 0); h.i('addi', T3, T3, -1); h.i('extui', T3, T3, 0, 8); h.i('s8i', T3, T1, 0)
        if g.FIX: h.i('memw')
        branch(h, 3, False, 'beqz', T3)
    put(0x6E, 5, m)
    def m(h): h.i('addi', Y, Y, -1); h.i('extui', Y, Y, 0, 8); branch(h, 2, False, 'beqz', Y)
    put(0xFE, 4, m)
    def jump(h): h.i('add', T2, T1, RAM); go(h, h.K); h.raw('bgez', CYC, '@leave'); h.raw('jx', T0)
    def m(h): h.i('l16ui', T1, PC, 0); jump(h)
    put(0x5F, 3, m)
    def m(h): h.io = False; ab(X)(h, 1); h.i('l16ui', T1, T1, 0); jump(h)
    put(0x1F, 6, m)
    def call(h, n):                                             # T1 = target
        h.i('l32i', T2, FR, F['sp']); h.bail('beqz', T2)
        h.i('l32i', T4, FR, F['stk']); h.i('sub', T3, PC, RAM); h.i('addi', T3, T3, n); h.i('add', T4, T4, T2); h.i('extui', T0, T3, 8, 8)
        h.i('s8i', T0, T4, 0); h.i('addi', T4, T4, -1); h.i('s8i', T3, T4, 0); h.i('addi', T2, T2, -2); h.i('extui', T2, T2, 0, 8); h.i('s32i', T2, FR, F['sp'])
        if g.FIX: h.i('memw')
        jump(h)
    def m(h): h.i('l16ui', T1, PC, 0); call(h, 2)
    put(0x3F, 8, m)
    def m(h): h.i('l8ui', T1, PC, 0); h.i('addmi', T1, T1, 0x7F00); h.i('addmi', T1, T1, 0x7F00); h.i('addmi', T1, T1, 0x100); call(h, 1)
    put(0x4F, 6, m)
    def m(h):                                                   # RET
        h.i('l32i', T1, FR, F['sp']); h.i('l32i', T2, FR, F['stk']); h.i('addi', T3, T1, 2); h.bail('bbsi', T3, 8); h.i('add', T2, T2, T1); h.i('addi', T2, T2, 1); h.i('s32i', T3, FR, F['sp'])
        h.i('l16ui', T1, T2, 0); jump(h)
    put(0x6F, 5, m)
    # the stack and the flags
    for op, r in ((0x2D, A), (0x4D, X), (0x6D, Y)):
        def m(h, r=r): push(h, r); fin(h, 1, True)
        put(op, 4, m)
    for op, r in ((0xAE, A), (0xCE, X), (0xEE, Y)):
        def m(h, r=r): pop(h, r); fin(h, 1)
        put(op, 4, m)
    def m(h):
        h.i('l32i', T3, FR, F['psw']); h.i('add', T3, T3, CF); h.i('extui', T1, NZ, 31, 1); h.i('slli', T1, T1, 7); h.i('add', T3, T3, T1)
        h.i('slli', T1, NZ, 1); h.i('movi', T2, 2); h.i('movi', T4, 0); h.i('movnez', T2, T4, T1); h.i('add', T3, T3, T2)
        h.i('l32i', T1, FR, F['v']); h.i('extui', T1, T1, 7, 1); h.i('slli', T1, T1, 6); h.i('add', T3, T3, T1)
        h.i('l32i', T1, FR, F['h']); h.i('extui', T1, T1, 4, 1); h.i('slli', T1, T1, 3); h.i('add', T3, T3, T1)
        h.i('sub', T1, PAGE, RAM); h.i('srli', T1, T1, 3); h.i('add', T3, T3, T1); push(h, T3); fin(h, 1, True)
    put(0x0D, 4, m)
    def m(h):
        pop(h, T3); h.i('extui', CF, T3, 0, 1); h.i('extui', T1, T3, 7, 1); h.i('slli', T1, T1, 31); h.i('extui', T2, T3, 1, 1); h.i('addi', T2, T2, -1); h.i('extui', T2, T2, 0, 16); h.i('or', NZ, T1, T2)
        h.i('slli', T1, T3, 1); h.i('s32i', T1, FR, F['v']); h.i('s32i', T1, FR, F['h']); h.i('movi', T1, 0x14); h.i('and', T1, T1, T3); h.i('s32i', T1, FR, F['psw'])
        h.i('extui', T1, T3, 5, 1); h.i('slli', T1, T1, 8); h.i('add', PAGE, RAM, T1); h.i('s32i', PAGE, FR, F['page']); fin(h, 1)
    put(0x8E, 4, m)
    implied(0x20, 2, lambda h: (h.i('mov', PAGE, RAM), h.i('s32i', PAGE, FR, F['page'])))
    implied(0x40, 2, lambda h: (h.i('l32i', PAGE, FR, F['stk']), h.i('s32i', PAGE, FR, F['page'])))
    implied(0x60, 2, lambda h: h.i('movi', CF, 0)); implied(0x80, 2, lambda h: h.i('movi', CF, 1))
    implied(0xED, 3, lambda h: (h.i('movi', T1, 1), h.i('xor', CF, CF, T1)))
    implied(0xE0, 2, lambda h: (h.i('movi', T1, 0), h.i('s32i', T1, FR, F['v']), h.i('s32i', T1, FR, F['h'])))
    implied(0xA0, 3, lambda h: (h.i('l32i', T1, FR, F['psw']), h.i('movi', T2, 4), h.i('or', T1, T1, T2), h.i('s32i', T1, FR, F['psw'])))
    implied(0xC0, 3, lambda h: (h.i('l32i', T1, FR, F['psw']), h.i('movi', T2, 16), h.i('and', T1, T1, T2), h.i('s32i', T1, FR, F['psw'])))
    implied(0x00, 2, lambda h: None)
    # registers
    for op, d, s in ((0x5D, X, A), (0x7D, A, X), (0xDD, A, Y), (0xFD, Y, A)): implied(op, 2, lambda h, d=d, s=s: (h.i('mov', d, s), nz(h, d)))
    implied(0x9D, 2, lambda h: (h.i('l32i', X, FR, F['sp']), nz(h, X)))
    implied(0xBD, 2, lambda h: h.i('s32i', X, FR, F['sp']))
    implied(0x9F, 5, lambda h: (h.i('slli', T1, A, 8), h.i('add', T1, T1, A), h.i('extui', A, T1, 4, 8), nz(h, A)))

COMMON = r'''
/* ---- out: 0 (the time is over), 1 (the C version has to do this instruction), 2 | end << 8 | clocks << 24 (look at this loop) ---- */
plain:	movi.n	a12, 1
	j	store
leave:	movi.n	a12, 0
store:	l32i.n	a14, a1, %(s)d
	neg	a2, a2
	addi.n	a3, a3, -1
	s32i.n	a2, a14, 0
	sub	a3, a3, a11
	s32i.n	a4, a14, 4
	extui	a3, a3, 0, 16
	s32i.n	a5, a14, 8
	s32i.n	a6, a14, 12
	l32i.n	a13, a1, %(sp)d
	s32i.n	a3, a14, 20
	l32i.n	a15, a1, %(psw)d
	s32i.n	a13, a14, 16
	add.n	a15, a15, a8               /* the flags */
	extui	a13, a7, 31, 1
	slli	a13, a13, 7
	add.n	a15, a15, a13
	slli	a13, a7, 1
	bnez	a13, 1f
	addi.n	a15, a15, 2
1:	l32i.n	a13, a1, %(v)d
	l32i.n	a2, a1, %(h)d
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
	l32i.n	a0, a1, %(ret)d
	mov.n	a2, a12
	retw.n

/* ---- uint32_t sn_spcx_run(SnSpc *s, uint8_t *ram, const uint8_t *no): while there is time. no: the head of a loop that is known to do something ---- */
	.align	4
	.global	sn_spcx_run
	.type	sn_spcx_run, @function
sn_spcx_run:
	entry	a1, 96
	mov.n	a14, a2
	mov.n	a11, a3
	s32i.n	a0, a1, %(ret)d
	s32i.n	a4, a1, %(no)d
	s32i.n	a14, a1, %(s)d
	s32i.n	a11, a1, %(ram)d
	l32i.n	a15, a14, 24               /* the flags */
	l32i.n	a13, a14, 16
	l32i.n	a12, a14, 28
	extui	a8, a15, 0, 1
	s32i.n	a13, a1, %(sp)d
	s32i.n	a12, a1, %(clk)d
	extui	a7, a15, 7, 1
	extui	a13, a15, 1, 1
	slli	a7, a7, 31
	addi.n	a13, a13, -1
	extui	a13, a13, 0, 16
	or	a7, a7, a13
	slli	a13, a15, 1
	s32i.n	a13, a1, %(v)d
	s32i.n	a13, a1, %(h)d
	movi.n	a13, 0x14
	and	a13, a13, a15
	s32i.n	a13, a1, %(psw)d
	extui	a13, a15, 5, 1
	slli	a13, a13, 8
	add.n	a9, a11, a13
	s32i.n	a9, a1, %(page)d
	addmi	a13, a11, 0x100
	s32i.n	a13, a1, %(stk)d
	movi.n	a13, 0
	s32i.n	a13, a1, %(at)d
	l32i.n	a2, a14, 0
	l32i.n	a3, a14, 20
	l32i.n	a4, a14, 4
	neg	a2, a2
	add.n	a3, a3, a11
	l32i.n	a5, a14, 8
	l32i.n	a6, a14, 12
	l32r	a10, .Ltab
	j	fin1

/* ---- the end of an instruction with I/O, 1 to 3 bytes ---- */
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

/* ---- a taken BBS / BBC that looked at an I/O register ---- */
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

/* ---- a short branch back was taken: is it a loop that only waits? a13 = behind the branch, a3 = the head + 1 ---- */
	.align	4
back:	addi.n	a14, a3, -1
	l32i.n	a15, a1, %(at)d
	l32i.n	a0, a1, %(no)d
	s32i.n	a14, a1, %(at)d
	beq	a14, a0, 1f
	slli	a0, a5, 8
	slli	a12, a6, 16
	add.n	a0, a0, a4
	add.n	a0, a0, a12
	slli	a12, a8, 24
	add.n	a0, a0, a12                /* A, X, Y and the carry */
	l32i.n	a12, a1, %(sig)d
	s32i.n	a0, a1, %(sig)d
	sub	a0, a0, a12
	l32i.n	a12, a1, %(tm)d
	s32i.n	a2, a1, %(tm)d
	bne	a15, a14, 1f
	bnez	a0, 1f
	bgez	a2, 2f
	sub	a15, a2, a12               /* clocks of the last round */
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

/* ---- a13 = address (kept) -> a15 = the byte there: page 0 ---- */
	.align	4
rd_io:	extui	a14, a13, 4, 12
	addi	a14, a14, -15
	bnez	a14, 1f
	extui	a14, a13, 2, 2
	bnei	a14, 1, 2f
	l32i.n	a14, a1, %(s)d             /* 00F4h-00F7h: from the 65816 */
	extui	a15, a13, 0, 2
	add.n	a14, a14, a15
	l8ui	a15, a14, 40
	ret.n
1:	add.n	a14, a13, a11
	l8ui	a15, a14, 0
	ret.n
2:	s32i.n	a8, a1, %(cf)d
	l32i.n	a11, a1, %(clk)d
	s32i.n	a13, a1, %(t1)d
	mov.n	a10, a13
	add.n	a11, a11, a2
	call8	sn_spc_ioread
	extui	a15, a10, 0, 8
	movi.n	a14, 0
	beqz	a15, iodone
	s32i.n	a14, a1, %(at)d            /* (a timer: the next round will not find the same) */
	j	iodone

/* ---- a15 -> the address a13: page 0 and FFxxh ---- */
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
	l32i.n	a14, a1, %(s)d             /* 00F4h-00F7h: to the 65816 */
	extui	a12, a13, 0, 2
	add.n	a14, a14, a12
	add.n	a12, a13, a11
	s8i	a15, a14, 44
	s8i	a15, a12, 0
	FENCE
	ret.n
4:	extui	a14, a13, 0, 4
	bnei	a14, 2, 5f
	l32i.n	a14, a1, %(s)d             /* 00F2h: the number of the DSP register */
	add.n	a12, a13, a11
	s8i	a15, a14, 48
	s8i	a15, a12, 0
	FENCE
	ret.n
5:	s32i.n	a8, a1, %(cf)d
	l32i.n	a12, a1, %(clk)d
	s32i.n	a13, a1, %(t1)d
	mov.n	a10, a13
	mov.n	a11, a15
	add.n	a12, a12, a2
	call8	sn_spc_iowrite
	j	iodone
3:	s32i.n	a8, a1, %(cf)d
	mov.n	a10, a13
	mov.n	a11, a15
	call8	sn_spc_high
iodone:	l32i.n	a8, a1, %(cf)d
	l32i.n	a9, a1, %(page)d
	l32r	a10, .Ltab
	l32i.n	a11, a1, %(ram)d
	l32i.n	a13, a1, %(t1)d
	FENCE
	ret.n
'''

def main():
    g.FIX = '--fix' in sys.argv
    args = [a for a in sys.argv[1:] if not a.startswith('--')]; hot = None
    if len(args) > 1: hot = {l.split()[0] for l in open(args[1]) if l.strip() and not l.startswith('#')}
    base = H.__init__
    def init(s, name, near=()): base(s, name, near); g.FAR[0] = hot is not None and name not in hot
    H.__init__ = init
    build(); g.handlers = handlers
    names = sorted(handlers); inram = [n for n in names if hot is None or n in hot]; infl = [n for n in names if hot is not None and n not in hot]
    body = []; a = g.emit(inram, False, body); b = 0; bodyf = []
    if infl: b = g.emit(infl, True, bodyf)
    o = ['/* ============================================================================', ' *  snescore - SNES core for the ESP32',
         ' *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)', ' *',
         ' *  snes_spcx.S: the fast SPC700. Made by tools/gen_spcx.py: do not change it here',
         ' *', ' *  a2 clocks (negative: time left)   a3 host address of the program, one byte behind the opcode   a4 A   a5 X   a6 Y',
         ' *  a7 N and Z   a8 carry   a9 direct page   a10 table of handlers   a11 sound memory   a12 next handler   a13-a15, a0 free',
         ' * ============================================================================ */',
         '#if %sdefined(BOARD_HAS_PSRAM)' % ('' if g.FIX else '!'),
         '\t.macro\tFENCE', '\tmemw' if g.FIX else '', '\t.endm',
         '\t.section .iram1.spcx, "ax"', '\t.begin\tno-transform', '\t.align\t4', '.Ltab:\t.word\tsn_spcx_tab', '.Lffc0:\t.word\t0xFFC0']
    o += ['%s:\t.word\t%s' % kv for kv in g.lits[False].items()]
    o.append(COMMON % F); o += body; o.append('\t.end\tno-transform')
    if infl:
        for w in ('leave', 'plain', 'back', 'rd_io', 'wr_io', 'fin1', 'fin2', 'fin3', 'take3'): g.lits[True]['.Lf_' + w] = w
        o += ['\t.section .text.spcx, "ax"', '\t.begin\tno-transform', '\t.align\t4'] + ['%s:\t.word\t%s' % kv for kv in g.lits[True].items()] + bodyf + ['\t.end\tno-transform']
    o += ['\t.section .dram1.spcx, "aw"', '\t.align\t4', 'sn_spcx_tab:']
    for k in range(0, 256, 8): o.append('\t.word\t' + ', '.join(table[k + j] or 'plain' for j in range(8)))
    o.append('#endif')
    open(args[0], 'w', encoding='utf-8', newline='\n').write('\n'.join(o) + '\n')
    print('SPC700 handlers %d: %d in IRAM (%d bytes), %d in flash (%d bytes)' % (len(names), len(inram), a, len(infl), b))
    if '--cost' in sys.argv:
        for n in names: print(n, handlers[n].cost, sum(i.n for i in handlers[n].out) + (sum(i.n for i in handlers[n].stub.out) if handlers[n].stub else 0))
if __name__ == '__main__': main()
