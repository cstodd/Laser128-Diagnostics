#!/usr/bin/env python3
"""Build KEYTEST: the keyboard map and steps below become assembler tables; keytest.s is the program.
Run from anywhere: python3 software/keytest/build.py. Writes dist/KEYTEST.po (reproducible).

The layout follows the Tech Ref v1 Fig 6.2 a) (USA layout, STD switch) and the codes its Table 6.2; both are
**to be checked against the owner's machines** (the 128EX and EX/2 keyboards are not confirmed to be the same).
Model checks (logic only): RAMDIAG's model Laser with a scripted keyboard (codes, hold times, bounces, Apple keys).
"""
import importlib.util, os, re, sys, zlib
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
ORG = 0x2000

# ---------------------------------------------------------------- the keyboard
# Map rows 3-8 (screen rows), columns 0-39; keypad from column 31. Each key: (label, column, row, steps);
# each step: (prompt, short name, kind, code1, code2): kind 0 = a code, 1 = open Apple ($C061), 2 = closed Apple.
def k(label, x, y, *steps):
    return (label, x, y, list(steps))

def code(name, short, c1, c2=None):
    return (name, short, 0, c1, c1 if c2 is None else c2)

def letter(ch):
    return code(ch, ch, ord(ch.lower()), ord(ch))     # either case (caps lock)

KEYS = []
# function row (RESET is not tested: it resets the machine)
for i in range(10):
    c = [0, 1, 2, 3, 4, 5, 6, 7, 0x0C, 0x18][i]
    KEYS.append(k('F%d' % (i + 1), i * 3, 3, code('F%d' % (i + 1), 'F%d' % (i + 1), c)))
# row 4: ESC 1-0 - = DELETE | * / PAUSE BREAK
KEYS.append(k('ESC', 0, 4, code('ESC', 'ESC', 0x1B)))
for i, ch in enumerate('1234567890-='):
    KEYS.append(k(ch, 4 + i, 4, code(ch, ch, ord(ch))))
KEYS.append(k('DEL', 17, 4, code('DELETE', 'DEL', 0x7F)))
KEYS += [k('*', 31, 4, code('KEYPAD *', 'K*', 0x2A)), k('/', 33, 4, code('KEYPAD /', 'K/', 0x2F)),
         k('PA', 35, 4, code('PAUSE', 'PAUS', 0x13)), k('BR', 38, 4, code('BREAK', 'BRK', 0x03))]
# row 5: TAB Q-P [ ] \ | 7 8 9 -
KEYS.append(k('TAB', 0, 5, code('TAB', 'TAB', 0x09)))
for i, ch in enumerate('QWERTYUIOP'):
    KEYS.append(k(ch, 5 + i, 5, letter(ch)))
for i, ch in enumerate('[]\\'):
    KEYS.append(k(ch, 15 + i, 5, code(ch, ch, ord(ch))))
for i, ch in enumerate('789'):
    KEYS.append(k(ch, 31 + 2 * i, 5, code('KEYPAD ' + ch, 'K' + ch, ord(ch))))
KEYS.append(k('-', 37, 5, code('KEYPAD -', 'K-', 0x2D)))
# row 6: CONTROL A-L ; ' RETURN | 4 5 6 +
KEYS.append(k('CTL', 0, 6, code('HOLD CONTROL, PRESS A', 'CTL', 0x01)))
for i, ch in enumerate('ASDFGHJKL'):
    KEYS.append(k(ch, 5 + i, 6, letter(ch)))
KEYS += [k(';', 14, 6, code(';', ';', 0x3B)), k("'", 15, 6, code("'", "'", 0x27)),
         k('RET', 17, 6, code('RETURN', 'RET', 0x0D))]
for i, ch in enumerate('456'):
    KEYS.append(k(ch, 31 + 2 * i, 6, code('KEYPAD ' + ch, 'K' + ch, ord(ch))))
KEYS.append(k('+', 37, 6, code('KEYPAD +', 'K+', 0x2B)))
# row 7: SHIFT Z-M , . / SHIFT | 1 2 3 ENTER
KEYS.append(k('SHF', 0, 7, code('HOLD LEFT SHIFT, PRESS A', 'LSHF', 0x41)))
for i, ch in enumerate('ZXCVBNM'):
    KEYS.append(k(ch, 5 + i, 7, letter(ch)))
for i, ch in enumerate(',./'):
    KEYS.append(k(ch, 12 + i, 7, code(ch, ch, ord(ch))))
KEYS.append(k('SHF', 16, 7, code('HOLD RIGHT SHIFT, PRESS A', 'RSHF', 0x41)))
for i, ch in enumerate('123'):
    KEYS.append(k(ch, 31 + 2 * i, 7, code('KEYPAD ' + ch, 'K' + ch, ord(ch))))
KEYS.append(k('EN', 37, 7, code('ENTER', 'ENT', 0x0D)))
# row 8: CAPS ` open-Apple SPACE closed-Apple arrows | 0 .
# CAPS LOCK latches: kind 3 = judge the code only, never $C010 (the owner's first run, 2026-12-03: with CAPS LOCK
# on, the test waited as if a key were held until it was turned off again)
KEYS.append(k('CAP', 0, 8, ('CAPS LOCK ON, THEN A', 'CAPS', 3, 0x41, 0x41),
              ('CAPS LOCK OFF AGAIN, THEN A', 'CAPS', 3, 0x61, 0x61)))
KEYS.append(k('`', 4, 8, code('` (LEFT OF OPEN APPLE)', '`', 0x60)))
# MouseText (alternate character set): a character below ' ' in a label or prompt is glyph $40 + it. On the Laser
# the Apple keys are triangles; MouseText $40 (closed Apple) and $41 (open Apple) should show them as on the keys.
KEYS.append(k('\x01 ', 6, 8, ('OPEN TRIANGLE \x01 (LEFT OF SPACE)', 'OTRI', 1, 0, 0)))
KEYS.append(k('SPACE', 9, 8, code('SPACE BAR', 'SPC', 0x20)))
KEYS.append(k('\x00 ', 15, 8, ('CLOSED TRIANGLE \x00 (RIGHT OF SPACE)', 'CTRI', 2, 0, 0)))
# arrows: MouseText glyphs $48, $55, $4A, $4B (the same numbers as their codes + $40)
for i, (short, name, c) in enumerate([('LAR', 'LEFT ARROW', 0x08), ('RAR', 'RIGHT ARROW', 0x15),
                                      ('DAR', 'DOWN ARROW', 0x0A), ('UAR', 'UP ARROW', 0x0B)]):
    KEYS.append(k(chr(c) + ' ', 18 + 2 * i, 8, code(name + ' ' + chr(c), short, c)))
KEYS += [k('0', 31, 8, code('KEYPAD 0', 'K0', 0x30)), k('.', 33, 8, code('KEYPAD .', 'K.', 0x2E))]


def hi(text, zero=False):
    """High-bit ASCII as .byte (the assembler can't take ; or \" inside .aschi strings)."""
    b = [(0x40 | ord(c)) if c < ' ' else (ord(c) | 0x80) for c in text] + ([0] if zero else [])
    return '        .byte ' + ','.join('$%02X' % v for v in b)


def tables():
    steps = [(i, st) for i, key in enumerate(KEYS) for st in key[3]]
    assert len(steps) < 256 and len(KEYS) < 256
    labs = ''.join(key[0] for key in KEYS)
    assert len(labs) < 256
    for key in KEYS:
        assert key[1] + len(key[0]) <= 40, key
    out = ['NKEYS = %d' % len(KEYS), 'NSTEPS = %d' % len(steps)]
    def bytes_(name, vals):
        out.append(name + ':')
        for i in range(0, len(vals), 16):
            out.append('        .byte ' + ','.join('$%02X' % v for v in vals[i:i + 16]))
    bytes_('KX', [key[1] for key in KEYS])
    bytes_('KY', [key[2] for key in KEYS])
    bytes_('KLEN', [len(key[0]) for key in KEYS])
    offs, o = [], 0
    for key in KEYS:
        offs.append(o); o += len(key[0])
    bytes_('KOFF', offs)
    out.append('KLAB:')
    for key in KEYS:
        out.append(hi(key[0]))
    bytes_('SKEY', [i for i, st in steps])
    bytes_('SKIND', [st[2] for i, st in steps])
    bytes_('SE1', [st[3] for i, st in steps])
    bytes_('SE2', [st[4] for i, st in steps])
    for n, (i, st) in enumerate(steps):
        out += ['SP%d:' % n, hi(st[0], True), 'SS%d:' % n, hi(st[1], True)]
        assert len(st[0]) <= 39 and len(st[1]) <= 4, st
    out.append('SPROMPTL: .byte ' + ','.join('<SP%d' % n for n in range(len(steps))))
    out.append('SPROMPTH: .byte ' + ','.join('>SP%d' % n for n in range(len(steps))))
    out.append('SSHORTL: .byte ' + ','.join('<SS%d' % n for n in range(len(steps))))
    out.append('SSHORTH: .byte ' + ','.join('>SS%d' % n for n in range(len(steps))))
    # key names for each code 0-127 (free mode)
    names = {c: [] for c in range(128)}
    for key in KEYS:
        for st in key[3]:
            if st[2] == 0 and not st[0].startswith(('HOLD', 'CAPS')):
                nm = st[1] if st[0] in ('F%d' % i for i in range(1, 11)) else st[0]
                for c in {st[3], st[4]}:
                    nm2 = nm if c == st[3] or len(nm) != 1 else 'SHIFT-' + nm
                    if nm2 not in names[c]:
                        names[c].append(nm2)
    for c in range(0x20):
        names[c].append('CTRL-' + chr(c + 0x40))
    for c in range(0x41, 0x5B):
        if 'SHIFT-' + chr(c) not in names[c]:
            names[c].append('SHIFT-' + chr(c))
    for c in range(128):
        txt = ', '.join(names[c])[:39] or 'NO KEY (TECH REF TABLE 6.2)'
        out += ['CN%d:' % c, hi(txt, True)]
    out.append('CNAMES:')
    for c in range(0, 128, 8):
        out.append('        .word ' + ','.join('CN%d' % d for d in range(c, c + 8)))
    out += ['RES:    .byte ' + ','.join(['0'] * len(steps)), 'RGOT:   .byte ' + ','.join(['0'] * len(steps)),
            'REXTRA: .byte ' + ','.join(['0'] * len(steps))]
    return '\n'.join(out) + '\n', steps


SHOT = {}


class KLaser(rb.Laser):
    """A Laser with a scripted keyboard. Time runs fast (1,000 cycles per $C019 read): only frames matter here.
    script: list of actions, each started when the previous ended plus a gap: ('code', c, hold, [extra frames]),
    ('apple', 1|2, hold), ('none', frames)."""
    def __init__(s, prog, script):
        super().__init__(prog, banner=None, accel=False)
        s.script, s.ev = list(script), None
        s.strobe, s.code_, s.next_at = False, 0, 40
        s.caps = False                              # modelled: CAPS LOCK latched reads as a held key on $C010
    def frame(s): return int(s.t // 17024)
    def step(s):
        f = s.frame()
        if s.ev is None and s.script and f >= s.next_at:
            a = s.script.pop(0)
            while a[0] == 'caps':                   # ('caps', on): instant
                s.caps = a[1]
                a = s.script.pop(0)
            if a[0] == 'none':
                s.ev = (a, f, a[1])
            else:
                s.ev = (a, f, a[2])
                if a[0] == 'code':
                    s.strobe, s.code_ = True, a[1]
        if s.ev:
            a, f0, dur = s.ev
            if a[0] == 'code':
                for e in a[3]:
                    if f == f0 + e and not s.__dict__.get('done_%d_%d' % (f0, e)):
                        s.__dict__['done_%d_%d' % (f0, e)] = True
                        s.strobe = True
            if f >= f0 + dur:
                s.ev, s.next_at = None, f + 40
    def held(s, kind):
        if not s.ev: return False
        a, f0, dur = s.ev
        return a[0] == kind and s.frame() < f0 + dur
    def rd(s, a):
        if a == 0xC019:
            s.t += 1000
            s.step()
            return 0x00 if s.t % 17024 < 2900 else 0x80
        if a == 0xC000:                             # time also passes while a program only polls the keyboard
            s.t += 1000
            s.step()
            return (0x80 | s.code_) if s.strobe else s.code_
        if a == 0xC010:
            s.strobe = False
            return 0x80 if (s.held('code') or s.caps) else 0
        if a in (0xC061, 0xC062):
            return 0x80 if (s.ev and s.ev[0][0] == 'apple' and s.ev[0][1] == a - 0xC060 and s.held('apple')) else 0
        return super().rd(a)


def main():
    tab, steps = tables()
    rd = open(os.path.join(SW, 'ramdiag', 'ramdiag.s')).read()
    src = (zb.ZP + open(os.path.join(HERE, 'keytest.s')).read() + zb.lib()[len(zb.ZP):]
           + zb.block(rd, 'PRNTH:', 'PN4:') + tab)
    code, sym = asm65.assemble(src, ORG)
    assert sym['START'] == ORG and ORG + len(code) <= 0x9600
    print('KEYTEST: %d bytes at $2000-$%04X; %d keys, %d steps' % (len(code), ORG + len(code) - 1, len(KEYS), len(steps)))

    def run(script):
        m = KLaser(code, script)
        m.putc = {sym['COUT']}
        o = sym['MN1'] - ORG
        m.stops[sym['MN1']] = bytes(code[o:o + 3])
        def snap():
            SHOT['rows'] = [bytes(m.main[0x400 + (r & 7) * 0x80 + (r >> 3) * 0x28:][:40]) for r in range(24)]
        # first visit to the menu: press RETURN (via the script's first action); stop the second time
        hits = {'n': 0}
        orig = m.code
        def hook(pc):
            if pc == sym['SMWAIT'] and 'rows' not in SHOT:
                snap()
            if pc == sym['MN1']:
                hits['n'] += 1
                if hits['n'] == 2:
                    raise rb.Done(pc)
                return m.main
            return orig(pc)
        m.code = hook
        try:
            m.run(limit=80_000_000, start=ORG)
            raise AssertionError('did not finish')
        except rb.Done:
            pass
        text = ''.join(m.out)
        rows = []                                     # the text page (KEYTEST positions its output itself)
        for r in range(24):
            ad = 0x400 + (r & 7) * 0x80 + (r >> 3) * 0x28
            rows.append(bytes(m.main[ad:ad + 40]))
        return m, text, rows

    # every key right, except: E bounces (a second code 3 frames in), [ sends {, F7 is dead
    script = [('code', 0x0D, 10, [])]                         # RETURN at the menu
    for i, st in steps:
        if st[1] == 'F7':
            script.append(('none', 700))
        elif st[2] in (1, 2):
            script.append(('apple', st[2], 20))
        elif st[2] == 3:                                      # CAPS LOCK on, A, ... off, a
            script += [('caps', st[3] == 0x41), ('code', st[3], 20, [])]
        elif st[1] == 'Q':                                    # a slip: W first, then Q (must not advance)
            script += [('code', 0x77, 20, []), ('code', 0x71, 20, [])]
        elif st[1] == 'E':
            script.append(('code', st[3], 20, [3]))
        elif st[1] == '[':                                    # [ always sends {: WRONG after 10 s
            script += [('code', 0x7B, 20, []), ('none', 700)]
        else:
            script.append(('code', st[3], 20, []))
    script.append(('code', 0x20, 10, []))                     # any key: back to the menu
    m, text, rows = run(script)
    summ = text[text.rindex('DONE: '):]
    shot = SHOT['rows']
    MT = {0x40: '\u25b2', 0x41: '\u25b3', 0x48: '\u2190', 0x55: '\u2192', 0x4A: '\u2193', 0x4B: '\u2191'}
    def ch(c):                                        # screen code -> text: inverse as lower case (blank: #)
        if c >= 0xA0: return chr(c & 0x7F)
        if c == 0x20: return '#'
        if c < 0x40: return (chr(c + 0x40) if c < 0x20 else chr(c)).lower()
        if c < 0x60: return MT.get(c, '?')            # MouseText
        return chr(c)                                 # inverse lower case / `
    screen = [''.join(ch(c) for c in r).rstrip() for r in shot]
    for r in range(3, 9):
        assert screen[r].strip(), screen
    n = len(steps)
    assert ('DONE: %d OF %d OK (INVERSE ON THE MAP).' % (n - 3, n)) in summ, summ
    assert 'WRONG: [=7B' in summ and 'DOUBLE: E(2)' in summ and 'NONE: F7' in summ, summ
    assert 'STUCK' not in summ, summ
    assert 'WRONG KEYS RETRIED: 2' in summ, summ
    assert 'WRONG KEY $77: TRY AGAIN' in text and 'WRONG KEY $7B' in text, text[-2000:]
    print('  model checks passed: %d keys OK; E double, [ wrong (7B, after 10 s), F7 none; W before Q retried, not'
          ' counted; CAPS LOCK steps pass with CAPS LOCK reading as a held key; Apple keys via $C061/$C062' % (n - 3))
    # free mode: F, then A with a bounce, then B; it never ends by itself, so run for a while and look
    m = KLaser(code, [('code', 0x46, 10, []), ('code', 0x41, 20, [3]), ('code', 0x42, 20, [])])
    m.putc = {sym['COUT']}
    try:
        m.run(limit=6_000_000, start=ORG)
    except RuntimeError:
        pass
    ftxt = ''.join(m.out)
    assert 'CODE $41' in ftxt and 'CODE $42' in ftxt and 'SHIFT-A' in ftxt, ftxt[-400:]
    assert 'PRESSES 2   DOUBLES 1' in ftxt, ftxt[-400:]
    print('  free mode: codes and key names shown; a bounce counted as a double (PRESSES 2, DOUBLES 1)')
    print('  the summary screen in the model (inverse = lower case):')
    print('\n'.join('  | ' + l for l in screen))
    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    disk = prodisk.boot_image('KEYTEST', [], sys_first=[('KEYTEST.SYSTEM', 0xFF, ORG, code)])
    open(os.path.join(d, 'KEYTEST.po'), 'wb').write(disk)
    print('wrote dist/KEYTEST.po  CRC32 %08x' % zlib.crc32(disk))


if __name__ == '__main__':
    main()
