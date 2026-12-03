#!/usr/bin/env python3
"""Build VIDTEST: the screen images, line and row tables, mode setters and the screen sequence below become
assembler source; vidtest.s is the program. Run from anywhere: python3 software/vidtest/build.py.
Writes dist/VIDTEST.po (reproducible).

Model checks (logic only; the model draws nothing, so what the screens look like is for the owner's eyes): on
RAMDIAG's model Laser, every screen's memory and soft switches when it is shown, the sweep's final contents, the
results screen clean and with injected display-RAM faults, and a key holding a screen.
"""
import importlib.util, os, sys, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
SW = os.path.join(HERE, '..')
sys.path.insert(0, SW)
import asm65, prodisk


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
    return mod


zb = load('zpprobe_build', os.path.join(SW, 'zpprobe', 'build.py'))
rb = zb.rb
ORG = 0x6000
NROWS_T, NROWS_H = 24, 192


def hi(text):
    return [ord(c) | 0x80 for c in text]


def table(name, vals):
    out = [name + ':']
    for k in range(0, len(vals), 16):
        out.append('        .byte ' + ','.join('$%02X' % v for v in vals[k:k + 16]))
    return '\n'.join(out) + '\n'


# ---------------------------------------------------------------- text screens (24 rows x 40 bytes, row order)
class T40:
    def __init__(s): s.m = [[0xA0] * 40 for _ in range(24)]
    def put(s, r, c, text):
        assert c + len(text) <= 40, text
        s.m[r][c:c + len(text)] = hi(text)
    def bytes(s, r0=0, r1=24): return [b for row in s.m[r0:r1] for b in row]


class T80:
    """80 columns: screen column c is aux when even, main when odd, both at address column c // 2."""
    def __init__(s): s.s = [[0xA0] * 80 for _ in range(24)]
    def put(s, r, c, text):
        assert c + len(text) <= 80, text
        s.s[r][c:c + len(text)] = hi(text)
    def main(s): return [b for row in s.s for b in row[1::2]]
    def aux(s): return [b for row in s.s for b in row[0::2]]


SETS = {False: ('PRIMARY SET', ['00-3F INVERSE     40-7F FLASHING',
                                '80-FF NORMAL (E0-FF LOWER CASE)']),
        True: ('ALTERNATE SET: MOUSETEXT', ['00-3F INVERSE     40-5F MOUSETEXT',
                                           '60-7F INVERSE LOWER CASE  80-FF NORMAL'])}


def grid40(n, alt):
    t = T40()
    name, notes = SETS[alt]
    t.put(0, 0, '%d  40 COLUMNS: ALL 256 CHARACTERS' % n)
    t.put(1, 3, name)
    for j in range(16):
        t.put(3, 8 + 2 * j, '%X' % j)
    for i in range(16):
        t.put(4 + i, 4, '%X0' % i)
        for j in range(16):
            t.m[4 + i][8 + 2 * j] = i * 16 + j
    t.put(21, 0, notes[0])
    t.put(22, 0, notes[1])
    t.put(23, 0, 'LOOK FOR A WRONG OR BROKEN CHARACTER.')
    return t


def grid80(n, alt):
    t = T80()
    name, notes = SETS[alt]
    t.put(0, 0, '%d  80 COLUMNS: ALL 256 CHARACTERS, TWICE: LEFT FROM AUX RAM, RIGHT FROM MAIN' % n)
    t.put(1, 3, name)
    for j in range(16):
        t.put(3, 6 + 4 * j, '%X' % j)
    for i in range(16):
        t.put(4 + i, 0, '%X0' % i)
        for j in range(16):
            t.s[4 + i][6 + 4 * j] = t.s[4 + i][7 + 4 * j] = i * 16 + j       # aux, then main
    t.put(21, 0, notes[0] + '   ' + notes[1])
    t.put(23, 0, 'EACH PAIR MUST BE TWO OF THE SAME CHARACTER. LOOK FOR A WRONG OR BROKEN ONE.')
    return t


def lores_mixed(n):
    t = T40()
    for r in range(20):
        for c in range(40):
            k = (c - 4) // 2 if 4 <= c < 36 else 0
            t.m[r][c] = k | (k << 4)
    for k in range(16):
        t.put(20, 4 + 2 * k, '%X' % k)
    t.put(21, 0, '%d  LO-RES: 16 COLORS, 0-F. 5 AND A ARE' % n)
    t.put(22, 0, 'BOTH GREY. LOOK FOR A MISSING, WRONG OR')
    t.put(23, 0, 'REPEATED BAR. (COLORS VARY BY MONITOR)')
    return t


def lores_checker():
    t = T40()
    for r in range(24):
        for c in range(40):
            t.m[r][c] = 0xF0 if c % 2 == 0 else 0x0F
    return t


# ---------------------------------------------------------------- graphics lines (40 bytes each)
# Hi-res colors: (name, even-column byte, odd-column byte), as in Laser128-QHGR's COLORTEST (hardware-tested)
HCOL = [('BLK', 0x00, 0x00), ('GRN', 0x2A, 0x55), ('VIO', 0x55, 0x2A), ('WHT', 0x7F, 0x7F),
        ('BLK2', 0x80, 0x80), ('ORNG', 0xAA, 0xD5), ('BLUE', 0xD5, 0xAA), ('WHT2', 0xFF, 0xFF)]
def hcolor_line(k): return [HCOL[k][1 + (x & 1)] for x in range(40)]
HBARS = [HCOL[x // 5][1 + (x & 1)] for x in range(40)]

# Double hi-res, as in COLORTEST: 560 dots, aux byte 0, main byte 0, aux byte 1, ... 7 dots each, bit 0 first;
# color c lights dot x when bit (x+1)%4 of c is set. 16 bars of 32 dots from dot 24.
def ddot(x, c): return (c >> ((x + 1) % 4)) & 1
def dbytes(on):
    b = [sum(on[k * 7 + i] << i for i in range(7)) for k in range(80)]
    return b[0::2], b[1::2]
DA, DM = dbytes([ddot(x, (x - 24) // 32) if 24 <= x < 24 + 16 * 32 else 0 for x in range(560)])
assert dbytes([ddot(x, 1) for x in range(560)])[0][:2] == [0x08, 0x22]

LINES = [HBARS, [0x7F] * 40, [0x01] * 39 + [0x41]] + [hcolor_line(k) for k in range(8)] + [DM, DA]
L_BARS, L_HLINE, L_VLINE, L_BAND0, L_DMAIN = 0, 1, 2, 3, 11          # aux = main + 1
RT_BARS = [L_BARS] * 192
RT_GRID = [L_HLINE if y % 8 == 0 or y == 191 else L_VLINE for y in range(192)]
RT_BANDS = [L_BAND0 + min(y // 20, 7) for y in range(192)]
RT_DBARS = [L_DMAIN] * 192


def hline(y): return 0x2000 + (y & 7) * 0x400 + ((y >> 3) & 7) * 0x80 + (y >> 6) * 0x28
def tline(r): return 0x400 + (r & 7) * 0x80 + (r >> 3) * 0x28


def hmixed(n, page):
    t = T40()
    if page == 1:
        t.put(20, 0, ''.join('%-5s' % name for name, _, _ in HCOL).rstrip())
        t.put(21, 0, '%d  HI-RES: 8 COLOR BARS. BLK2 AND WHT2' % n)
        t.put(22, 0, 'HAVE THE HIGH BIT SET: THEY LOOK LIKE')
        t.put(23, 0, 'BLK AND WHT. THESE 4 LINES ARE TEXT.')
    else:
        t.put(20, 0, '%d  HI-RES PAGE 2: THE 8 COLORS AS BANDS' % n)
        t.put(21, 0, 'ACROSS, TOP TO BOTTOM BLK GRN VIO WHT')
        t.put(22, 0, 'BLK2 ORNG BLUE WHT2. THESE 4 LINES ARE')
        t.put(23, 0, 'TEXT PAGE 2.')
    return t


# ---------------------------------------------------------------- mode setters
MODES = {}
def mode(name, text=False, mixed=False, page2=False, hires=False, col80=False, alt=False, dhgr=False):
    st = {'text': text, 'mixed': mixed, 'page2': page2, 'hires': hires, 'col80': col80, 'alt': alt, 'dhgr': dhgr}
    MODES[name] = st
    sw = ([] if dhgr else [0xC05F]) + [0xC00D if col80 else 0xC00C, 0xC00F if alt else 0xC00E,
          0xC051 if text else 0xC050, 0xC053 if mixed else 0xC052, 0xC055 if page2 else 0xC054,
          0xC057 if hires else 0xC056] + ([0xC05E] if dhgr else [])
    return name + ':\n' + ''.join('        STA $%04X\n' % a for a in sw) + '        RTS\n'


MODESRC = ''.join([
    mode('M_T40P', text=True), mode('M_T40A', text=True, alt=True),
    mode('M_T80P', text=True, col80=True), mode('M_T80A', text=True, col80=True, alt=True),
    mode('M_T80P2', text=True, col80=True, page2=True),
    mode('M_LMIX', mixed=True), mode('M_LFULL'),
    mode('M_HMIX1', mixed=True, hires=True), mode('M_HFULL1', hires=True),
    mode('M_HMIX2', mixed=True, hires=True, page2=True), mode('M_HFULL2', hires=True, page2=True),
    mode('M_D1', hires=True, col80=True, dhgr=True), mode('M_D2', hires=True, col80=True, dhgr=True, page2=True)])


# ---------------------------------------------------------------- the sequence
IMAGES = {}
def image(name, data):
    IMAGES[name] = data
    return name

def cpy(img, r0, r1, page, aux):
    return ('        LDA #<{0}\n        STA SP2\n        LDA #>{0}\n        STA SP2+1\n        LDA #{1}\n'
            '        STA CR0\n        LDA #{2}\n        STA CR1\n        LDA #{3}\n        STA CPG\n'
            '        LDA #{4}\n        STA CAUX\n        JSR CPYT\n').format(img, r0, r1, 4 if page == 2 else 0, aux)

def gfill(rt, page, dbl):
    return ('        LDA #<{0}\n        STA RT\n        LDA #>{0}\n        STA RT+1\n        LDA #{1}\n'
            '        STA GPG\n        LDA #{2}\n        STA GDBL\n        JSR GFILL\n').format(rt, 0x20 if page == 2 else 0, dbl)

def show(n): return '        LDA #%d\n        JSR SHOW\n' % n

def prompt(color): return '        LDA #%d\n        JSR PROMPT\n' % color   # monitor: 0 monochrome, 1 color

SCREENS = {}   # n: (mode, [checks])
SWEEP = []     # (mode, kind, page, dbl, main pair, aux pair, frames a row, area)
TEXTPATS = [0x00, 0xFF, 0x55, 0xAA]

def sequence():
    s = [prompt(0)]                                   # text screens: monochrome
    for n, alt in ((1, False), (2, True)):
        t = grid40(n, alt)
        s += [cpy(image('G40_%d' % n, t.bytes()), 0, 24, 1, 0), '        JSR %s\n' % ('M_T40A' if alt else 'M_T40P'), show(n)]
        SCREENS[n] = ('M_T40A' if alt else 'M_T40P', [('tmain', 1, 0, 24, t.bytes())])
    for n, alt in ((3, False), (4, True)):
        t = grid80(n, alt)
        s += [cpy(image('G80M_%d' % n, t.main()), 0, 24, 1, 0), cpy(image('G80A_%d' % n, t.aux()), 0, 24, 1, 1),
              '        JSR %s\n' % ('M_T80A' if alt else 'M_T80P'), show(n)]
        SCREENS[n] = ('M_T80A' if alt else 'M_T80P', [('tmain', 1, 0, 24, t.main()), ('taux', 1, 0, 24, t.aux())])
    s.append(prompt(1))                               # graphics: color
    t = lores_mixed(5)
    s += [cpy(image('LMIX', t.bytes()), 0, 24, 1, 0), '        JSR M_LMIX\n', show(5)]
    SCREENS[5] = ('M_LMIX', [('tmain', 1, 0, 24, t.bytes())])
    t = lores_checker()
    s += [cpy(image('LCHK', t.bytes()), 0, 24, 1, 0), '        JSR M_LFULL\n', show(6)]
    SCREENS[6] = ('M_LFULL', [('tmain', 1, 0, 24, t.bytes())])
    t = hmixed(7, 1)
    s += [gfill('RT_BARS', 1, 0), cpy(image('HMIX1', t.bytes(20, 24)), 20, 24, 1, 0), '        JSR M_HMIX1\n', show(7)]
    SCREENS[7] = ('M_HMIX1', [('hmain', 1, RT_BARS), ('tmain', 1, 20, 24, t.bytes(20, 24))])
    s += [gfill('RT_GRID', 1, 0), '        JSR M_HFULL1\n', show(8)]
    SCREENS[8] = ('M_HFULL1', [('hmain', 1, RT_GRID)])
    t = hmixed(9, 2)
    s += [gfill('RT_BANDS', 2, 0), cpy(image('HMIX2', t.bytes(20, 24)), 20, 24, 2, 0), '        JSR M_HMIX2\n', show(9)]
    SCREENS[9] = ('M_HMIX2', [('hmain', 2, RT_BANDS), ('tmain', 2, 20, 24, t.bytes(20, 24))])
    s += [gfill('RT_DBARS', 1, 1), '        JSR M_D1\n', show(10)]
    SCREENS[10] = ('M_D1', [('hmain', 1, RT_DBARS), ('haux', 1, RT_DBARS)])
    # the sweep, graphics first (the monitor is on color): double hi-res pages 1 and 2 (white, black: bits 0-6 of
    # main and aux), hi-res pages 1 and 2 (orange, green: bit 7 of main, the only place it shows); then, on
    # monochrome, text 80 pages 1 and 2 (4 fills, all 8 bits both ways); the results screen and the next pass's
    # text screens follow on monochrome without asking again
    s.append('        LDA #11\n        STA SCRN\n')
    for md, kind, page, dbl, pats, fpr, area in (
            ('M_D1', 1, 1, 1, [(0x7F, 0x7F), (0, 0)], 1, 4), ('M_D2', 1, 2, 1, [(0x7F, 0x7F), (0, 0)], 1, 6),
            ('M_HFULL1', 1, 1, 0, [(0xAA, 0xD5), (0x2A, 0x55)], 1, 4),
            ('M_HFULL2', 1, 2, 0, [(0xAA, 0xD5), (0x2A, 0x55)], 1, 6),
            ('M_T80P', 0, 1, 1, [(p, p) for p in TEXTPATS], 3, 0), ('M_T80P2', 0, 2, 1, [(p, p) for p in TEXTPATS], 3, 2)):
        if md == 'M_T80P':
            s.append(prompt(0))
        s.append('        JSR %s\n' % md)
        for m0, m1 in pats:
            a0, a1 = (m0, m1) if dbl else (0, 0)
            SWEEP.append((md, kind, page, dbl, (m0, m1), (a0, a1), fpr, area))
            s.append(('        LDA #{0}\n        STA WKIND\n        LDA #{1}\n        STA WPG\n        LDA #{2}\n'
                      '        STA WDBL\n        LDA #{3}\n        STA EXP\n        LDA #{4}\n        STA EXP+1\n'
                      '        LDA #{5}\n        STA XA\n        LDA #{6}\n        STA XA+1\n        LDA #{7}\n'
                      '        STA WFPR\n        LDA #{8}\n        STA WROWS\n        LDA #{9}\n        STA WAREA\n'
                      '        JSR WIPE\n').format(kind, (4 if page == 2 else 0) if kind == 0 else (0x20 if page == 2 else 0),
                                                  dbl, m0, m1, a0, a1, fpr, NROWS_T if kind == 0 else NROWS_H, area))
    s.append('        JMP RESULTS\n')
    return 'SEQ:\n' + ''.join(s)


def tables():
    out = [MODESRC]
    for name, data in IMAGES.items():
        out.append(table(name, data))
    for i, l in enumerate(LINES):
        assert len(l) == 40
        out.append(table('LN%d' % i, l))
    out.append('LNLO:   .byte ' + ','.join('<LN%d' % i for i in range(len(LINES))))
    out.append('LNHI:   .byte ' + ','.join('>LN%d' % i for i in range(len(LINES))))
    for name, rt in (('RT_BARS', RT_BARS), ('RT_GRID', RT_GRID), ('RT_BANDS', RT_BANDS), ('RT_DBARS', RT_DBARS)):
        out.append(table(name, rt))
    out.append(table('HLO', [hline(y) & 0xFF for y in range(192)]))
    out.append(table('HHI', [hline(y) >> 8 for y in range(192)]))
    return '\n'.join(out) + '\n'


LOADER = '''
        LDA #<IMG
        STA $06
        LDA #>IMG
        STA $07
        STZ $EB
        LDA #$60
        STA $EC
        LDX #NPAGES
        LDY #0
LL:     LDA ($06),Y
        STA ($EB),Y
        INY
        BNE LL
        INC $07
        INC $EC
        DEX
        BNE LL
        JMP $6000
IMG:
'''


# ---------------------------------------------------------------- the model
SWITCHES = {0xC050: ('text', False), 0xC051: ('text', True), 0xC052: ('mixed', False), 0xC053: ('mixed', True),
            0xC054: ('page2', False), 0xC055: ('page2', True), 0xC056: ('hires', False), 0xC057: ('hires', True),
            0xC00C: ('col80', False), 0xC00D: ('col80', True), 0xC00E: ('alt', False), 0xC00F: ('alt', True),
            0xC05E: ('dhgr', True), 0xC05F: ('dhgr', False), 0xC000: ('store80', False), 0xC001: ('store80', True)}


class VLaser(rb.Laser):
    """RAMDIAG's model Laser with the display switches tracked, a snapshot of memory at each screen, and fast
    time (1,000 cycles per $C019 read: only frames matter here)."""
    def __init__(s, prog, sym, keys=(), fault=None, esc_at=None):
        super().__init__(prog, banner=None, accel=False, fault=fault, keys=keys)
        s.sym, s.disp, s.shots, s.frames = sym, {'store80': False}, {}, 0
        s.events, s.esc_at = [], esc_at              # what happened, in order; ESC once at that screen
    def rd(s, a):
        if a == 0xC019:
            s.t += 1000
            return 0x00 if s.t % 17024 < 2900 else 0x80
        if 0xC050 <= a <= 0xC05F and a in SWITCHES:  # $C050-$C05F switch on reads too (RAMDIAG's HOME)
            k, val = SWITCHES[a]; s.disp[k] = val
        return super().rd(a)
    def wr(s, a, v):
        if a in SWITCHES:
            k, val = SWITCHES[a]; s.disp[k] = val
        return super().wr(a, v)
    def code(s, pc):
        if pc == s.sym['MENU']:
            s.events.append('menu')
        if pc == s.sym['PRWAIT'] and not s.kbd & 0x80:  # the monitor prompt: the owner presses RETURN
            s.events.append(('mono', 'color')[s.main[s.sym['MONOST']]])
            s.kbd = 0x8D
        if pc == s.sym['SHOWN']:
            n = s.main[s.sym['SCRN']]
            s.events.append(n)
            if n == s.esc_at:
                s.kbd, s.esc_at = 0x9B, None
            assert not (s.ramrd or s.ramwrt or s.altzp or s.disp['store80']), n
            s.shots[n] = (dict(s.disp), bytes(s.main), bytes(s.aux), s.t)
        if pc == s.sym['RESULTS'] and not hasattr(s, 'swept'):
            s.swept = (bytes(s.main), bytes(s.aux))
        return super().code(pc)


def run(code, sym, keys=(), fault=None, esc_at=None):
    m = VLaser(code, sym, keys=keys, fault=fault, esc_at=esc_at)
    m.putc = {sym['COUT']}
    o = sym['RESWAIT'] - ORG
    m.stops[sym['RESWAIT']] = bytes(IMG_[o:o + 3])
    try:
        m.run(limit=200_000_000, start=0x2000)
        raise AssertionError('did not reach the results screen')
    except rb.Done:
        pass
    rows = []
    for r in range(24):
        ad = tline(r)
        rows.append(''.join(chr(c & 0x7F) for c in m.main[ad:ad + 40]).rstrip())
    return m, rows


def check_screens(m):
    assert sorted(m.shots) == list(range(1, 11)), sorted(m.shots)
    for n, (md, checks) in SCREENS.items():
        disp, main, aux, _ = m.shots[n]
        want = MODES[md]
        for k, v in want.items():
            assert disp.get(k, False) == v, (n, k, disp)
        for c in checks:
            if c[0] in ('tmain', 'taux'):
                _, page, r0, r1, data = c
                mem = main if c[0] == 'tmain' else aux
                got = [b for r in range(r0, r1) for b in mem[tline(r) + (0x400 if page == 2 else 0):][:40]]
                assert got == list(data), (n, c[0])
            else:
                _, page, rt = c
                mem = main if c[0] == 'hmain' else aux
                for y in range(192):
                    ad = hline(y) + (0x2000 if page == 2 else 0)
                    want_l = LINES[rt[y] + (1 if c[0] == 'haux' else 0)]
                    assert list(mem[ad:ad + 40]) == want_l, (n, c[0], y)


def check_sweep_end(m):
    """After the sweep each page holds its last pattern (screen rows only)."""
    last = {}
    for md, kind, page, dbl, mp, ap, fpr, area in SWEEP:
        last[(kind, page, 0)] = mp
        if dbl: last[(kind, page, 1)] = ap
    for (kind, page, bank), (e, o) in last.items():
        mem = m.swept[bank]
        for r in range(NROWS_T if kind == 0 else NROWS_H):
            ad = (tline(r) + (0x400 if page == 2 else 0)) if kind == 0 else (hline(r) + (0x2000 if page == 2 else 0))
            assert list(mem[ad:ad + 40]) == [e, o] * 20, (kind, page, bank, r)


IMG_ = b''


def main():
    global IMG_
    seq = sequence()
    zp = zb.ZP
    rd = open(os.path.join(SW, 'ramdiag', 'ramdiag.s')).read()
    src = (zp + open(os.path.join(HERE, 'vidtest.s')).read() + zb.lib()[len(zp):]
           + zb.block(rd, 'PRNTH:', 'PN4:') + seq + tables())
    img, sym = asm65.assemble(src, ORG)
    IMG_ = img
    assert sym['START'] == ORG and ORG + len(img) <= 0x9600, hex(ORG + len(img))
    assert sym['AUXRE'] - sym['AUXR'] < 0x40
    loader, _ = asm65.assemble('NPAGES = %d\n' % ((len(img) + 255) // 256) + LOADER, 0x2000)
    code = loader + img
    assert 0x2000 + len(code) + 256 <= ORG, 'the file overlaps where it is copied to'
    print('VIDTEST: %d bytes at $6000-$%04X (file %d bytes)' % (len(img), ORG + len(img) - 1, len(code)))

    # clean run, no keys: the intro times out
    m, rows = run(code, sym)
    check_screens(m)
    check_sweep_end(m)
    PASS1 = ['mono', 1, 2, 3, 4, 'color', 5, 6, 7, 8, 9, 10, 'mono']
    assert m.events == ['menu'] + PASS1, m.events
    res = '\n'.join(rows)
    for line in rows:
        assert len(line) <= 39, line
    for a in ('TEXT PAGE 1', 'TEXT PAGE 2', 'HI-RES PAGE 1', 'HI-RES PAGE 2'):
        line = next(l for l in rows if l.startswith(a))
        assert line.split()[-2:] == ['OK', 'OK'], line
    assert 'VIDTEST: PASS 1 DONE' in res, res
    frames = [(m.shots[n][3]) / 17024 for n in range(1, 11)]
    gaps = [b - a for a, b in zip(frames, frames[1:])]
    assert all(239 <= g <= 250 for i, g in enumerate(gaps) if i != 3), gaps    # 4 -> 5: the color prompt
    print('  model checks passed: screens 1-10 hold the right bytes and switches; 4 s each; monochrome asked')
    print('  before the text screens and the text sweep, color before the graphics; the sweep leaves every page')
    print('  with its last pattern; results all OK')
    print('\n'.join('  | ' + l for l in rows))

    # injected faults (reads only): aux $0900 bit 3 reads 0 (text page 2, row 2, column 0: 2 of the 4 text
    # fills have bit 3 set); main $4000 bit 7 reads 0 (hi-res page 2, row 0: only the orange fill has it)
    def fault(mm, bank, lc, a, v):
        if bank == 1 and lc == 0 and a == 0x0900: return v & ~0x08
        if bank == 0 and lc == 0 and a == 0x4000: return v & 0x7F
        return v
    m, rows = run(code, sym, fault=fault)
    t2 = next(l for l in rows if l.startswith('TEXT PAGE 2')).split()
    h2 = next(l for l in rows if l.startswith('HI-RES PAGE 2')).split()
    assert t2[-2:] == ['OK', '2'] and h2[-2:] == ['1', 'OK'], (t2, h2)
    assert all(next(l for l in rows if l.startswith(a)).split()[-2:] == ['OK', 'OK'] for a in ('TEXT PAGE 1', 'HI-RES PAGE 1'))
    print('  faults found: aux $0900 bit 3 -> TEXT PAGE 2 AUX 2; main $4000 bit 7 -> HI-RES PAGE 2 MAIN 1')

    # a key during screen 2 holds it; a second key goes on (the intro also takes a key, so three keys)
    m, rows = run(code, sym, keys=[(0x8D, 50), (0xA0, 300), (0xA0, 2000)])
    check_screens(m)
    t = [m.shots[n][3] / 17024 for n in (2, 3)]
    assert t[1] - t[0] < 239, t
    print('  a key holds screen 2 and the next key moves on (screen 2 shown %d frames)' % (t[1] - t[0]))

    # ESC during screen 3: back to the list, then a fresh start (monochrome asked again)
    m, rows = run(code, sym, esc_at=3)
    assert m.events == ['menu', 'mono', 1, 2, 3, 'menu'] + PASS1, m.events
    check_screens(m)
    print('  ESC during screen 3 goes back to the list; the run then starts afresh')

    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    disk = prodisk.boot_image('VIDTEST', [], sys_first=[('VIDTEST.SYSTEM', 0xFF, 0x2000, code)])
    open(os.path.join(d, 'VIDTEST.po'), 'wb').write(disk)
    print('wrote dist/VIDTEST.po  CRC32 %08x' % zlib.crc32(disk))


if __name__ == '__main__':
    main()
