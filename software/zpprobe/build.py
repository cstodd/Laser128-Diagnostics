#!/usr/bin/env python3
"""Build ZPPROBE 5: a one-screen probe of zero page against control pages on the 128EX (see zpprobe.s).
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


def lib():
    """RAMDIAG's screen, number, key and frame-timing routines, plus the zero-page names they use."""
    rd = open(os.path.join(SW, 'ramdiag', 'ramdiag.s')).read()
    return ZP + (block(rd, 'HOME:', 'PH1:') + block(rd, 'PRINTI:', 'PI3:') + '        PHA\n        LDA PP\n        PHA\n        RTS\n'
           + block(rd, 'PRDEC:', 'PD5:') + '        CPX #5\n        BNE PD1\n        RTS\n'
           + block(rd, 'GETKEY:', 'GK1:')
           + block(rd, 'FRAME:', 'FTO:') + '        STA NUM\n        STA NUM+1\n        RTS\n'
           + block(rd, 'ROWLO:', 'ROWLO:') + block(rd, '        .byte $50,$D0', '        .byte $50,$D0')
           + block(rd, 'ROWHI:', 'ROWHI:') + '        .byte $04,$04,$05,$05,$06,$06,$07,$07\n'
           + block(rd, 'DLO:', 'DHI:'))

ZP = 'SCRP = $E0\nPP = $EB\nNUM = $CE\nT0 = $E3\nT2 = $D7\nPADF = $FE\n'


def source():
    l = lib()
    return ZP + open(os.path.join(HERE, 'zpprobe.s')).read() + l[len(ZP):]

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
    print('ZPPROBE 5: %d bytes at $A000-$%04X (file %d bytes)' % (len(img), ORG + len(img) - 1, len(code)))

    def run(fault=None):
        p = bytearray(code)
        p[len(loader) + sym['NRUNS'] - ORG] = 2            # 2 runs per line in the model (50 on the machine)
        m = rb.Laser(bytes(p), banner=None, accel=True, fault=fault)
        m.putc = {sym['COUT']}
        m.stops[sym['WAITK']] = bytes(img[sym['WAITK'] - ORG:sym['WAITK'] - ORG + 3])
        try:
            m.run(limit=40_000_000, start=0x2000)
            raise AssertionError('did not finish')
        except rb.Done:
            pass
        text = ''.join(m.out)
        for line in text.split('\r'):
            assert len(line) <= 39, line
        rows = [l for l in text.split('\r') if re.match(r'[0-9A-F]{2} (ABS|ZP)', l)]
        assert len(rows) == 16, text
        return m, [r.split() for r in rows], rows

    # clean: no failed runs anywhere
    m, rows, raw = run()
    assert all(f[6] == '0' and f[7] == '0' for f in rows), raw
    # page 0 reads $00 from $74 up at 3.6 MHz only: line 2 (absolute,X, the model's fault hook sees those reads)
    # fails every run; the re-read at 1 MHz is right, so R
    def zero_from_74(mm, b, k, a, v):
        return 0 if b == 0 and k == 0 and 0x74 <= a < 0x100 and mm.speed == 3.6 else v
    m, rows, raw = run(zero_from_74)
    hit = [i for i, f in enumerate(rows) if f[6] != '0']
    assert hit == [1, 3, 11], raw                      # absolute,X page 0 at 3.6 MHz (lines 2, 4, 12)
    for i in hit:
        assert rows[i][6:] == ['2', rows[i][7], '$74', '00', 'R'] and rows[i][7] in ('278', '280'), raw[i]
    # $0080 stuck at $00 at every speed: line 2 fails, and the re-read at 1 MHz is still wrong, so W
    def stuck80(mm, b, k, a, v):
        return 0 if b == 0 and k == 0 and a == 0x80 else v
    m, rows, raw = run(stuck80)
    assert rows[1][6:] == ['2', '2', '$80', '00', 'W'] and rows[15][6:] == ['2', '2', '$80', '00', 'W'], raw
    print('  model checks passed: clean; a 3.6-MHz-only read fault -> R; a stuck byte -> W')
    print('  (the model\'s zero page,X reads bypass its fault hook, so those lines are checked only when clean)')
    print('\n'.join('  | ' + r for r in raw))
    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    disk = prodisk.boot_image('ZPPROBE', [], sys_first=[('ZPPROBE.SYSTEM', 0xFF, 0x2000, code)])
    open(os.path.join(d, 'ZPPROBE.po'), 'wb').write(disk)
    print('wrote dist/ZPPROBE.po  CRC32 %08x' % zlib.crc32(disk))


if __name__ == '__main__':
    main()
