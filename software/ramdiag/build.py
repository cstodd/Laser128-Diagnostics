#!/usr/bin/env python3
"""Build RAMDIAG (milestone 2): assemble the kernel at $D000, the program at $1000 and $A000, make the
relocation table, run the model checks, write dist/RAMDIAG.SYSTEM and dist/RAMDIAG.po.
Run from anywhere: python3 software/ramdiag/build.py

Model checks are logic only (sim65): no real timing, bank decoding or video. The model Laser has //e memory
switching (RAMRD, RAMWRT, ALTZP, the language card with its two $D000 banks), a VBL flag modelled as
17,024-cycle frames low for 17% of each (time advances 12 cycles / speed per $C019 read), a synthetic ROM
banner in the $C800 window, scripted keys, and faults injected on data reads or on instruction fetches.
"""
import os, re, sys, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import asm65, prodisk
from sim65 import Sim

ORG_A, ORG_B, ORG_K = 0x1000, 0xA000, 0xD000
SLOT = 0x2000                                         # bytes per slot


def rd_src(name):
    src = open(os.path.join(HERE, name)).read()
    return re.sub(r'\.res\s+(\d+)', lambda m: '.byte ' + ','.join(['0'] * int(m.group(1))), src)


def byte_lines(data):
    return ''.join('        .byte ' + ','.join('$%02X' % b for b in data[i:i + 16]) + '\n'
                   for i in range(0, len(data), 16))


def assemble():
    zp, eng = rd_src('zp.s'), rd_src('engine.s')
    kimg, ksym = asm65.assemble(zp + rd_src('kernel.s') + eng, ORG_K)
    assert ksym['KENTRY'] == ORG_K
    kpages = (len(kimg) + 255) // 256
    src = zp + 'KPAGES = %d\n' % kpages + rd_src('ramdiag.s') + eng + 'KIMG:\n' + byte_lines(kimg)
    offs = []
    for _ in range(4):
        tab = 'RTAB:\n' + ''.join('        .word $%04X\n' % o for o in offs) + '        .word $FFFF\n'
        a, sym = asm65.assemble(src + tab, ORG_A)
        b, _ = asm65.assemble(src + tab, ORG_B)
        assert len(a) == len(b)
        new = [i for i in range(len(a)) if a[i] != b[i]]
        for i in new:
            assert (b[i] - a[i]) & 0xFF == (ORG_B - ORG_A) >> 8, 'offset %04X differs by more than a page' % i
        if new == offs:
            break
        offs = new
    else:
        raise RuntimeError('relocation table did not settle')
    assert len(a) <= SLOT, 'image is %d bytes, over 8K' % len(a)
    assert sym['BASE'] == ORG_A
    assert sym['RESN'] == sym['RESEND'] - sym['ERRS'], 'RESN must cover ERRS..STOPF'
    assert sym['ZFX'] - sym['ZBLK'] == 10 and sym['ZLOG'] - sym['ZBLK'] == 14 and sym['MI'] - sym['ZBLK'] == 34
    return a, sym, len(offs), kimg


# The file: JMP to the loader; the image, padded to 8K; the loader. The loader sits above $3FFF so that
# copying the image down to $1000-$2FFF can't overwrite it (the image source starts at $2003).
HDR = 3
LOADER_ORG = 0x2000 + HDR + SLOT
LOADER = """
        LDA #$03
        STA $06
        LDA #$20
        STA $07
        STZ $EB
        LDA #$10
        STA $EC
        LDX #$20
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
"""


class Done(Exception):
    pass


class Laser(Sim):
    """A Laser for the checks. Memory: main and aux 64K (pages 0-$BF), language-card RAM per bank (main/aux)
    for $D000 bank 1, $D000 bank 2 and $E000-$FFFF; ROM reads come from 'main' above $C000 (stubs only).
    fault(m, bank, lc, a, v) -> v alters data reads; ffault(m, bank, lc, pc, mem) -> mem alters fetches.
    bank: 0 main, 1 aux; lc: 0 not language card, 1 / 2 $D000 bank, 3 $E000-$FFFF."""
    def __init__(s, prog, banner=None, accel=False, fault=None, ffault=None, keys=()):
        super().__init__(prog, 0x2000)
        s.rom = bytearray(0x800)
        if banner:
            s.rom[0x659:0x659 + len(banner) + 3] = b'\x8d\x8d' + bytes(c | 0x80 for c in banner.encode()) + b'\x8d'
        s.accel, s.fault, s.ffault, s.keyq = accel, fault, ffault, list(keys)
        s.intcx, s.t, s.speed, s.c074 = False, 0.0, 1.0, []
        s.ramrd = s.ramwrt = s.altzp = False
        s.stops = {}
        s.after_keys = []
        s.putc = set()
        s.lcread, s.lcwrite, s.lcbank, s.prewrite = False, False, 2, False
        s.lc = {(b, k): bytearray(65536) for b in (0, 1) for k in (1, 2, 3)}

    def where(s, a, write=False):
        """(memory, bank, lc) for a data access to a < $C000 or >= $D000; memory None = ROM / no write."""
        if a < 0x200:
            b = 1 if s.altzp else 0
        elif a < 0xC000:
            b = 1 if (s.ramwrt if write else s.ramrd) else 0
        else:
            b = 1 if s.altzp else 0
            k = 3 if a >= 0xE000 else s.lcbank
            if (s.lcwrite if write else s.lcread):
                return s.lc[(b, k)], b, k
            return (None if write else s.main), b, k
        return (s.aux if b else s.main), b, 0

    def zpm(s): return s.aux if s.altzp else s.main

    def code(s, pc):
        if pc in s.putc:                            # RAMDIAG's own COUT: log the character too
            s.out.append('\r' if s.a == 0x8D else chr(s.a & 0x7F))
        mem, b, k = s.where(pc)
        if pc in s.stops and bytes(mem[pc:pc + 3]) == s.stops[pc]:
            if not s.after_keys:
                raise Done(pc)
            s.keyq += s.after_keys                  # keys for the results screen, then stop next time
            s.after_keys = []                          # only when RESULTWAIT's own code is there (the
        return s.ffault(s, b, k, pc, mem) if s.ffault else mem   # execution test runs code in old slots)

    def lcswitch(s, a, write):
        x = a & 0x0F
        s.lcbank = 1 if x & 8 else 2
        s.lcread = (x & 3) in (0, 3)
        if x & 1:
            if not write and s.prewrite: s.lcwrite = True
            s.prewrite = not write
        else:
            s.lcwrite = s.prewrite = False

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
        if 0xC080 <= a < 0xC090: s.lcswitch(a, False); return 0
        if 0xC000 <= a < 0xC100: return 0
        if 0xC100 <= a < 0xD000: return s.rom[a - 0xC800] if s.intcx and a >= 0xC800 else 0
        mem, b, k = s.where(a)
        v = mem[a]
        return s.fault(s, b, k, a, v) if s.fault else v

    def wr(s, a, v):
        if 0xC000 <= a < 0xC100:
            sw = {0xC002: ('ramrd', False), 0xC003: ('ramrd', True), 0xC004: ('ramwrt', False),
                  0xC005: ('ramwrt', True), 0xC008: ('altzp', False), 0xC009: ('altzp', True),
                  0xC006: ('intcx', False), 0xC007: ('intcx', True)}.get(a)
            if sw: setattr(s, sw[0], sw[1])
            elif a == 0xC074:
                s.c074.append(v)
                s.speed = {0x80: 2.3, 0xC0: 3.6}.get(v, 1.0) if s.accel else 1.0
            elif a == 0xC010: s.kbd &= 0x7F
            elif 0xC080 <= a < 0xC090: s.lcswitch(a, True)
            return
        if 0xC100 <= a < 0xD000: return
        mem, b, k = s.where(a, write=True)
        if mem is not None: mem[a] = v


def run(prog, sym, limit=60_000_000, after_keys=(), **kw):
    m = Laser(prog, **kw)
    m.after_keys = [(k, 0) for k in after_keys]
    m.putc = {sym['COUT'], sym['COUT'] - ORG_A + ORG_B}
    o = HDR + sym['RESULTWAIT'] - ORG_A
    for slot in (ORG_A, ORG_B):                       # JSR GETKEY, relocated for that slot
        m.stops[sym['RESULTWAIT'] - ORG_A + slot] = bytes((prog[o], prog[o + 1], prog[o + 2] + ((slot - ORG_A) >> 8)))
    try:
        m.run(limit=limit, start=0x2000)
        raise AssertionError('did not reach the results screen')
    except Done:
        pass
    text = ''.join(m.out)
    before = text[:text.index('RAMDIAG M3  ')]            # the last menu drawn before the run
    menu = before[before.rindex('RAMDIAG M3'):]
    menu = menu[:menu.index('RETURN: START')]
    res = text[text.rindex('RAMDIAG M3  '):]
    for scr in (menu, res):
        for line in scr.split('\r'):
            assert len(line) <= 39, 'line too wide: %r' % line
    # the text page holds exactly the final screen
    rows = []
    for r in range(24):
        a = 0x400 + (r & 7) * 0x80 + (r >> 3) * 0x28
        rows.append(bytes(c & 0x7F for c in m.main[a:a + 40]).decode().rstrip())
    want = res.split('\r')
    want += [''] * (24 - len(want))
    assert rows == [w.rstrip() for w in want[:24]], (rows, want)
    # every region's status line was shown (each region ran at least once)
    for name in ('MAIN $3000-$BFFF', 'MAIN $0800-$9FFF', 'MAIN $0200-$07FF', 'MAIN LANGUAGE CARD', 'MAIN $0000-$01FF',
                 'AUX $0000-$01FF', 'AUX LANGUAGE CARD', 'AUX $0200-$BFFF'):
        assert name in text or 'STOPPED' in res, name
    return m, menu, res


def frames(menu):
    lines = menu.split('\r')
    i = next(k for k, l in enumerate(lines) if l.startswith('FRAME COUNT'))
    line = lines[i + 1] if lines[i].endswith(':') else lines[i].split(':')[1]
    return [int(x) for x in re.findall(r'\d+', line)]


def near(counts, speeds):
    return len(counts) == len(speeds) and all(abs(c - 17024 / 12 * f) <= 2 for c, f in zip(counts, speeds))


def diag(res):
    """The diagnosis lines, joined with ' / '."""
    lines = res.split('\r')
    i = next(k for k, l in enumerate(lines) if l.startswith('DIAGNOSIS'))
    out = []
    for l in lines[i:]:
        if not l:
            break
        out.append(l)
    return ' / '.join(out)


def row(res, name):
    line = next(l for l in res.split('\r') if l.startswith(name))
    return line[13:].split()


def nums(res, name):
    return [0 if x == '-' else int(x) for x in row(res, name)]


def stuck(bank, lo, hi, and_mask=0xFF, or_mask=0, speeds=None, lc=None):
    def f(m, b, k, a, v):
        if b == bank and lo <= a < hi and (lc is None or k == lc) and (speeds is None or m.speed in speeds):
            return (v & and_mask) | or_mask
        return v
    return f


def fetch_flip(bank, page, bit, speed):
    """Instruction fetches from one page read one bit flipped in the operand bytes (odd offsets)."""
    def f(m, b, k, pc, mem):
        if b == bank and pc >> 8 == page and m.speed == speed and k == 0:
            mem = bytearray(mem)
            for o in range(1, 254, 2):
                mem[(page << 8) + o] ^= 1 << bit
        return mem
    return f


def chain(*fs):
    def f(m, b, k, a, v):
        for g in fs: v = g(m, b, k, a, v)
        return v
    return f


def chainf(*fs):
    def f(m, b, k, pc, mem):
        for g in fs: mem = g(m, b, k, pc, mem)
        return mem
    return f


def checks(prog, sym, loader_len):
    def small(p):
        """Shrink the regions so the model runs fast: main A $3E-$43, B $0E-$21 (includes slot A), $02-$07,
        language card $D0-$D1 (both banks) and $FE-$FF, aux $40-$45."""
        p = bytearray(p)
        def put(label, vals):
            o = loader_len + sym[label] - ORG_A
            p[o:o + len(vals)] = bytes(vals)
        put('RLO', [0x3E, 0x0E, 0x02, 0, 0, 0, 0, 0x40])
        put('RHI', [0x44, 0x22, 0x08, 0, 0, 0, 0, 0x46])
        put('SUBLO', [0xD0, 0xD0, 0xFE])
        put('SUBHI', [0xD2, 0xD2, 0x00])
        return bytes(p)
    sp = small(prog)
    T, L, S, CR = ord('T'), ord('L'), ord('S'), 0x0D
    EX, EX2 = 'LASER 128 ROM Version 6.0X', 'LASER 128EX/2 ROM Version 6.1X'

    # 1. Original Laser 128, ROM 3.0X, full regions, quick only, loop off: no errors, no $C074 writes.
    m, menu, res = run(prog, sym, banner='LASER 128 ROM Version 3.0X', keys=[(T, 0), (L, 0), (CR, 0)])
    assert 'ORIGINAL LASER 128' in menu and 'ROM VERSION 3.0X' in menu, menu
    assert '(NO SPEED CONTROL)' in menu and near(frames(menu), [1]), menu
    assert m.c074 == [], m.c074
    for r in ('MAIN U65  0-3', 'MAIN U66  4-7', 'AUX  U67  0-3', 'AUX  U68  4-7'):
        assert row(res, r) == ['0'], res
    assert 'NO ERRORS' in res and 'DONE.' in res and 'PASS 1 QUICK' in res, res
    assert diag(res) == 'DIAGNOSIS: NO ERRORS FOUND.', diag(res)
    print('  original 3.0X: detection; all 128K, quick pass, no errors, no speed writes')

    # 2. 128EX: main LC bank 1 bit 0 stuck low (all speeds); aux $4100 bit 6 bad at 2.3 MHz only.
    m, menu, res = run(sp, sym, banner=EX, accel=True, keys=[(L, 0), (CR, 0)],
                       fault=chain(stuck(0, 0xD000, 0xE000, and_mask=0xFE, lc=1),
                                   stuck(1, 0x4100, 0x4200, and_mask=0xBF, speeds=(2.3,))))
    assert 'LASER 128EX' in menu and 'ACCELERATOR: YES' in menu and near(frames(menu), [1, 1, 2.3, 3.6]), menu
    assert m.c074[:5] == [0x00, 0x40, 0x80, 0xC0, 0x00] and set(m.c074[5:]) == {0x00, 0x80, 0xC0}, m.c074
    assert all(n > 0 for n in nums(res, 'MAIN U8 ')) and nums(res, 'MAIN U9 ') == [0, 0, 0], res
    u10 = nums(res, 'AUX  U10')
    assert u10[0] == 0 and u10[1] > 0 and u10[2] == 0 and nums(res, 'AUX  U7 ') == [0, 0, 0], res
    assert 'FAILED BITS: MAIN $01  AUX $40' in res, res
    assert 'FIRST ERROR: MAIN $D0' in res and ' 1 MHZ' in res and 'LC BANK 1' in res, res
    assert 'PASS 2 FULL' in res and 'DONE.' in res and 'WHOLE-BYTE ERRORS: MAIN 0 AUX 0' in res, res
    assert diag(res) == 'DIAGNOSIS: ERRORS AT 1 MHZ TOO / IN SEVERAL CHIPS: SEE THE COUNTS.', diag(res)
    print('  128EX: main LC bank 1 bit 0 -> U8 at every speed (tagged LC BANK 1); aux bit 6 at 2.3 -> U10')

    # 2b. Whole bytes wrong: aux $4300 reads $00 at 3.6 MHz. Then E shows the error log.
    m, menu, res = run(sp, sym, banner=EX, accel=True, keys=[(L, 0), (CR, 0)], after_keys=[ord('E'), CR],
                       fault=stuck(1, 0x4300, 0x4301, and_mask=0x00, speeds=(3.6,)))
    text = ''.join(m.out)
    log = text[text.rindex('ERROR LOG: THE FIRST'):text.rindex('ANY KEY: BACK')]
    lines = [l for l in log.split('\r') if l.startswith(('MAIN', 'AUX'))]
    assert lines and all(l.startswith('AUX  $4300 3.6 MHZ ') for l in lines), log.replace('\r', '\n')
    assert any(' ADDR  W ' in l for l in lines) and any('MARCH' in l for l in lines), log
    for l in log.split('\r'):
        assert len(l) <= 39, l
    whole = int(res.split('WHOLE-BYTE ERRORS: MAIN 0 AUX ')[1].split('\r')[0])
    assert whole > 0 and 'E: ERROR LOG' in res, res
    assert diag(res) == ('DIAGNOSIS: ERRORS ONLY AT 3.6 MHZ / WHOLE BYTES IN AUX: / '
                         'RAM TOO SLOW OR TIMING: TRY -10 RAM.'), diag(res)
    print('  128EX: aux $4300 reads $00 at 3.6 MHz -> %d whole-byte errors; error log (E) lists them' % whole)

    # 3. New Laser 128: main $0080 bit 3 stuck high, aux $0140 (stack) bit 7 stuck low; full, loop off.
    m, menu, res = run(sp, sym, banner=EX, accel=False, keys=[(L, 0), (CR, 0)],
                       fault=chain(stuck(0, 0x0080, 0x0081, or_mask=0x08), stuck(1, 0x0140, 0x0141, and_mask=0x7F)))
    assert 'NEW LASER 128' in menu and 'ACCELERATOR: NO' in menu and near(frames(menu), [1, 1, 1, 1]), menu
    assert set(m.c074[4:]) <= {0x00}, m.c074
    assert nums(res, 'MAIN U36')[0] > 0 and nums(res, 'MAIN U35') == [0], res
    assert nums(res, 'AUX  U40')[0] > 0 and nums(res, 'AUX  U39') == [0], res
    assert 'FAILED BITS: MAIN $08  AUX $80' in res and 'FIRST ERROR: MAIN $0080 1 MHZ' in res, res
    assert 'CHIP            1 MHZ\r' in res, res
    assert diag(res) == 'DIAGNOSIS: ERRORS AT 1 MHZ / IN SEVERAL CHIPS: SEE THE COUNTS.', diag(res)
    print('  New Laser 128: zero page (main bit 3 -> U36) and stack (aux bit 7 -> U40), 1 MHz only')

    # 4. 128EX code fetches: main page $40 operands misread at 3.6 MHz (bit 2), aux page $42 at 2.3 MHz
    #    (bit 4). Data reads are fine, so only the execution test can see these.
    m, menu, res = run(sp, sym, banner=EX, accel=True, keys=[(L, 0), (CR, 0)],
                       ffault=chainf(fetch_flip(0, 0x40, 2, 3.6), fetch_flip(1, 0x42, 4, 2.3)))
    u8 = nums(res, 'MAIN U8 ')
    assert u8[:2] == [0, 0] and u8[2] > 0 and nums(res, 'MAIN U9 ') == [0, 0, 0], res
    u10 = nums(res, 'AUX  U10')
    assert u10[0] == 0 and u10[1] > 0 and u10[2] == 0, res
    assert 'FIRST ERROR: AUX $4200 2.3 MHZ' in res and 'CODE FETCH: WANTED' in res, res
    assert diag(res) == 'DIAGNOSIS: ERRORS ONLY ABOVE 1 MHZ / IN SEVERAL CHIPS: RAM TOO SLOW.', diag(res)
    print('  128EX code fetches: main page $40 at 3.6 -> U8, aux page $42 at 2.3 -> U10 (CODE FETCH)')

    # 5. EX/2: aux language card bank 2 bit 1 stuck at 3.6 MHz; 3.6 MHz only (S three times), loop off.
    m, menu, res = run(sp, sym, banner=EX2, accel=True, keys=[(S, 0), (S, 0), (S, 0), (L, 0), (CR, 0)],
                       fault=stuck(1, 0xD000, 0xE000, or_mask=0x02, speeds=(3.6,), lc=2))
    assert 'LASER 128EX/2' in menu and 'S  SPEEDS: 3.6 MHZ' in menu, menu
    assert row(res, 'MAIN U8?') == ['-', '-', '0'] and int(row(res, 'AUX  U7?')[2]) > 0, res
    assert 'LC BANK 2' in res and 'FIRST ERROR: AUX $D0' in res, res
    assert set(m.c074[5:]) == {0x00, 0xC0}, m.c074
    assert diag(res) == ('DIAGNOSIS: ERRORS (1 MHZ NOT TESTED) / IN AUX U7? ONLY: / '
                         'TEST AT 1 MHZ TOO TO TELL MORE.'), diag(res)
    print('  EX/2: 3.6 MHz only; aux LC bank 2 bit 1 -> U7? (tagged LC BANK 2)')

    # 6. Loop mode, stopped by a key after 400 page checks.
    m, menu, res = run(sp, sym, banner=EX, accel=True, keys=[(CR, 0), (ord(' '), 400)])
    assert 'STOPPED.' in res and 'NO ERRORS' in res, res
    print('  loop mode: a key stops it (%s)' % res.split('\r')[1].strip())

    # 7. Address decoding: main page $41 reads page $40. The quick pass catches it.
    def alias(mm, b, k, a, v):
        return mm.main[a - 0x100] if b == 0 and k == 0 and 0x4100 <= a < 0x4200 else v
    m, menu, res = run(sp, sym, banner='LASER 128 ROM Version 2.7', fault=alias, keys=[(T, 0), (L, 0), (CR, 0)])
    assert row(res, 'MAIN U65') == ['256'] and row(res, 'MAIN U66') == ['0'], res
    assert 'FAILED BITS: MAIN $01  AUX $00' in res and 'FIRST ERROR: MAIN $4100' in res, res
    assert diag(res) == ('DIAGNOSIS: ERRORS AT 1 MHZ / IN MAIN U65 ONLY: / '
                         'REPLACE THAT CHIP (FAILED BITS $01).'), diag(res)
    print('  address fault (page $41 reads $40): caught by the quick pass (bit 0)')

    # 9. Milestone 3: one chip slow at 3.6 MHz only (main $4000 page, bit 5), quick only.
    m, menu, res = run(sp, sym, banner=EX, accel=True, keys=[(T, 0), (L, 0), (CR, 0)],
                       fault=stuck(0, 0x4000, 0x4100, and_mask=0xDF, speeds=(3.6,)))
    assert diag(res) == ('DIAGNOSIS: ERRORS ONLY AT 3.6 MHZ / IN MAIN U9 ONLY: / '
                         'THAT CHIP IS TOO SLOW. TRY A -10 PART.'), diag(res)
    print('  diagnosis: one chip slow at 3.6 MHz -> "IN MAIN U9 ONLY: THAT CHIP IS TOO SLOW"')

    # 10. Whole bytes wrong at every speed in main (a page reads $00): not one chip.
    m, menu, res = run(sp, sym, banner=EX, accel=True, keys=[(T, 0), (L, 0), (CR, 0)],
                       fault=stuck(0, 0x4000, 0x4100, and_mask=0x00))
    assert diag(res) == ('DIAGNOSIS: ERRORS AT 1 MHZ TOO / WHOLE BYTES IN MAIN: / '
                         'NOT ONE CHIP: BUFFER, ADDRESS, CONTROL.'), diag(res)
    print('  diagnosis: whole bytes at every speed -> "NOT ONE CHIP: BUFFER, ADDRESS, CONTROL"')

    # 8. Unknown ROM (no banner): no speed writes, no chip names.
    m, menu, res = run(sp, sym, keys=[(T, 0), (L, 0), (CR, 0)])
    assert 'UNKNOWN MODEL' in menu and 'ROM VERSION ?' in menu and m.c074 == [], menu
    print('  unknown ROM: no speed writes')
    return res


def main():
    img, sym, nrel, kimg = assemble()
    loader, _ = asm65.assemble(LOADER, LOADER_ORG)
    prog = bytes((0x4C, LOADER_ORG & 0xFF, LOADER_ORG >> 8)) + img + bytes(SLOT - len(img)) + loader
    print('RAMDIAG: image %d bytes ($1000-$%04X, kernel %d bytes), %d relocated bytes, file %d bytes'
          % (len(img), ORG_A + len(img) - 1, len(kimg), nrel, len(prog)))
    res = checks(prog, sym, HDR)
    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, 'RAMDIAG.SYSTEM'), 'wb').write(prog)
    disk = prodisk.boot_image('RAMDIAG', [], sys_first=[('RAMDIAG.SYSTEM', 0xFF, 0x2000, prog)])
    open(os.path.join(d, 'RAMDIAG.po'), 'wb').write(disk)
    print('model checks passed; wrote dist/RAMDIAG.po  CRC32 %08x' % zlib.crc32(disk))
    print('\n'.join('  | ' + l for l in res.split('\r')))


if __name__ == '__main__':
    main()
