#!/usr/bin/env python3
"""Build RAMDIAG (milestone 1): assemble at $1000 and $B000, make the relocation table, run the model checks,
write dist/RAMDIAG.SYSTEM and dist/RAMDIAG.po. Run from anywhere: python3 software/ramdiag/build.py

Model checks are logic only (sim65): no real timing, bank switching or video. The VBL flag is modelled as
17,024-cycle frames, low for 17% of each, with time advancing 12 cycles / speed per $C019 read; the ROM
banner is synthetic text in the $C800 window, not a real ROM.
"""
import os, re, sys, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import asm65, prodisk
from sim65 import Sim

ORG_A, ORG_B = 0x1000, 0xB000


def source():
    src = open(os.path.join(HERE, 'ramdiag.s')).read()
    # .res n -> n zero bytes (the assembler has no reserve directive)
    return re.sub(r'\.res\s+(\d+)', lambda m: '.byte ' + ','.join(['0'] * int(m.group(1))), src)


def assemble_image():
    """Both copies plus the relocation table: byte offsets whose value differs by the page delta."""
    src, offs = source(), []
    for _ in range(4):
        tab = 'RTAB:\n' + ''.join('        .word $%04X\n' % o for o in offs) + '        .word $FFFF\n'
        a, sym = asm65.assemble(src + tab, ORG_A)
        b, _ = asm65.assemble(src + tab, ORG_B)
        assert len(a) == len(b)
        new = [i for i in range(len(a)) if a[i] != b[i]]
        for i in new:
            assert (b[i] - a[i]) & 0xFF == 0xA0, 'offset %04X differs by more than a page' % i
        if new == offs:
            break
        offs = new
    else:
        raise RuntimeError('relocation table did not settle')
    assert len(a) <= 0x1000, 'image is %d bytes, over 4K' % len(a)
    assert sym['BASE'] == ORG_A
    assert sym['RESN'] == sym['RESEND'] - sym['ERRS'], 'RESN must cover ERRS..REGION'
    return a, sym, len(offs)


LOADER = """
        LDA #<IMG
        STA $06
        LDA #>IMG
        STA $07
        STZ $EB
        LDA #$10
        STA $EC
        LDX #$10
        LDY #0
LL:     LDA ($06),Y
        STA ($EB),Y
        INY
        BNE LL
        INC $07
        INC $EC
        DEX
        BNE LL
        JMP $1000
IMG:
"""


class Laser(Sim):
    """A Laser for the checks: VBL flag, speed register, ROM banner behind $C007, scripted keys
    (key, number of $C000 polls to wait first), and an optional fault on data reads."""
    def __init__(s, prog, banner=None, accel=False, fault=None, keys=()):
        super().__init__(prog, 0x2000)
        s.rom = bytearray(0x800)
        if banner:
            s.rom[0x659:0x659 + len(banner) + 3] = b'\x8d\x8d' + bytes(c | 0x80 for c in banner.encode()) + b'\x8d'
        s.accel, s.fault, s.keyq = accel, fault, list(keys)
        s.intcx, s.t, s.speed, s.c074 = False, 0.0, 1.0, []
        for a in (0xFB2F, 0xFE89, 0xFE93):          # INIT, SETKBD, SETVID: nothing to model
            s.main[a] = 0x60

    def rd(s, a):
        if a == 0xC019:
            s.t += 12 / s.speed
            return 0x00 if s.t % 17024 < 2900 else 0x80
        if a == 0xC000:
            if not s.kbd & 0x80 and s.keyq:
                k, w = s.keyq[0]
                if w > 0: s.keyq[0] = (k, w - 1)
                else: s.keyq.pop(0); s.kbd = k | 0x80
            return s.kbd
        if a == 0xC010: s.kbd &= 0x7F; return 0
        if 0xC800 <= a < 0xD000: return s.rom[a - 0xC800] if s.intcx else 0
        if 0xC000 <= a < 0xC100: return 0
        v = s.main[a]
        return s.fault(s, a, v) if s.fault else v

    def wr(s, a, v):
        if a == 0xC007: s.intcx = True; return
        if a == 0xC006: s.intcx = False; return
        if a == 0xC074:
            s.c074.append(v)
            s.speed = {0x80: 2.3, 0xC0: 3.6}.get(v, 1.0) if s.accel else 1.0
            return
        if a == 0xC010: s.kbd &= 0x7F; return
        if 0xC000 <= a < 0xC100: return
        s.main[a] = v


def run(prog, sym, limit=40_000_000, **kw):
    m = Laser(prog, **kw)
    stop = {sym['RESULTWAIT'], sym['RESULTWAIT'] - ORG_A + ORG_B}
    assert m.run(limit=limit, start=0x2000, stop=stop) in stop, 'did not reach the results screen'
    text = ''.join(m.out)
    before = text[:text.index('RAMDIAG M1  ')]            # the last menu drawn before the run
    menu = before[before.rindex('RAMDIAG M1 (MAIN'):]
    menu = menu[:menu.index('RETURN: START')]
    res = text[text.rindex('RAMDIAG M1  '):]
    for scr in (menu, res):
        for line in scr.split('\r'):
            assert len(line) <= 39, 'line too wide: %r' % line
    return m, menu, res


def frames(menu):
    """The frame counts on the menu."""
    lines = menu.split('\r')
    i = next(k for k, l in enumerate(lines) if l.startswith('FRAME COUNT'))
    line = lines[i + 1] if lines[i].endswith(':') else lines[i].split(':')[1]
    return [int(x) for x in re.findall(r'\d+', line)]


def near(counts, speeds):
    return all(abs(c - 17024 / 12 * f) <= 2 for c, f in zip(counts, speeds)) and len(counts) == len(speeds)


def row(res, name):
    line = next(l for l in res.split('\r') if l.startswith(name))
    return line[13:].split()


def stuck(addr_lo, addr_hi, and_mask=0xFF, or_mask=0, speeds=None):
    def f(m, a, v):
        if addr_lo <= a < addr_hi and (speeds is None or m.speed in speeds):
            return (v & and_mask) | or_mask
        return v
    return f


def checks(prog, img, sym, loader_len):
    def small(p):                                     # shrink the regions so the model runs fast
        p = bytearray(p)
        o = loader_len + sym['RLO'] - ORG_A
        p[o:o + 2] = bytes((0x3E, 0x0E))             # A: $3E00-$43FF, B: $0E00-$21FF (includes slot A)
        o = loader_len + sym['RHI'] - ORG_A
        p[o:o + 2] = bytes((0x44, 0x22))
        return bytes(p)
    small_prog = small(prog)
    T, L, S, CR = ord('T'), ord('L'), ord('S'), 0x0D

    # 1. Original Laser 128, ROM 2.7X, full regions, quick only, loop off: no errors, no $C074 writes.
    m, menu, res = run(prog, sym, banner='LASER 128 ROM Version 2.7X', keys=[(T, 0), (L, 0), (CR, 0)])
    assert 'ORIGINAL LASER 128' in menu and 'ROM VERSION 2.7X' in menu, menu
    assert '(NO SPEED CONTROL)' in menu and near(frames(menu), [1]), menu
    assert m.c074 == [], m.c074
    assert 'MAIN U65  0-3' in res and 'MAIN U66  4-7' in res and 'NO ERRORS' in res and 'DONE.' in res, res
    assert row(res, 'MAIN U65') == ['0'] and 'PASS 1 QUICK' in res, res
    print('  original 2.7X: detection, full-range quick pass, no errors, no speed writes')

    # 2. 128EX, ROM 6.0X: bit 5 reads 0 at 3.6 MHz in $4000-$40FF. Quick then full, loop off.
    m, menu, res = run(small_prog, sym, banner='LASER 128 ROM Version 6.0X', accel=True,
                       fault=stuck(0x4000, 0x4100, and_mask=0xDF, speeds=(3.6,)), keys=[(L, 0), (CR, 0)])
    assert 'LASER 128EX' in menu and 'ACCELERATOR: YES' in menu, menu
    assert near(frames(menu), [1, 1, 2.3, 3.6]), menu
    assert m.c074[:5] == [0x00, 0x40, 0x80, 0xC0, 0x00], m.c074
    assert set(m.c074[5:]) == {0x00, 0x80, 0xC0}, m.c074
    assert row(res, 'MAIN U8 ') == ['0', '0', '0'], res
    u9 = row(res, 'MAIN U9 ')
    assert u9[:2] == ['0', '0'] and int(u9[2]) > 0, res
    assert 'FAILED BITS: $20' in res and 'FIRST $40' in res and '3.6 MHZ WROTE' in res, res
    assert 'PASS 2 FULL' in res and 'DONE.' in res, res
    print('  128EX 6.0X: accelerator found; bit 5 at 3.6 MHz only -> U9 (4-7), 3.6 MHz column only')

    # 3. New Laser 128 (6.0X, no accelerator): bit 1 stuck high in page $0F (region B, below slot A).
    m, menu, res = run(small_prog, sym, banner='LASER 128 ROM Version 6.0X', accel=False,
                       fault=stuck(0x0F00, 0x1000, or_mask=0x02), keys=[(T, 0), (L, 0), (CR, 0)])
    assert 'NEW LASER 128' in menu and 'ACCELERATOR: NO' in menu and near(frames(menu), [1, 1, 1, 1]), menu
    assert set(m.c074[4:]) <= {0x00}, m.c074      # tests never select a speed
    assert int(row(res, 'MAIN U36')[0]) > 0 and row(res, 'MAIN U35') == ['0'], res
    assert 'CHIP            1 MHZ\r' in res and 'FAILED BITS: $02' in res and 'FIRST $0F' in res, res
    print('  New Laser 128: no accelerator, 1 MHz only; bit 1 in region B -> U36 (0-3)')

    # 4. EX/2 (6.1X): 3.6 MHz only (S three times), quick only, loop off.
    m, menu, res = run(small_prog, sym, banner='LASER 128EX/2 ROM Version 6.1X', accel=True,
                       keys=[(S, 0), (S, 0), (S, 0), (T, 0), (L, 0), (CR, 0)])
    assert 'LASER 128EX/2' in menu and 'S  SPEEDS: 3.6 MHZ' in menu, menu
    assert row(res, 'MAIN U8?') == ['-', '-', '0'], res
    assert set(m.c074[5:]) == {0x00, 0xC0}, m.c074
    print('  EX/2 6.1X: speed menu, 3.6 MHz only')

    # 5. Loop mode, stopped by a key after 400 page checks.
    m, menu, res = run(small_prog, sym, banner='LASER 128 ROM Version 6.0X', accel=True,
                       keys=[(CR, 0), (ord(' '), 400)])
    assert 'STOPPED.' in res and 'NO ERRORS' in res, res
    print('  loop mode: a key stops it (%s)' % res.split('\r')[1].strip())

    # 6. Address decoding: page $41 reads page $40 (an address line stuck). Quick pass catches it.
    def alias(mm, a, v):
        return mm.main[a - 0x100] if 0x4100 <= a < 0x4200 else v
    m, menu, res = run(small_prog, sym, banner='LASER 128 ROM Version 2.7', fault=alias,
                       keys=[(T, 0), (L, 0), (CR, 0)])
    # Pages $40 and $41 differ in address bit 8, so the pattern (low ^ high ^ seed) differs in data bit 0.
    assert row(res, 'MAIN U65') == ['256'] and row(res, 'MAIN U66') == ['0'], res
    assert 'FAILED BITS: $01' in res and 'FIRST $4100' in res, res
    print('  address fault (page $41 reads $40): caught by the quick pass (bit 0, all 256 bytes)')

    # 7. Unknown ROM (no banner): no speed writes, no chip names.
    m, menu, res = run(small_prog, sym, keys=[(T, 0), (L, 0), (CR, 0)])
    assert 'UNKNOWN MODEL' in menu and 'ROM VERSION ?' in menu and m.c074 == [], menu
    print('  unknown ROM: no speed writes')
    return res


def main():
    img, sym, nrel = assemble_image()
    loader, lsym = asm65.assemble(LOADER, 0x2000)
    prog = loader + img
    print('RAMDIAG: image %d bytes ($1000-$%04X), %d relocated bytes, file %d bytes'
          % (len(img), 0x1000 + len(img) - 1, nrel, len(prog)))
    res = checks(prog, img, sym, len(loader))
    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, 'RAMDIAG.SYSTEM'), 'wb').write(prog)
    disk = prodisk.boot_image('RAMDIAG', [], sys_first=[('RAMDIAG.SYSTEM', 0xFF, 0x2000, prog)])
    open(os.path.join(d, 'RAMDIAG.po'), 'wb').write(disk)
    print('model checks passed; wrote dist/RAMDIAG.po  CRC32 %08x' % zlib.crc32(disk))
    print('\n'.join('  | ' + l for l in res.split('\r')))


if __name__ == '__main__':
    main()
