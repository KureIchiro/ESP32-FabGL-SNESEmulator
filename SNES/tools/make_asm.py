# ============================================================================
#  snescore - SNES core for the ESP32
#  Copyright (c) 2026 Kure Ichiro   MIT license (see LICENSE_snescore.txt)
#
#  make_asm.py [out dir]: makes snes_cpux.S and snes_spcx.S with gen_cpux.py and gen_spcx.py, both settings of the board
#  (with and without the fix for the PSRAM of old chips) in one file. hot65.txt: the 65C816 handlers that go to the
#  IRAM (the most used ones)
# ============================================================================
import difflib, os, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); up = os.path.join(here, '..')
out = sys.argv[1] if len(sys.argv) > 1 else up if os.path.exists(os.path.join(up, 'snes.h')) else os.path.join(up, 'src')
def body(tool, hot, fix, tmp):
    f = os.path.join(tmp, 'x%d.S' % fix); h = os.path.join(here, hot)
    msg = subprocess.check_output([sys.executable, os.path.join(here, tool), f] + ([h] if os.path.exists(h) else []) + (['--fix'] if fix else []), text=True).strip()
    l = open(f, encoding='utf-8').read().split('\n')
    while l and not l[-1].strip(): l.pop()
    g = [i for i, x in enumerate(l) if x.startswith('#if') and 'BOARD_HAS_PSRAM' in x]
    assert len(g) == 1 and l[-1].startswith('#endif') and not any(x.startswith('#') for x in l[g[0] + 1:-1])
    return l[:g[0]], l[g[0] + 1:-1], msg
for tool, hot, name in (('gen_cpux.py', 'hot65.txt', 'snes_cpux.S'), ('gen_spcx.py', 'hotspc.txt', 'snes_spcx.S')):
    with tempfile.TemporaryDirectory() as tmp:
        h0, a, msg = body(tool, hot, 0, tmp); h1, b, m1 = body(tool, hot, 1, tmp)
    assert h0 == h1
    # hunks of whole functions / labels are aligned by their labels first (difflib is slow on 10000 lines)
    def parts(l):
        r, cur = [], []
        for x in l:
            if x and not x[0].isspace() and x.rstrip().split(';')[0].split('/*')[0].strip().endswith(':') and cur: r.append(cur); cur = []
            cur.append(x)
        r.append(cur); return r
    pa, pb = parts(a), parts(b); o = list(h0); n = 0
    def hunk(x, y):
        if not x: return ['#ifdef BOARD_HAS_PSRAM'] + y + ['#endif']
        if not y: return ['#ifndef BOARD_HAS_PSRAM'] + x + ['#endif']
        return ['#ifdef BOARD_HAS_PSRAM'] + y + ['#else'] + x + ['#endif']
    for tag, k1, k2, m1_, m2 in difflib.SequenceMatcher(None, [x[0] for x in pa], [x[0] for x in pb], autojunk=False).get_opcodes():
        if tag != 'equal': o += hunk(sum(pa[k1:k2], []), sum(pb[m1_:m2], [])); n += 1; continue
        for x, y in zip(pa[k1:k2], pb[m1_:m2]):
            for t, i1, i2, j1, j2 in difflib.SequenceMatcher(None, x, y, autojunk=False).get_opcodes():
                if t == 'equal': o += x[i1:i2]
                else: o += hunk(x[i1:i2], y[j1:j2]); n += 1
    open(os.path.join(out, name), 'w', encoding='utf-8', newline='\n').write('\n'.join(o) + '\n')
    # check: what the preprocessor leaves is the output of the generator
    for on, want in ((0, a), (1, b)):
        got, st = [], [True]
        for x in o[len(h0):]:
            if x.startswith('#ifdef'): st.append(on == 1)
            elif x.startswith('#ifndef'): st.append(on == 0)
            elif x.startswith('#else'): st[-1] = not st[-1]
            elif x.startswith('#endif'): st.pop()
            elif all(st): got.append(x)
        assert got == want
    print(name, msg, '|', n, 'places differ')
