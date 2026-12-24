# ============================================================================
#  snescore - SNES core for the ESP32
#  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
#
#  gen_cpux.py: writes snes_cpux.S, the fast 65C816 in the machine language of the ESP32
#
#  gen_cpux.py <output .S> [file with the hot handlers]
#
#  A handler is written here as a list of instructions in a readable order; the program sorts them so that
#  the two cycles after a load are not lost. A handler changes nothing before its last check: when a check
#  fails (a 16-bit access over the end of a page, ...) the plain core runs the whole instruction. Loads and
#  stores with an address that is no plain memory (I/O) have an end of their own that calls sn_io_read / sn_io_write.
# ============================================================================
import sys, re

CYC, PC, A, X, Y, NZ, CF, SL, TAB, CPU = 'a2', 'a3', 'a4', 'a5', 'a6', 'a7', 'a8', 'a9', 'a10', 'a11'
T0, T1, T2, T3, T4 = 'a12', 'a13', 'a14', 'a15', 'a0'          # T0: the next instruction
STATE = {CYC, PC, A, X, Y, NZ, CF, SL, TAB}

# offsets in SnCpu (snes.h)
O = dict(cyc=0, a=4, x=8, y=12, db=16, dph=20, dlx=24, sph=28, pcb=32, pb=36, b=40, v=44, p=48, stop=52, irq=56, lowh=60,
         nz=64, cf=68, pch=72, slow=76, tab=80, fast=84, lh=88, ln=92, lc=96, la=100, lx=104, ly=108, lnz=112, lcf=116, s=120, d=124)
MAP = 160                                                       # sizeof(SnCpu): sn_map follows
R_BIT, W_BIT, SLOW_BIT = 31, 30, 29

LOADS = {'l8ui', 'l16ui', 'l16si', 'l32i'}
STORES = {'s8i', 's16i', 's32i'}
B1 = {'beqz', 'bnez', 'bltz', 'bgez'}
B2 = {'beq', 'bne', 'ball', 'bany', 'bnone', 'bnall', 'blt', 'bge', 'bltu', 'bgeu'}
BI = {'bbsi', 'bbci', 'beqi', 'bnei', 'blti', 'bgei', 'bltui', 'bgeui'}
CMOV = {'moveqz', 'movnez', 'movltz', 'movgez'}

class Ins:
    __slots__ = ('op', 'a', 'dst', 'src', 'lat', 'mem', 'bail', 'n', 'lab', 'live')
    def __init__(s, op, a, mem=None, bail=False, live=()):
        s.op, s.a, s.bail, s.lab, s.live = op, list(a), bail, None, set(live)           # bail: 'p' the plain core, 'i' I/O; live: what the end needs
        s.lat = 1; s.mem = None; s.dst = set(); s.src = set()
        if op in LOADS:
            s.dst = {a[0]}; s.src = {a[1]}; s.lat = 3
            s.mem = ('r', mem or ('cpu' if a[1] == CPU else 'prog' if a[1] == PC else 'data'), a[2])
        elif op == 'l32r': s.dst = {a[0]}; s.lat = 3
        elif op in STORES:
            s.src = {a[0], a[1]}; s.mem = ('w', mem or ('cpu' if a[1] == CPU else 'data'), a[2])
        elif op in B1 or op in BI: s.src = {a[0]}
        elif op in B2: s.src = {a[0], a[1]}
        elif op in CMOV: s.dst = {a[0]}; s.src = set(a)
        elif op in ('j', 'jx', 'call0', 'callx0', 'memw', 'nop', 'ret', 'retw'): s.src = {x for x in a if re.match(r'a\d+$', str(x))}
        elif op == 'movi': s.dst = {a[0]}
        elif op in ('ssl', 'ssr', 'ssai'): s.src = {x for x in a if re.match(r'a\d+$', str(x))}
        else: s.dst = {a[0]}; s.src = {x for x in a[1:] if re.match(r'a\d+$', str(x))}
        if op in ('quou', 'mull'): s.lat = 3
        s.n = s.size()
    def size(s):
        op, a = s.op, s.a
        if op in ('l32i', 's32i') and a[2] <= 60 and a[2] % 4 == 0: return 2
        if op == 'add': return 2
        if op == 'addi' and (a[2] == -1 or 1 <= a[2] <= 15): return 2
        if op == 'mov': return 2
        if op == 'movi' and -32 <= a[1] <= 95: return 2
        if op in ('nop', 'ret', 'retw'): return 2
        if op == 'lab': return 0
        return 3
    def text(s, plain):
        op, a = s.op, [str(x) for x in s.a]
        if s.bail: a.append(plain + '_' + s.bail)
        if op in ('l32i', 's32i') and s.n == 2: op += '.n'
        elif op in ('add', 'addi', 'mov', 'movi', 'nop', 'ret', 'retw') and s.n == 2: op += '.n'
        return '\t%s\t%s' % (op, ', '.join(a))

def conflicts(a, b):                                            # memory: must b stay behind a?
    if not a.mem or not b.mem: return False
    (ka, ta, oa), (kb, tb, ob) = a.mem, b.mem
    if ka == 'r' and kb == 'r': return False
    if ta != tb: return {ta, tb} == {'prog', 'data'}
    if ta == 'cpu': return oa == ob
    return ta not in ('map', 'tab')

def schedule(v):
    n = len(v); pred = [[] for _ in v]; succ = [[] for _ in v]
    def dep(i, j, l): pred[j].append((i, l)); succ[i].append((j, l))
    for j in range(n):
        b = v[j]
        for i in range(j - 1, -1, -1):
            a = v[i]
            if a.dst & b.src: dep(i, j, a.lat)
            if a.src & b.dst or a.dst & b.dst: dep(i, j, 1)
            if b.bail and a.dst & b.live: dep(i, j, 1)
            if conflicts(a, b): dep(i, j, 1)
            if a.op == 'memw' or b.op == 'memw':
                if a.mem or b.mem or a.op == b.op: dep(i, j, 1)
            if a.bail and (b.dst & (STATE | a.live) or (b.mem and (b.mem[0] == 'w' or b.mem[1] == 'data')) or b.bail): dep(i, j, 1)
            if b.bail and (a.dst & STATE or (a.mem and a.mem[0] == 'w')): raise SystemExit('state changed before a check: %s | %s' % (a.text('P'), b.text('P')))
    prio = [0] * n
    for i in range(n - 1, -1, -1): prio[i] = max([l + prio[j] for j, l in succ[i]] + [1])
    out, at, left, t, last = [], [None] * n, set(range(n)), 0, None
    while left:
        best = None
        for i in left:
            if any(at[p] is None for p, _ in pred[i]): continue
            e = max([at[p] + l for p, l in pred[i]] + [t])
            k = (e, -prio[i], i)
            if best is None or k < best: best = k
        e, _, i = best
        at[i] = e; t = e + 1; left.discard(i); out.append(v[i])
    return out, t

class H:                                                        # one handler (or common piece)
    def __init__(s, name, near=()):
        s.name, s.v, s.K, s.late, s.out, s.cost, s.need_plain, s.nl = name, [], 0, [], [], 0, False, 0
        s.io, s.stub, s.loaded = None, None, False              # io: there is an end for I/O (stub); loaded: the data is in T3
    def i(s, op, *a, **k): s.v.append(Ins(op, a, k.get('mem'))); return s
    def bail(s, op, *a): s.v.append(Ins(op, a, None, 'p')); s.need_plain = True
    def iobail(s, op, *a):                                      # the address in T1 is no plain memory
        if s.io: s.v.append(Ins(op, a, None, 'i', (T1,)))
        else: s.bail(op, *a)
    def flush(s):
        if s.v:
            o, t = schedule(s.v); s.out += o; s.cost += t; s.v = []
    def raw(s, op, *a, **k):                                    # keeps its place
        s.flush(); s.out.append(Ins(op, a, k.get('mem'))); s.cost += 1
    def lab(s, l): s.flush(); x = Ins('lab', (l,)); s.out.append(x)
    def new(s): s.nl += 1; return '%s_%d' % (s.name, s.nl)
    def tlate(s, reg, sh): s.late.append((reg, sh))             # CYC += reg << sh after the last check
    def tadd(s, reg, sh): s.i({0: 'add', 1: 'addx2', 2: 'addx4', 3: 'addx8'}[sh], CYC, reg, CYC)
    def commit(s):
        for r, sh in sorted(s.late, key=lambda k: k[0] == 'dlx'):      # dlx last: it uses T4
            if r == 'dlx': s.i('l32i', T4, CPU, O['dlx']); s.tadd(T4, 0)
            else: s.tadd(r, sh)
        s.late = []

FAR = [False]                                                   # in flash: the common parts are out of reach of J

def fetch_time(h, n):
    if n == 1: h.tadd(SL, 0)
    elif n == 2: h.tadd(SL, 1)
    elif n == 3: h.tadd(SL, 1); h.tadd(SL, 0)
    elif n == 4: h.tadd(SL, 2)

def fin(h, n, stored=False):                                    # the end: time, next instruction
    h.commit()
    fetch_time(h, n)
    assert -128 <= h.K <= 127
    h.i('addi', CYC, CYC, h.K)
    if stored and FIX: h.i('memw')
    h.i('l8ui', T0, PC, n - 1)
    h.i('addi', PC, PC, n)
    h.i('addx4', T0, T0, TAB); h.i('l32i', T0, T0, 0, mem='tab')
    h.flush()
    h.raw('bgez', CYC, '@leave'); h.raw('jx', T0)

FIX = False
def jump(h, where):                                             # to a common part
    h.flush()
    if FAR[0]: h.raw('l32r', T4, '@lit:' + where); h.raw('jx', T4)
    else: h.raw('j', where)

# ---- addresses: T1 = host address (dp) or 24-bit address ----
def dp_host(h, second=False):                                   # direct page; K: 2 bytes of program
    h.i('l8ui', T1, PC, 0); h.i('l32i', T2, CPU, O['dph'])
    h.iobail('beqz', T2)
    h.i('add', T1, T1, T2)
    h.tlate('dlx', 0); h.K += 12
def am_dp(h, w, n, xf, rmw=0): dp_host(h); h.K += 8 * n * (2 if rmw else 1); return 2

def crossing(h, base, idx, w, xf):                              # 6 clocks: always (16-bit index, write) or over the end of 256 bytes
    if w or not xf: h.K += 6
    else:
        h.i('extui', T4, base, 0, 8); h.i('add', T4, T4, idx); h.i('extui', T4, T4, 8, 1); h.i('addx2', T4, T4, T4)
        h.tlate(T4, 1)

def mapped(h, w, n, rmw=0):                                     # T1: 24-bit address -> host address; the time of the accesses
    h.i('extui', T2, T1, 13, 11); h.i('addx4', T2, T2, CPU); h.i('l32i', T2, T2, MAP, mem='map')
    if n == 2:
        h.i('l32r', T3, '@lit:0x1FFF'); h.bail('ball', T1, T3)
    if w or rmw: h.iobail('bbsi', T2, W_BIT)
    else: h.iobail('bltz', T2)
    h.i('addx8', T1, T2, T1)
    h.commit()
    h.i('extui', T2, T2, SLOW_BIT, 1)
    k = n * (2 if rmw else 1)
    h.K += 6 * k
    h.tadd(T2, {1: 1, 2: 2, 4: 3}[k])

def am_abs(h, w, n, xf, rmw=0):
    h.i('l16ui', T1, PC, 0); h.i('l32i', T3, CPU, O['db']); h.i('add', T1, T1, T3); h.K += 18
    mapped(h, w, n, rmw); return 3
def am_absi(idx):
    def f(h, w, n, xf, rmw=0):
        h.i('l16ui', T1, PC, 0); h.i('l32i', T3, CPU, O['db']); h.K += 18
        crossing(h, T1, idx, w or rmw, xf)
        h.i('add', T1, T1, T3); h.i('add', T1, T1, idx); h.bail('bbsi', T1, 24)
        mapped(h, w, n, rmw); return 3
    f.io = 'abs+'                                               # (only for stores)
    return f
def am_long(idx=None):
    def f(h, w, n, xf, rmw=0):
        h.i('l16ui', T1, PC, 0); h.i('l8ui', T3, PC, 2); h.i('slli', T3, T3, 16); h.i('add', T1, T1, T3); h.K += 24
        if idx: h.i('add', T1, T1, idx); h.bail('bbsi', T1, 24)
        mapped(h, w, n, rmw); return 4
    f.io = 'long'
    return f
def am_dpi(idx):                                                # dp,X: anywhere in bank 0
    def f(h, w, n, xf, rmw=0):
        h.i('l8ui', T1, PC, 0); h.i('l32i', T2, CPU, O['d']); h.i('add', T1, T1, idx); h.i('add', T1, T1, T2)
        h.i('extui', T1, T1, 0, 16); h.K += 12 + 6
        h.tlate('dlx', 0)
        mapped(h, w, n, rmw); return 2
    return f
def am_ind(h, w, n, xf, rmw=0):                                 # (dp)
    dp_host(h); h.i('l16ui', T1, T1, 0); h.i('l32i', T3, CPU, O['db']); h.i('add', T1, T1, T3); h.K += 16
    mapped(h, w, n); return 2
def am_indy(h, w, n, xf, rmw=0):                                # (dp),Y
    dp_host(h); h.i('l16ui', T1, T1, 0); h.i('l32i', T3, CPU, O['db']); h.K += 16
    crossing(h, T1, Y, w, xf)
    h.i('add', T1, T1, T3); h.i('add', T1, T1, Y); h.bail('bbsi', T1, 24)
    mapped(h, w, n); return 2
def am_xind(h, w, n, xf, rmw=0):                                # (dp,X): the pointer in the first 8 KB
    h.i('l8ui', T1, PC, 0); h.i('l32i', T2, CPU, O['d']); h.i('add', T1, T1, X); h.i('add', T1, T1, T2); h.i('extui', T1, T1, 0, 16)
    h.i('movi', T3, 0x1FC); h.i('extui', T2, T1, 4, 12); h.bail('bgeu', T2, T3)          # below 1FC0h
    h.i('l32i', T3, CPU, O['lowh']); h.i('add', T1, T1, T3)
    h.i('l16ui', T1, T1, 0); h.i('l32i', T3, CPU, O['db']); h.i('add', T1, T1, T3); h.K += 12 + 6 + 16
    h.tlate('dlx', 0)
    mapped(h, w, n); return 2
def am_indl(idx=None):                                          # [dp], [dp],Y
    def f(h, w, n, xf, rmw=0):
        dp_host(h); h.i('l8ui', T3, T1, 2); h.i('l16ui', T1, T1, 0); h.i('slli', T3, T3, 16); h.i('add', T1, T1, T3); h.K += 24
        if idx: h.i('add', T1, T1, idx); h.bail('bbsi', T1, 24)
        mapped(h, w, n); return 2
    return f
def sr_host(h):                                                 # sr,S: below the end of the first 8 KB
    h.i('l8ui', T1, PC, 0); h.i('l32i', T2, CPU, O['sph']); h.i('add', T1, T1, T2)
    h.i('l32i', T3, CPU, O['lowh']); h.i('sub', T2, T1, T3); h.i('extui', T2, T2, 4, 16)
    h.i('movi', T3, 0x1FF); h.bail('bgeu', T2, T3); h.K += 12 + 6                       # below 1FF0h
def am_sr(h, w, n, xf, rmw=0): sr_host(h); h.K += 8 * n; h.commit(); return 2
def am_sry(h, w, n, xf, rmw=0):
    sr_host(h); h.i('l16ui', T1, T1, 0); h.i('l32i', T3, CPU, O['db']); h.i('add', T1, T1, T3); h.i('add', T1, T1, Y); h.bail('bbsi', T1, 24)
    h.K += 16 + 6
    mapped(h, w, n); return 2

# ---- what is done with the data ----
def ld(h, r, b8):
    if not h.loaded: h.i('l8ui' if b8 else 'l16ui', r, T1, 0)
    elif r != T3: h.i('mov', r, T3)
def nz(h, r, b8): h.i('sext', NZ, r, 7 if b8 else 15)
def load(r):
    def f(h, b8): ld(h, r, b8); nz(h, r, b8)
    return f
def logic(op):
    def f(h, b8, imm=False):
        if not imm: ld(h, T3, b8)
        h.i(op, A, A, T3); nz(h, A, b8)
    return f
def op_adc(h, b8, imm=False):
    if not imm: ld(h, T3, b8)
    w = 8 if b8 else 16
    h.i('add', T1, A, T3); h.i('add', T1, T1, CF)
    h.i('xor', T4, A, T1); h.i('xor', T3, T3, T1); h.i('and', T3, T3, T4); h.i('slli', T3, T3, 32 - w); h.i('s32i', T3, CPU, O['v'])
    h.i('extui', A, T1, 0, w); h.i('extui', CF, T1, w, 1); nz(h, T1, b8)
def op_sbc(h, b8, imm=False):
    if not imm: ld(h, T3, b8)
    w = 8 if b8 else 16
    h.i('xor', T4, A, T3); h.i('sub', T1, A, T3); h.i('add', T1, T1, CF); h.i('addi', T1, T1, -1)
    h.i('xor', T3, A, T1); h.i('and', T3, T3, T4); h.i('slli', T3, T3, 32 - w); h.i('s32i', T3, CPU, O['v'])
    h.i('extui', A, T1, 0, w); h.i('srai', CF, T1, 31); h.i('addi', CF, CF, 1); nz(h, T1, b8)
def compare(r):
    def f(h, b8, imm=False):
        if not imm: ld(h, T3, b8)
        h.i('sub', T1, r, T3); h.i('srai', CF, T1, 31); h.i('addi', CF, CF, 1); nz(h, T1, b8)
    return f
def op_bit(h, b8, imm=False):
    if imm:                                                     # only Z
        h.i('and', T1, T3, A); h.i('extui', T4, NZ, 31, 1); h.i('slli', T4, T4, 31); h.i('or', NZ, T1, T4); return
    ld(h, T3, b8); w = 8 if b8 else 16
    h.i('and', T1, T3, A); h.i('extui', T4, T3, w - 1, 1); h.i('slli', T4, T4, 31); h.i('or', NZ, T1, T4)
    h.i('slli', T3, T3, 33 - w); h.i('s32i', T3, CPU, O['v'])
def store(r):
    def f(h, b8):
        s = r
        if r is None: h.i('movi', T3, 0); s = T3
        h.i('s8i' if b8 else 's16i', s, T1, 0)
    return f
def modify(op, r, h, b8, dst):                                  # r -> dst
    w = 8 if b8 else 16
    if op == 'asl': h.i('slli', T4, r, 1); h.i('extui', CF, r, w - 1, 1); h.i('extui', dst, T4, 0, w) if dst == A else h.i('mov', dst, T4)
    elif op == 'rol': h.i('slli', T4, r, 1); h.i('add', T4, T4, CF); h.i('extui', CF, r, w - 1, 1); h.i('extui', dst, T4, 0, w) if dst == A else h.i('mov', dst, T4)
    elif op == 'lsr': h.i('extui', CF, r, 0, 1); h.i('extui', dst, r, 1, 15)
    elif op == 'ror': h.i('slli', T4, CF, w - 1); h.i('extui', CF, r, 0, 1); h.i('extui', dst, r, 1, 15); h.i('add', dst, dst, T4)
    elif op == 'dec': h.i('addi', dst, r, -1); h.i('extui', dst, dst, 0, w) if dst == A else None
    elif op == 'inc': h.i('addi', dst, r, 1); h.i('extui', dst, dst, 0, w) if dst == A else None
    nz(h, dst, b8)
def op_rmw(op):
    def f(h, b8):
        ld(h, T3, b8); h.K += 6
        if op in ('tsb', 'trb'):
            h.i('and', T2, T3, A); h.i('extui', T4, NZ, 31, 1); h.i('slli', T4, T4, 31); h.i('or', NZ, T2, T4)
            h.i('or', T3, T3, A) if op == 'tsb' else h.i('xor', T3, T3, T2)
        else: modify(op, T3, h, b8, T3)
        h.i('s8i' if b8 else 's16i', T3, T1, 0)
    return f

# ---- the end of a load or store that goes to I/O (or to memory that cannot be written): T1 = 24-bit address, nothing is done yet ----
IO = {am_abs: 3, 'abs+': 3, 'long': 4, am_dp: 2}                           # addressing mode -> bytes of the instruction
def io_len(am): return IO.get(am, IO.get(getattr(am, 'io', None)))
def io_begin(h, am, n):
    g = h.stub = H(h.name + '_i')
    if am is am_dp:                                             # D is outside of the first 8 KB
        g.i('l8ui', T1, PC, 0); g.i('l32i', T2, CPU, O['d']); g.i('add', T1, T1, T2); g.i('extui', T1, T1, 0, 16); g.i('l32i', T3, CPU, O['dlx']); g.i('add', CYC, CYC, T3)
    if getattr(am, 'io', None) == 'abs+': g.i('addi', CYC, CYC, 6)
    g.i('movi', T2, n)
    return g
def io_load(h, am, f, b8):
    g = io_begin(h, am, io_len(am))
    g.raw('call0', '@com:io_r8' if b8 else '@com:io_r16')
    g.loaded = True; f(g, b8)
    g.raw('j', '@com:io_fin')
def io_store(h, am, reg, b8):
    g = io_begin(h, am, io_len(am))
    if reg is None: g.i('movi', T3, 0)
    else: g.i('mov', T3, reg)
    g.raw('j', '@com:io_w8' if b8 else '@com:io_w16')

handlers = {}                                                   # name -> H
table = [[None] * 256 for _ in range(4)]                        # mode (bit 0 X, bit 1 M) x opcode

def put(op, dep, make):                                         # dep: '' 'm' 'x' 'mx': what the handler depends on
    for mode in range(4):
        xf, mf = mode & 1, mode >> 1
        name = 'x%02X' % op + (('m%d' % mf) if 'm' in dep else '') + (('x%d' % xf) if 'x' in dep else '')
        if name not in handlers:
            h = H(name); make(h, mf, xf); h.flush(); handlers[name] = h
        table[mode][op] = name

# ---- the regular part ----
OPS = ['ora', 'and', 'eor', 'adc', 'sta', 'lda', 'cmp', 'sbc']
F = {'ora': logic('or'), 'and': logic('and'), 'eor': logic('xor'), 'adc': op_adc, 'sta': store(A), 'lda': load(A), 'cmp': compare(A), 'sbc': op_sbc}
AM = {0x01: (am_xind, ''), 0x03: (am_sr, ''), 0x05: (am_dp, ''), 0x07: (am_indl(), ''), 0x0D: (am_abs, ''), 0x0F: (am_long(), ''), 0x11: (am_indy, 'x'),
      0x12: (am_ind, ''), 0x13: (am_sry, ''), 0x15: (am_dpi(X), ''), 0x17: (am_indl(Y), ''), 0x19: (am_absi(Y), 'x'), 0x1D: (am_absi(X), 'x'), 0x1F: (am_long(X), '')}

def build():
    for g, name in enumerate(OPS):
        f = F[name]
        for c, (am, d) in AM.items():
            w = name == 'sta'
            def make(h, m, x, am=am, f=f, w=w, name=name):
                h.io = io_len(am) and (w or (name in ('lda', 'cmp', 'and', 'ora') and getattr(am, 'io', None) != 'abs+'))
                n = am(h, w, 1 if m else 2, x); h.commit(); f(h, m); fin(h, n, w)
                if h.io and w: io_store(h, am, A, m)
                elif h.io: io_load(h, am, f, m)
            put(g << 5 | c, 'm' + ('' if w else d), make)
        if name != 'sta':
            def make(h, m, x, f=f, name=name):
                h.i('l8ui' if m else 'l16ui', A if name == 'lda' else T3, PC, 0)
                if name == 'lda': nz(h, A, m)
                else: f(h, m, True)
                h.K += 12 if m else 18; fin(h, 2 if m else 3)
            put(g << 5 | 0x09, 'm', make)
    # read-modify-write
    for op, name in ((0x06, 'asl'), (0x26, 'rol'), (0x46, 'lsr'), (0x66, 'ror'), (0xC6, 'dec'), (0xE6, 'inc')):
        for c, am in ((0, am_dp), (8, am_abs), (0x10, am_dpi(X)), (0x18, am_absi(X))):
            def make(h, m, x, am=am, name=name): n = am(h, 1, 1 if m else 2, x, 1); h.commit(); op_rmw(name)(h, m); fin(h, n, True)
            put(op + c, 'm', make)
    for op, am, name in ((0x04, am_dp, 'tsb'), (0x0C, am_abs, 'tsb'), (0x14, am_dp, 'trb'), (0x1C, am_abs, 'trb')):
        def make(h, m, x, am=am, name=name): n = am(h, 1, 1 if m else 2, x, 1); h.commit(); op_rmw(name)(h, m); fin(h, n, True)
        put(op, 'm', make)
    for op, name in ((0x0A, 'asl'), (0x2A, 'rol'), (0x4A, 'lsr'), (0x6A, 'ror'), (0x3A, 'dec'), (0x1A, 'inc')):
        def make(h, m, x, name=name): modify(name, A, h, m, A); h.K += 12; fin(h, 1)
        put(op, 'm', make)
    # BIT, STZ
    for op, am, d in ((0x24, am_dp, 'm'), (0x2C, am_abs, 'm'), (0x34, am_dpi(X), 'm'), (0x3C, am_absi(X), 'mx')):
        def make(h, m, x, am=am):
            h.io = am is am_abs
            n = am(h, 0, 1 if m else 2, x); h.commit(); op_bit(h, m); fin(h, n)
            if h.io: io_load(h, am, op_bit, m)
        put(op, d, make)
    def make(h, m, x): h.i('l8ui' if m else 'l16ui', T3, PC, 0); op_bit(h, m, True); h.K += 12 if m else 18; fin(h, 2 if m else 3)
    put(0x89, 'm', make)
    for op, am in ((0x64, am_dp), (0x74, am_dpi(X)), (0x9C, am_abs), (0x9E, am_absi(X))):
        def make(h, m, x, am=am):
            h.io = io_len(am)
            n = am(h, 1, 1 if m else 2, x); h.commit(); store(None)(h, m); fin(h, n, True)
            if h.io: io_store(h, am, None, m)
        put(op, 'm', make)
    # X and Y
    for op, am, f, w, d in ((0xA4, am_dp, load(Y), 0, 'x'), (0xAC, am_abs, load(Y), 0, 'x'), (0xB4, am_dpi(X), load(Y), 0, 'x'), (0xBC, am_absi(X), load(Y), 0, 'x'),
                            (0xA6, am_dp, load(X), 0, 'x'), (0xAE, am_abs, load(X), 0, 'x'), (0xB6, am_dpi(Y), load(X), 0, 'x'), (0xBE, am_absi(Y), load(X), 0, 'x'),
                            (0x84, am_dp, store(Y), 1, 'x'), (0x8C, am_abs, store(Y), 1, 'x'), (0x94, am_dpi(X), store(Y), 1, 'x'),
                            (0x86, am_dp, store(X), 1, 'x'), (0x8E, am_abs, store(X), 1, 'x'), (0x96, am_dpi(Y), store(X), 1, 'x'),
                            (0xC4, am_dp, compare(Y), 0, 'x'), (0xCC, am_abs, compare(Y), 0, 'x'), (0xE4, am_dp, compare(X), 0, 'x'), (0xEC, am_abs, compare(X), 0, 'x')):
        def make(h, m, x, am=am, f=f, w=w, reg=X if op & 2 else Y):
            h.io = am in (am_abs, am_dp) and (w or am is am_abs)
            n = am(h, w, 1 if x else 2, x); h.commit(); f(h, x); fin(h, n, w)
            if h.io and w: io_store(h, am, reg, x)
            elif h.io: io_load(h, am, f, x)
        put(op, d, make)
    for op, r in ((0xA0, Y), (0xA2, X)):
        def make(h, m, x, r=r): h.i('l8ui' if x else 'l16ui', r, PC, 0); nz(h, r, x); h.K += 12 if x else 18; fin(h, 2 if x else 3)
        put(op, 'x', make)
    for op, r in ((0xC0, Y), (0xE0, X)):
        def make(h, m, x, r=r): h.i('l8ui' if x else 'l16ui', T3, PC, 0); compare(r)(h, x, True); h.K += 12 if x else 18; fin(h, 2 if x else 3)
        put(op, 'x', make)
    for op, r, k in ((0xE8, X, 1), (0xC8, Y, 1), (0xCA, X, -1), (0x88, Y, -1)):
        def make(h, m, x, r=r, k=k): h.i('addi', r, r, k); h.i('extui', r, r, 0, 8 if x else 16); nz(h, r, x); h.K += 12; fin(h, 1)
        put(op, 'x', make)
    # transfers
    for op, r in ((0xAA, X), (0xA8, Y)):
        def make(h, m, x, r=r):
            if x: h.i('extui', r, A, 0, 8)
            elif m: h.i('l32i', T3, CPU, O['b']); h.i('slli', T3, T3, 8); h.i('or', r, T3, A)
            else: h.i('mov', r, A)
            nz(h, r, x); h.K += 12; fin(h, 1)
        put(op, 'mx', make)
    for op, r in ((0x8A, X), (0x98, Y)):
        def make(h, m, x, r=r):
            if m: h.i('extui', A, r, 0, 8)
            else: h.i('mov', A, r)
            nz(h, A, m); h.K += 12; fin(h, 1)
        put(op, 'm', make)
    for op, d, s in ((0x9B, Y, X), (0xBB, X, Y)):
        def make(h, m, x, d=d, s=s): h.i('mov', d, s); nz(h, d, x); h.K += 12; fin(h, 1)
        put(op, 'x', make)
    def make(h, m, x):                                          # TSX
        h.i('l32i', T3, CPU, O['sph']); h.i('l32i', T2, CPU, O['lowh']); h.i('sub', X, T3, T2)
        if x: h.i('extui', X, X, 0, 8)
        nz(h, X, x); h.K += 12; fin(h, 1)
    put(0xBA, 'x', make)
    def make(h, m, x):                                          # TXS
        h.i('extui', T3, X, 8, 8); h.bail('beqz', T3); h.bail('bgeui', T3, 32)
        h.i('l32i', T2, CPU, O['lowh']); h.i('add', T2, T2, X); h.i('s32i', T2, CPU, O['sph']); h.K += 12; fin(h, 1)
    put(0x9A, '', make)
    def full(h, m, r):                                          # r = A with B
        if m: h.i('l32i', T3, CPU, O['b']); h.i('slli', T3, T3, 8); h.i('or', r, T3, A)
        else: h.i('mov', r, A)
    def make(h, m, x):                                          # TCS
        full(h, m, T1)
        h.i('extui', T3, T1, 8, 8); h.bail('beqz', T3); h.bail('bgeui', T3, 32)
        h.i('l32i', T2, CPU, O['lowh']); h.i('add', T2, T2, T1); h.i('s32i', T2, CPU, O['sph']); h.K += 12; fin(h, 1)
    put(0x1B, 'm', make)
    def toA(h, m, r):                                           # 16 bits to A (and B)
        if m: h.i('extui', T2, r, 8, 8); h.i('s32i', T2, CPU, O['b']); h.i('extui', A, r, 0, 8)
        else: h.i('mov', A, r)
        h.i('sext', NZ, r, 15)
    def make(h, m, x): h.i('l32i', T3, CPU, O['sph']); h.i('l32i', T2, CPU, O['lowh']); h.i('sub', T1, T3, T2); toA(h, m, T1); h.K += 12; fin(h, 1)      # TSC
    put(0x3B, 'm', make)
    def make(h, m, x): h.i('l32i', T1, CPU, O['d']); toA(h, m, T1); h.K += 12; fin(h, 1)        # TDC
    put(0x7B, 'm', make)
    def setd(h):                                                # D = T1
        h.i('s32i', T1, CPU, O['d']); h.i('sext', NZ, T1, 15)
        h.i('l32i', T2, CPU, O['lowh']); h.i('add', T2, T2, T1); h.i('l32r', T3, '@lit:0x1F01')
        h.i('sub', T3, T1, T3); h.i('movi', T4, 0); h.i('movgez', T2, T4, T3); h.i('s32i', T2, CPU, O['dph'])
        h.i('extui', T3, T1, 0, 8); h.i('movi', T2, 6); h.i('moveqz', T2, T4, T3); h.i('s32i', T2, CPU, O['dlx'])
    def make(h, m, x): full(h, m, T1); setd(h); h.K += 12; fin(h, 1)                            # TCD
    put(0x5B, 'm', make)
    def make(h, m, x):                                          # XBA
        if m: h.i('l32i', T1, CPU, O['b']); h.i('s32i', A, CPU, O['b']); h.i('mov', A, T1)
        else: h.i('extui', T1, A, 8, 8); h.i('slli', T2, A, 8); h.i('add', T1, T1, T2); h.i('extui', A, T1, 0, 16)
        h.i('sext', NZ, T1, 7); h.K += 18; fin(h, 1)
    put(0xEB, 'm', make)
    # flags
    def make(h, m, x): h.i('movi', CF, 0); h.K += 12; fin(h, 1)
    put(0x18, '', make)
    def make(h, m, x): h.i('movi', CF, 1); h.K += 12; fin(h, 1)
    put(0x38, '', make)
    def make(h, m, x): h.i('movi', T1, 0); h.i('s32i', T1, CPU, O['v']); h.K += 12; fin(h, 1)
    put(0xB8, '', make)
    def make(h, m, x): h.i('movi', T1, 4); h.i('s32i', T1, CPU, O['p']); h.K += 12; fin(h, 1)
    put(0x78, '', make)
    def make(h, m, x): h.i('l32i', T1, CPU, O['irq']); h.bail('bnez', T1); h.i('movi', T1, 0); h.i('s32i', T1, CPU, O['p']); h.K += 12; fin(h, 1)
    put(0x58, '', make)
    def make(h, m, x): h.K += 12; fin(h, 1)
    put(0xEA, '', make); put(0xD8, '', make)
    # the stack
    def push(h, r, n):                                          # n bytes of r
        h.i('l32i', T2, CPU, O['sph'])
        if n == 1: h.i('s8i', r, T2, 0)
        else: h.i('addi', T3, T2, -1); h.i('s16i', r, T3, 0)
        h.i('addi', T2, T2, -n); h.i('s32i', T2, CPU, O['sph'])
    def pull(h, r, n):
        h.i('l32i', T2, CPU, O['sph'])
        if n == 1: h.i('l8ui', r, T2, 1)
        else: h.i('addi', T3, T2, 1); h.i('l16ui', r, T3, 0)
        h.i('addi', T2, T2, n); h.i('s32i', T2, CPU, O['sph'])
    for op, r, d in ((0x48, A, 'm'), (0xDA, X, 'x'), (0x5A, Y, 'x')):
        def make(h, m, x, r=r, d=d): b = m if d == 'm' else x; push(h, r, 1 if b else 2); h.K += 12 + (8 if b else 16); fin(h, 1, True)
        put(op, d, make)
    for op, r, d in ((0x68, A, 'm'), (0xFA, X, 'x'), (0x7A, Y, 'x')):
        def make(h, m, x, r=r, d=d): b = m if d == 'm' else x; pull(h, r, 1 if b else 2); nz(h, r, b); h.K += 18 + (8 if b else 16); fin(h, 1)
        put(op, d, make)
    for op, o in ((0x8B, 'db'), (0x4B, 'pb')):
        def make(h, m, x, o=o): h.i('l32i', T1, CPU, O[o]); h.i('extui', T1, T1, 16, 8); push(h, T1, 1); h.K += 20; fin(h, 1, True)
        put(op, '', make)
    def make(h, m, x): pull(h, T1, 1); h.i('sext', NZ, T1, 7); h.i('slli', T1, T1, 16); h.i('s32i', T1, CPU, O['db']); h.K += 26; fin(h, 1)
    put(0xAB, '', make)
    def make(h, m, x): h.i('l32i', T1, CPU, O['d']); push(h, T1, 2); h.K += 28; fin(h, 1, True)
    put(0x0B, '', make)
    def make(h, m, x): pull(h, T1, 2); setd(h); h.K += 34; fin(h, 1)
    put(0x2B, '', make)
    def make(h, m, x): h.i('l16ui', T1, PC, 0); push(h, T1, 2); h.K += 34; fin(h, 3, True)
    put(0xF4, '', make)
    def make(h, m, x): dp_host(h); h.commit(); h.i('l16ui', T1, T1, 0); push(h, T1, 2); h.K += 32; fin(h, 2, True)
    put(0xD4, '', make)
    def make(h, m, x): h.i('l16ui', T1, PC, 0); h.i('l32i', T2, CPU, O['pcb']); h.i('sub', T3, PC, T2); h.i('addi', T3, T3, 3); h.i('add', T1, T1, T3); push(h, T1, 2); h.K += 40; fin(h, 3, True)
    put(0x62, '', make)
    def make(h, m, x):                                          # PHP
        h.i('movi', T1, m << 5 | x << 4); h.i('add', T1, T1, CF)
        h.i('extui', T2, NZ, 31, 1); h.i('slli', T2, T2, 7); h.i('add', T1, T1, T2)
        h.i('l32i', T3, CPU, O['p']); h.i('add', T1, T1, T3)
        h.i('l32i', T3, CPU, O['v']); h.i('extui', T3, T3, 31, 1); h.i('slli', T3, T3, 6); h.i('add', T1, T1, T3)
        h.i('slli', T2, NZ, 1); h.i('movi', T3, 2); h.i('movi', T4, 0); h.i('movnez', T3, T4, T2); h.i('add', T1, T1, T3)
        push(h, T1, 1); h.K += 20; fin(h, 1, True)
    put(0x08, 'mx', make)
    def flags(h, m, x):                                         # P from T1 (D = 0, checked): all but the table, A, X and Y
        h.i('extui', CF, T1, 0, 1)
        h.i('extui', T2, T1, 7, 1); h.i('slli', T2, T2, 31); h.i('extui', T3, T1, 1, 1); h.i('addi', T3, T3, -1); h.i('extui', T3, T3, 1, 16); h.i('or', NZ, T2, T3)
        h.i('slli', T2, T1, 25); h.i('s32i', T2, CPU, O['v'])
        h.i('movi', T3, 4); h.i('and', T3, T3, T1); h.i('s32i', T3, CPU, O['p'])
    def widths(h, m, x):                                        # M and X from T1
        h.i('extui', T2, T1, 4, 2); h.i('slli', T2, T2, 10); h.i('l32r', TAB, '@lit:sn_cpux_tab'); h.i('add', TAB, TAB, T2)
        if not x:
            l = h.new(); h.raw('bbci', T1, 4, l); h.i('extui', X, X, 0, 8); h.i('extui', Y, Y, 0, 8); h.lab(l)
        l = h.new()
        if not m: h.raw('bbci', T1, 5, l); h.i('extui', T2, A, 8, 8); h.i('s32i', T2, CPU, O['b']); h.i('extui', A, A, 0, 8); h.lab(l)
        else: h.raw('bbsi', T1, 5, l); h.i('l32i', T2, CPU, O['b']); h.i('slli', T2, T2, 8); h.i('or', A, A, T2); h.lab(l)
    def make(h, m, x):                                          # PLP
        h.i('l32i', T2, CPU, O['sph']); h.i('l8ui', T1, T2, 1); h.i('l32i', T3, CPU, O['irq']); h.bail('bbsi', T1, 3); h.bail('bnez', T3)
        h.i('addi', T2, T2, 1); h.i('s32i', T2, CPU, O['sph'])
        flags(h, m, x); widths(h, m, x); h.K += 26; fin(h, 1)
    put(0x28, 'mx', make)
    def make(h, m, x):                                          # RTI
        h.i('l32i', T2, CPU, O['sph']); h.i('l8ui', T1, T2, 1); h.i('l32i', T3, CPU, O['irq']); h.bail('bbsi', T1, 3); h.bail('bnez', T3)
        flags(h, m, x); widths(h, m, x)
        h.i('l32i', T2, CPU, O['sph']); h.i('l16ui', T1, T2, 2); h.i('l8ui', T3, T2, 4); h.i('addi', T2, T2, 4); h.i('s32i', T2, CPU, O['sph'])
        h.i('slli', T3, T3, 16); h.i('s32i', T3, CPU, O['pb']); h.i('add', T1, T1, T3)
        h.i('add', CYC, CYC, SL); h.i('addi', CYC, CYC, 50); jump(h, 'go16')
    put(0x40, 'mx', make)
    def make(h, m, x):                                          # SEP
        h.i('l8ui', T1, PC, 0); h.i('movi', T2, 0xCF); h.bail('bany', T1, T2)
        if not x:
            l = h.new(); h.raw('bbci', T1, 4, l); h.i('extui', X, X, 0, 8); h.i('extui', Y, Y, 0, 8); h.i('addmi', TAB, TAB, 0x400); h.lab(l)
        if not m:
            l = h.new(); h.raw('bbci', T1, 5, l); h.i('extui', T2, A, 8, 8); h.i('s32i', T2, CPU, O['b']); h.i('extui', A, A, 0, 8); h.i('addmi', TAB, TAB, 0x800); h.lab(l)
        h.K += 18; fin(h, 2)
    put(0xE2, 'mx', make)
    def make(h, m, x):                                          # REP
        h.i('l8ui', T1, PC, 0); h.i('movi', T2, 0xCF); h.bail('bany', T1, T2)
        if x: l = h.new(); h.raw('bbci', T1, 4, l); h.i('addmi', TAB, TAB, -0x400); h.lab(l)
        if m:
            l = h.new(); h.raw('bbci', T1, 5, l); h.i('l32i', T2, CPU, O['b']); h.i('slli', T2, T2, 8); h.i('or', A, A, T2); h.i('addmi', TAB, TAB, -0x800); h.lab(l)
        h.K += 18; fin(h, 2)
    put(0xC2, 'mx', make)
    # branches
    def branch(test):                                           # test(h) -> (op, args): true = not taken
        def make(h, m, x):
            nt = h.name + '_n'
            if test:
                t = test(h, False); h.i('l8ui', T0, PC, 1); h.flush(); h.raw(t[0], *t[1:], nt)
            h.i('l8ui', T3, PC, 0); h.i('l32i', T2, CPU, O['pcb']); h.tadd(SL, 1); h.i('addi', CYC, CYC, 18)
            h.i('sext', T3, T3, 7); h.i('add', T1, PC, T3); h.i('l8ui', T0, T1, 1, mem='prog'); h.i('addi', PC, T1, 2)
            h.i('sub', T2, PC, T2); h.i('extui', T2, T2, 8, 5); h.i('addi', T2, T2, 1)
            h.i('addi', T3, T3, 13); h.i('addx4', T1, T0, TAB); h.i('l32i', T1, T1, 0, mem='tab')
            h.flush(); h.raw('bbsi', T2, 5, '@wchk'); h.raw('bltui', T3, 12, '@back')
            h.raw('bgez', CYC, '@leave'); h.raw('jx', T1)
            if test:
                h.lab(nt); h.i('addi', PC, PC, 2); h.i('addx4', T0, T0, TAB); h.i('l32i', T0, T0, 0, mem='tab'); h.tadd(SL, 1); h.i('addi', CYC, CYC, 12)
                h.flush(); h.raw('bgez', CYC, '@leave'); h.raw('jx', T0)
        return make
    def t_z(inv):
        def f(h, _): h.i('slli', T1, NZ, 1); return ('bnez' if not inv else 'beqz', T1)
        return f
    put(0xF0, '', branch(t_z(False))); put(0xD0, '', branch(t_z(True)))
    put(0x10, '', branch(lambda h, _: ('bltz', NZ))); put(0x30, '', branch(lambda h, _: ('bgez', NZ)))
    put(0x90, '', branch(lambda h, _: ('bnez', CF))); put(0xB0, '', branch(lambda h, _: ('beqz', CF)))
    def t_v(op):
        def f(h, _): h.i('l32i', T1, CPU, O['v']); return (op, T1)
        return f
    put(0x50, '', branch(t_v('bltz'))); put(0x70, '', branch(t_v('bgez')))
    put(0x80, '', branch(None))
    # jumps: T1 = 24-bit target -> go16
    def make(h, m, x): h.i('l16ui', T1, PC, 0); h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); fetch_time(h, 3); h.i('addi', CYC, CYC, 18); jump(h, 'go16')
    put(0x4C, '', make)
    def make(h, m, x):                                          # JML
        h.i('l16ui', T1, PC, 0); h.i('l8ui', T2, PC, 2); h.i('slli', T2, T2, 16); h.i('s32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); fetch_time(h, 4); h.i('addi', CYC, CYC, 24); jump(h, 'go16')
    put(0x5C, '', make)
    def make(h, m, x):                                          # BRL
        h.i('l16ui', T1, PC, 0); h.i('l32i', T2, CPU, O['pcb']); h.i('sub', T2, PC, T2); h.i('addi', T2, T2, 3); h.i('add', T1, T1, T2); h.i('extui', T1, T1, 0, 16)
        h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); fetch_time(h, 3); h.i('addi', CYC, CYC, 24); jump(h, 'go16')
    put(0x82, '', make)
    def make(h, m, x):                                          # JSR
        h.i('l16ui', T1, PC, 0); h.i('l32i', T2, CPU, O['pcb']); h.i('addi', T4, PC, 2); h.i('sub', T4, T4, T2)
        push(h, T4, 2)
        h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); fetch_time(h, 3); h.i('addi', CYC, CYC, 40); jump(h, 'go16')
    put(0x20, '', make)
    def make(h, m, x):                                          # JSL
        h.i('l16ui', T1, PC, 0); h.i('l32i', T2, CPU, O['pcb']); h.i('addi', T4, PC, 3); h.i('sub', T4, T4, T2)
        h.i('l32i', T2, CPU, O['sph']); h.i('l32i', T3, CPU, O['pb']); h.i('extui', T3, T3, 16, 8); h.i('s8i', T3, T2, 0)
        h.i('addi', T3, T2, -2); h.i('s16i', T4, T3, 0); h.i('addi', T2, T2, -3); h.i('s32i', T2, CPU, O['sph'])
        h.i('l8ui', T2, PC, 2); h.i('slli', T2, T2, 16); h.i('s32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); fetch_time(h, 4); h.i('addi', CYC, CYC, 54); jump(h, 'go16')
    put(0x22, '', make)
    def make(h, m, x):                                          # RTS
        pull(h, T1, 2); h.i('addi', T1, T1, 1); h.i('extui', T1, T1, 0, 16); h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2)
        fetch_time(h, 1); h.i('addi', CYC, CYC, 40); jump(h, 'go16')
    put(0x60, '', make)
    def make(h, m, x):                                          # RTL
        h.i('l32i', T2, CPU, O['sph']); h.i('addi', T3, T2, 1); h.i('l16ui', T1, T3, 0); h.i('l8ui', T3, T2, 3); h.i('addi', T2, T2, 3); h.i('s32i', T2, CPU, O['sph'])
        h.i('addi', T1, T1, 1); h.i('extui', T1, T1, 0, 16); h.i('slli', T3, T3, 16); h.i('s32i', T3, CPU, O['pb']); h.i('add', T1, T1, T3)
        fetch_time(h, 1); h.i('addi', CYC, CYC, 42); jump(h, 'go16')
    put(0x6B, '', make)
    def target(h, call):                                        # T1 = 24-bit address of the pointer -> T1 = target in the program bank
        mapped(h, 0, 2); h.i('l16ui', T1, T1, 0); h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2)
        fetch_time(h, 3); h.i('addi', CYC, CYC, h.K); jump(h, 'go16')
    def make(h, m, x):                                          # JMP (abs,X)
        h.i('l16ui', T1, PC, 0); h.i('add', T1, T1, X); h.i('extui', T1, T1, 0, 16); h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); h.K = 24; target(h, 0)
    put(0x7C, '', make)
    def make(h, m, x): h.i('l16ui', T1, PC, 0); h.K = 18; target(h, 0)                          # JMP (abs)
    put(0x6C, '', make)
    def make(h, m, x):                                          # JSR (abs,X)
        h.i('l16ui', T1, PC, 0); h.i('add', T1, T1, X); h.i('extui', T1, T1, 0, 16); h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); h.K = 24 + 16
        mapped(h, 0, 2)
        h.i('l32i', T2, CPU, O['pcb']); h.i('addi', T4, PC, 2); h.i('sub', T4, T4, T2); push(h, T4, 2); h.i('l16ui', T1, T1, 0)
        h.i('l32i', T2, CPU, O['pb']); h.i('add', T1, T1, T2); fetch_time(h, 3); h.i('addi', CYC, CYC, h.K); jump(h, 'go16')
    put(0xFC, '', make)
    # MVN / MVP with 16-bit A, X, Y: byte after byte while there is time and the pages stay the same
    for op, step in ((0x54, 1), (0x44, -1)):
        def make(h, m, x, step=step):
            h.i('l8ui', T1, PC, 0); h.i('l8ui', T2, PC, 1); h.i('slli', T1, T1, 16); h.i('slli', T2, T2, 16); h.i('or', T4, T1, Y); h.i('or', T3, T2, X)
            h.i('extui', T0, T4, 13, 11); h.i('addx4', T0, T0, CPU); h.i('l32i', T0, T0, MAP, mem='map')
            h.i('extui', T2, T3, 13, 11); h.i('addx4', T2, T2, CPU); h.i('l32i', T2, T2, MAP, mem='map')
            h.bail('bbsi', T0, W_BIT); h.bail('bltz', T2)
            h.i('s32i', T1, CPU, O['db'])
            h.i('addx8', T4, T0, T4); h.i('addx8', T3, T2, T3)          # T4 = to, T3 = from
            h.i('extui', T0, T0, SLOW_BIT, 1); h.i('extui', T2, T2, SLOW_BIT, 1); h.i('add', T0, T0, T2); h.i('slli', T0, T0, 1)
            h.i('addi', T0, T0, 42); h.i('addx2', T0, SL, T0); h.i('add', T0, T0, SL)               # T0 = clocks of a byte
            l, d, e = h.new(), h.new(), h.new()
            h.lab(l)
            h.raw('l8ui', T1, T3, 0); h.raw('addi', X, X, step); h.raw('addi', Y, Y, step); h.raw('s8i', T1, T4, 0)
            if FIX: h.raw('memw')
            h.raw('add', CYC, CYC, T0); h.raw('extui', X, X, 0, 16); h.raw('extui', Y, Y, 0, 16)
            h.raw('addi', T3, T3, step); h.raw('addi', T4, T4, step)
            h.raw('addi', A, A, -1); h.raw('bltz', A, d); h.raw('bgez', CYC, '@leave')
            if step == 1: h.raw('extui', T1, X, 0, 13); h.raw('extui', T2, Y, 0, 13); h.raw('beqz', T1, e); h.raw('bnez', T2, l)
            else: h.raw('addi', T1, X, 1); h.raw('addi', T2, Y, 1); h.raw('extui', T1, T1, 0, 13); h.raw('extui', T2, T2, 0, 13); h.raw('beqz', T1, e); h.raw('bnez', T2, l)
            h.raw('j', e)
            h.lab(d); h.raw('extui', A, A, 0, 16); h.raw('addi', PC, PC, 3)
            h.lab(e); h.raw('addi', T1, PC, -1); h.raw('l8ui', T0, T1, 0, mem='prog'); h.raw('addx4', T0, T0, TAB); h.raw('l32i', T0, T0, 0, mem='tab'); h.raw('bgez', CYC, '@leave'); h.raw('jx', T0)
        put(op, '', make)
        for k in (1, 2, 3): table[k][op] = None                 # 8-bit registers: the plain core

COMMON = r'''
/* ---- out: a2 = 0 (the time is over), 1 (the plain core has to do this instruction), 2 (look at this loop), 3 (go on with the plain core),
   4 (an I/O register wants the attention of sn_cpu_events) ---- */
plain:	movi.n	a12, 1
	j	store
leave:	movi.n	a12, 0
store:	s32i.n	a2, a11, %(cyc)d
	s32i	a3, a11, %(pch)d
	s32i.n	a4, a11, %(a)d
	s32i.n	a5, a11, %(x)d
	s32i.n	a6, a11, %(y)d
	s32i	a7, a11, %(nz)d
	s32i	a8, a11, %(cf)d
	s32i	a9, a11, %(slow)d
	s32i	a10, a11, %(tab)d
	l32i.n	a0, a1, 0
	mov.n	a2, a12
	retw.n

/* ---- in ---- */
	.align	4
	.global	sn_cpux_run
	.type	sn_cpux_run, @function
sn_cpux_run:
	entry	a1, 48
	l32r	a11, .Lcore
	s32i.n	a0, a1, 0
	movi.n	a14, 15
	l32i	a3, a11, %(pch)d
	l32i	a10, a11, %(tab)d
	l32i	a15, a11, %(ln)d
	addi.n	a12, a3, -1
	l32i.n	a2, a11, %(cyc)d
	l8ui	a12, a12, 0
	min	a15, a15, a14              /* a wait loop: what it was before this stretch does not count */
	s32i	a15, a11, %(ln)d
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	l32i.n	a4, a11, %(a)d
	l32i.n	a5, a11, %(x)d
	l32i.n	a6, a11, %(y)d
	l32i	a7, a11, %(nz)d
	l32i	a8, a11, %(cf)d
	l32i	a9, a11, %(slow)d
	jx	a12

/* ---- loads and stores that are not plain memory: a13 = address, a14 = bytes of the instruction, a15 = data. The time of the program first ---- */
	.macro	IOIN
	slli	a12, a14, 3
	addx2	a10, a14, a14
	s32i.n	a8, a1, 4
	s32i.n	a9, a1, 8
	add.n	a10, a10, a10
	moveqz	a12, a10, a9               /* 6 or 8 clocks for a byte */
	s32i	a14, a11, %(resv)d
	add.n	a2, a2, a12
	s32i.n	a2, a11, %(cyc)d
	.endm
	.macro	IOOUT
	l32r	a11, .Lcore
	l32i.n	a8, a1, 4
	l32i.n	a9, a1, 8
	l32i	a10, a11, %(tab)d
	l32i.n	a2, a11, %(cyc)d
	l32i	a14, a11, %(resv)d
	.endm
	.align	4
io_r8:	s32i	a10, a11, %(tab)d
	IOIN
	mov.n	a10, a13
	call8	sn_io_read
	extui	a15, a10, 0, 8
	IOOUT
	ret.n
	.align	4
io_r16:	s32i	a10, a11, %(tab)d
	IOIN
	s32i	a13, a11, %(resv)d + 4
	mov.n	a10, a13
	call8	sn_io_read
	l32r	a11, .Lcore
	extui	a2, a10, 0, 8              /* (a2 is free: the time is in memory) */
	l32i	a10, a11, %(resv)d + 4
	addi.n	a10, a10, 1
	call8	sn_io_read
	extui	a15, a10, 0, 8
	slli	a15, a15, 8
	or	a15, a15, a2
	IOOUT
	ret.n
	.align	4
io_w8:	s32i	a10, a11, %(tab)d
	IOIN
	mov.n	a10, a13
	extui	a11, a15, 0, 8
	call8	sn_io_write
	j	1f
	.align	4
io_w16:	s32i	a10, a11, %(tab)d
	IOIN
	s32i	a13, a11, %(resv)d + 4
	mov.n	a2, a15
	mov.n	a10, a13
	extui	a11, a15, 0, 8
	call8	sn_io_write
	l32r	a11, .Lcore
	l32i	a10, a11, %(resv)d + 4
	extui	a11, a2, 8, 8
	addi.n	a10, a10, 1
	call8	sn_io_write
1:	IOOUT
	l32i	a15, a11, %(stop)d         /* DMA, an interrupt */
	beqz.n	a15, io_fin
	add.n	a3, a3, a14
	movi.n	a12, 4
	j	store
io_fin:	add.n	a3, a3, a14                /* the next instruction */
	addi.n	a12, a3, -1
	l8ui	a12, a12, 0
	bgez	a2, 1f
	addx4	a12, a12, a10
	l32i.n	a12, a12, 0
	jx	a12
1:	j	leave

/* ---- a jump: a13 = the 24-bit target ---- */
	.align	4
go16:	extui	a14, a13, 13, 11
	addx4	a14, a14, a11
	l32i	a14, a14, %(map)d
	extui	a15, a13, 0, 16
	extui	a9, a13, 8, 5
	addx8	a3, a14, a13               /* the host address */
	bltz	a14, nomem
	l8ui	a12, a3, 0
	addi.n	a3, a3, 1
	sub	a15, a3, a15
	s32i.n	a15, a11, %(pcb)d
	addi.n	a15, a9, 1
	extui	a9, a14, 29, 1
	addx4	a13, a12, a10
	l32i.n	a13, a13, 0
	add.n	a9, a9, a9
	bbsi	a15, 5, wchk
	bgez	a2, 1f
	jx	a13
1:	j	leave
nomem:	movi.n	a14, 0                     /* the target is no memory: only the plain core can do this */
	s32i.n	a14, a11, %(pcb)d
	mov.n	a3, a15
	movi.n	a9, 0
slow:	movi.n	a12, 3
	j	store

/* ---- the program counter is in the last 256 bytes of a page of 8 KB: does the memory go on behind it? a13 = the next handler ---- */
wchk:	l32i.n	a14, a11, %(pcb)d
	sub	a14, a3, a14
	extui	a15, a14, 13, 3
	beqi	a15, 7, 2f
	l32i.n	a15, a11, %(pb)d
	add.n	a14, a14, a15
	extui	a14, a14, 13, 11
	addx4	a14, a14, a11
	l32i	a15, a14, %(map)d
	l32i	a14, a14, %(map)d + 4
	bne	a15, a14, slow
2:	bgez	a2, 1b
	jx	a13

/* ---- a short branch back was taken: is it a loop that only waits? a13 = the next handler, a3 = the head ---- */
	.align	4
back:	l32i	a15, a11, %(lh)d
	l32i	a14, a11, %(ln)d
	bgez	a2, 6f
	bne	a15, a3, 3f
	addi.n	a14, a14, 1
	s32i	a14, a11, %(ln)d
	bgei	a14, 8, 4f                 /* (what is no wait loop counts from -100) */
	jx	a13
3:	movi.n	a14, 0
	s32i	a3, a11, %(lh)d
	s32i	a14, a11, %(ln)d
	jx	a13
6:	j	leave
4:	beqi	a14, 8, 7f
	beqi	a14, 16, 8f
	/* once around in this stretch: the same as before? then jump over all rounds but the last */
	l32i	a15, a11, %(la)d
	l32i	a14, a11, %(lx)d
	bne	a15, a4, 8f
	l32i	a15, a11, %(ly)d
	bne	a14, a5, 8f
	l32i	a14, a11, %(lnz)d
	bne	a15, a6, 8f
	l32i	a15, a11, %(lcf)d
	bne	a14, a7, 8f
	bne	a15, a8, 8f
	l32i	a14, a11, %(lc)d
	neg	a15, a2
	addi.n	a15, a15, -1
	sub	a14, a2, a14               /* clocks of one round */
	quou	a15, a15, a14
	mull	a15, a15, a14
	movi.n	a14, 15
	s32i	a14, a11, %(ln)d
	add.n	a2, a2, a15
	jx	a13
8:	s32i	a4, a11, %(la)d
	s32i	a5, a11, %(lx)d
	s32i	a6, a11, %(ly)d
	s32i	a7, a11, %(lnz)d
	s32i	a8, a11, %(lcf)d
	s32i	a2, a11, %(lc)d
	movi.n	a14, 16
	s32i	a14, a11, %(ln)d
	jx	a13
7:	movi.n	a12, 2
	j	store
'''

def emit(names, flash, out):
    """the handlers of one section; branches to the common parts go over islands (a branch reaches 2 KB)"""
    FAR[0] = flash
    pos = 0; island = None; info = {}
    def need(h):                                                # bytes
        return sum(i.n for i in h.out) + (3 if h.need_plain else 0) + (sum(i.n for i in h.stub.out) + 8 if h.stub else 0)
    text = []
    for nm in names:
        h = handlers[nm]
        size = need(h) + 3
        if island is None or pos + size + 24 - island[0] > 1900:
            pos = (pos + 3) & ~3; text.append('\t.align\t4')
            k = len(info); info[k] = pos
            for w in ('leave',):
                text.append('.Li_%s_%d_%d:' % (w, int(flash), k))
                if flash: text.append('\tl32r\ta12, .Lf_%s' % w); text.append('\tjx\ta12'); pos += 6
                else: text.append('\tj\t%s' % w); pos += 3
            island = (info[k], k)
        pos = (pos + 3) & ~3
        text.append('\t.align\t4'); text.append('%s:' % nm)
        # near stubs of this handler
        stubs = {}
        body = list(h.out)
        if h.need_plain: body.append(None)
        if h.stub: x = Ins('lab', (nm + '_i',)); body.append(x); body += h.stub.out
        for i in body:
            if i is None:
                text.append('%s_p:' % nm); pos += 3 if not flash else 6
                if flash: text.append('\tl32r\ta12, .Lf_plain'); text.append('\tjx\ta12')
                else: text.append('\tj\tplain')
                continue
            if i.op == 'lab': text.append('%s:' % i.a[0]); continue
            if str(i.a[0] if i.a else '').startswith('@com:'):  # to the common part
                w = i.a[0][5:]
                if flash: text.append('\tl32r\t%s, .Lf_%s' % ('a0' if i.op == 'call0' else 'a12', w)); text.append('\t%s' % ('callx0\ta0' if i.op == 'call0' else 'jx\ta12')); pos += 6
                else: text.append('\t%s\t%s' % (i.op, w)); pos += 3
                continue
            a = []
            for v in i.a:
                v = str(v)
                if v == '@leave': v = '.Li_leave_%d_%d' % (int(flash), island[1])
                elif v in ('@wchk', '@back'): stubs[v] = 1; v = '%s_%s' % (nm, v[1:])
                elif v.startswith('@lit:'): v = lit(v[5:], flash)
                a.append(v)
            j = Ins.__new__(Ins); j.op, j.a, j.bail, j.n = i.op, a, i.bail, i.n
            text.append(j.text(nm)); pos += i.n
        for v in stubs:
            text.append('%s_%s:' % (nm, v[1:])); pos += 3 if not flash else 6
            if flash: text.append('\tl32r\ta12, .Lf_%s' % v[1:]); text.append('\tjx\ta12')
            else: text.append('\tj\t%s' % v[1:])
    out.append('\n'.join(text)); return pos

lits = {False: {}, True: {}}
def lit(x, flash):
    n = re.sub(r'\W', '_', x); l = '.L%s_%s' % ('f' if flash else 'c', n); lits[flash][l] = x; return l

def main():
    global FIX
    FIX = '--fix' in sys.argv
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    hot = None
    if len(args) > 1:
        hot = {l.split()[0] for l in open(args[1]) if l.strip() and not l.startswith('#')}
    # a handler that may be in flash has no J to the common parts: decided before it is made
    build_with(hot)
    names = sorted(handlers)
    inram = [n for n in names if hot is None or n in hot]; infl = [n for n in names if hot is not None and n not in hot]
    body = []; a = emit(inram, False, body); b = 0
    bodyf = []
    if infl: b = emit(infl, True, bodyf)
    o = ['/* ============================================================================',
         ' *  snescore - SNES core for the ESP32',
         ' *  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)', ' *',
         ' *  snes_cpux.S: the fast 65C816. Made by tools/gen_cpux.py: do not change it here',
         ' *', ' *  a2 clocks (negative: time left)   a3 host address of the program   a4 A   a5 X   a6 Y   a7 N and Z   a8 carry',
         ' *  (a3 is one byte behind the opcode)   a9 2 = slow program memory   a10 table of handlers   a11 sn_core   a12 next handler   a13-a15, a0 free',
         ' * ============================================================================ */',
         '#if %sdefined(BOARD_HAS_PSRAM)' % ('' if FIX else '!'),
         '\t.section .iram1.cpux, "ax"', '\t.begin\tno-transform', '\t.align\t4', '.Lcore:\t.word\tsn_core']
    o += ['%s:\t.word\t%s' % kv for kv in lits[False].items()]
    c = COMMON % dict(O, map=MAP, resv=148)
    o.append(c); o += body; o.append('\t.end\tno-transform')
    if infl:
        for w in ('leave', 'plain', 'wchk', 'back', 'io_r8', 'io_r16', 'io_w8', 'io_w16', 'io_fin'): lits[True]['.Lf_' + w] = w
        o += ['\t.section .text.cpux, "ax"', '\t.begin\tno-transform', '\t.align\t4'] + ['%s:\t.word\t%s' % kv for kv in lits[True].items()] + bodyf + ['\t.end\tno-transform']
    o += ['\t.section .dram1.cpux, "aw"', '\t.align\t4', '\t.global\tsn_cpux_tab', 'sn_cpux_tab:']
    for m in range(4):
        for k in range(0, 256, 8): o.append('\t.word\t' + ', '.join(table[m][k + j] or 'plain' for j in range(8)))
    o.append('#endif')
    open(args[0], 'w', encoding='utf-8', newline='\n').write('\n'.join(o) + '\n')
    print('handlers %d: %d in IRAM (%d bytes), %d in flash (%d bytes)' % (len(names), len(inram), a, len(infl), b))
    if '--cost' in sys.argv:
        for n in names: print(n, handlers[n].cost)

class _Hot: names = None
def build_with(hot):
    global put
    base = H.__init__
    def init(s, name, near=()): base(s, name, near); FAR[0] = hot is not None and name not in hot
    H.__init__ = init
    build()
if __name__ == '__main__': main()
