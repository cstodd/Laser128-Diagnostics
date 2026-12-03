#!/usr/bin/env python3
"""Build ZPPROBE 2: a one-screen probe of zero page against control pages on the 128EX (see zpprobe.s).
The program runs at $A000 (like RAMDIAG's slot B); the file starts with a loader that copies it there.
Run from anywhere: python3 software/zpprobe/build.py. Writes dist/ZPPROBE.po (reproducible).

The screen routines are copied at build time from ../ramdiag/ramdiag.s (HOME to PRHEX, PRINTI, PRDEC, GETKEY and
their tables), so both programs share one source. Model checks (logic only) use RAMDIAG's model Laser.
"""
import importlib.util, os, re, sys, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
SW = os.path.join(HERE, '..')
sys.path.insert(0, SW)
import asm65, prodisk

spec = importlib.util.spec_from_file_location('ramdiag_build', os.path.join(SW, 'ramdiag', 'build.py'))
rb = importlib.util.module_from_spec(spec); spec.loader.exec_module(rb)


def block(src, first, last):
    """Lines from the one starting with label `first` up to and including the one starting with `last`."""
    lines = src.splitlines()
    i = next(k for k, l in enumerate(lines) if l.startswith(first))
    j = next(k for k in range(i, len(lines)) if lines[k].startswith(last))
    return '\n'.join(lines[i:j + 1]) + '\n'


def source():
    rd = open(os.path.join(SW, 'ramdiag', 'ramdiag.s')).read()
    lib = (block(rd, 'HOME:', 'PH1:') + block(rd, 'PRINTI:', 'PI3:') + '        PHA\n        LDA PP\n        PHA\n        RTS\n'
           + block(rd, 'PRDEC:', 'PD5:') + '        CPX #5\n        BNE PD1\n        RTS\n'
           + block(rd, 'GETKEY:', 'GK1:')
           + block(rd, 'FRAME:', 'FTO:') + '        STA NUM\n        STA NUM+1\n        RTS\n'
           + block(rd, 'ROWLO:', 'ROWLO:') + block(rd, '        .byte $50,$D0', '        .byte $50,$D0')
           + block(rd, 'ROWHI:', 'ROWHI:') + '        .byte $04,$04,$05,$05,$06,$06,$07,$07\n'
           + block(rd, 'DLO:', 'DHI:'))
    zp = ('SCRP = $E0\nPP = $EB\nNUM = $CE\nT0 = $E3\nT2 = $D7\nPADF = $FE\n')
    src = zp + open(os.path.join(HERE, 'zpprobe.s')).read() + lib
    return src

ORG = 0xA000
LOADER = '''
        LDA #<IMG
        STA $06
        LDA #>IMG
        STA $07
        STZ $EB
        LDA #$A0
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
        JMP $A000
IMG:
'''


def main():
    img, sym = asm65.assemble(source(), ORG)
    loader, _ = asm65.assemble('NPAGES = %d\n' % ((len(img) + 255) // 256) + LOADER, 0x2000)
    code = loader + img
    for need in ('HOME', 'COUT', 'CROUT', 'PRBYTE', 'PRINTI', 'PRDEC', 'GETKEY', 'ROWLO', 'ROWHI', 'DLO'):
        assert need in sym, need
    print('ZPPROBE 2: %d bytes at $A000-$%04X (file %d bytes)' % (len(img), ORG + len(img) - 1, len(code)))

    def run(fault=None):
        m = rb.Laser(code, banner=None, accel=True, fault=fault)
        m.putc = {sym['COUT']}
        m.stops[sym['WAITK']] = bytes(img[sym['WAITK'] - ORG:sym['WAITK'] - ORG + 3])
        try:
            m.run(limit=20_000_000, start=0x2000)
            raise AssertionError('did not finish')
        except rb.Done:
            pass
        text = ''.join(m.out)
        for line in text.split('\r'):
            assert len(line) <= 39, line
        rows = [l for l in text.split('\r') if re.match(r'[0-9A-F]{2} (ABS|ZP)', l)]
        assert len(rows) == 11, text
        frames = [int(x) for x in re.findall(r'\d+', text.split('$0074=2E AND $0074=FF:')[1].split('\r')[0])]
        return m, rows, frames

    # clean machine: no errors anywhere; 1 MHz for the first probe only
    m, rows, frames = run()
    assert all(r.split()[6] == '0' for r in rows), rows
    assert len(frames) == 3 and all(abs(f - 17024 / 12 * 3.6) <= 3 for f in frames), frames
    # page 0 reads $00 from $0074 up at 3.6 MHz: the 3.6 MHz page-0 rows show it, the others don't
    def zero_from_74(mm, b, k, a, v):
        return 0 if b == 0 and k == 0 and 0x74 <= a < 0x100 and mm.speed == 3.6 else v
    m, rows, frames = run(zero_from_74)
    for i, r in enumerate(rows):
        f = r.split()
        if i in (1, 2, 3, 4, 5):
            assert f[6] in ('139', '140') and f[7:9] == ['$74-$FF', '00'], r   # 139: offset seed is meant to hold $00
        else:
            assert f[6] == '0', r
    print('  model checks passed: clean (frame counts at 3.6 MHz unchanged by writes to $0074 in the model);')
    print('  page 0 reading $00 from $74 up at 3.6 MHz shows in the absolute,X page-0 lines at 3.6 MHz only')
    print('  (zero page,X reads bypass the model\'s fault hook, so that line is checked only when clean)')
    print('\n'.join('  | ' + r for r in rows))
    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    disk = prodisk.boot_image('ZPPROBE', [], sys_first=[('ZPPROBE.SYSTEM', 0xFF, 0x2000, code)])
    open(os.path.join(d, 'ZPPROBE.po'), 'wb').write(disk)
    print('wrote dist/ZPPROBE.po  CRC32 %08x' % zlib.crc32(disk))


if __name__ == '__main__':
    main()
