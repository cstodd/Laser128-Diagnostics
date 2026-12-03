#!/usr/bin/env python3
"""Build ZPHUNT (ZPPROBE 4): repeat the failing zero-page case until it fails, then list every byte that changed
in main RAM, this program, both language-card banks and aux zero page/stack (see zphunt.s).
Run from anywhere: python3 software/zphunt/build.py. Writes dist/ZPHUNT.po (reproducible).

Uses ZPPROBE's build for RAMDIAG's screen routines and the loader to $A000, and RAMDIAG's model Laser for the
checks (logic only). The model can't lose a write by itself, so the checks intercept the zero page,X store in the
failing loop: on a chosen attempt, from offset $D4, the write is undone and its value put somewhere else.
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
ORG = zb.ORG


def main():
    rd = open(os.path.join(SW, 'ramdiag', 'ramdiag.s')).read()
    src = (zb.ZP + open(os.path.join(HERE, 'zphunt.s')).read()     # the program first: the loader jumps to $A000
           + zb.lib()[len(zb.ZP):] + zb.block(rd, 'PRNTH:', 'PN4:'))
    assert asm65.assemble(src, ORG)[1]['START'] == ORG
    img, sym = asm65.assemble(src, ORG)
    assert len(img) <= 0x800, 'ZPHUNT must fit $A000-$A7FF (its copy is 8 pages)'
    loader, _ = asm65.assemble('NPAGES = %d\n' % ((len(img) + 255) // 256) + zb.LOADER, 0x2000)
    code = loader + img
    print('ZPHUNT: %d bytes at $A000-$%04X (file %d bytes)' % (len(img), ORG + len(img) - 1, len(code)))
    sta = sym['AT9'] + 3                               # STA $00,X in the zero page,X write loop
    assert img[sta - ORG] == 0x95 and img[sta - ORG + 2] == 0xE8, 'expected STA zp,X then INX at AT9+3'

    def run(redirect=None, maxatt=3):
        """redirect = (attempt, function(m, x, value)) moves lost writes; None = no failure."""
        p = bytearray(code)
        p[len(loader) + sym['MAXDEF'] - ORG] = maxatt
        m = rb.Laser(bytes(p), banner=None, accel=True)
        m.putc = {sym['COUT']}
        m.stops[sym['WAITK']] = bytes(img[sym['WAITK'] - ORG:sym['WAITK'] - ORG + 3])
        orig = m.code
        state = {}
        def code_hook(pc):
            if redirect and pc == sta:
                state['x'] = m.x
                state['old'] = m.main[m.x]
            elif redirect and pc == sta + 2 and 'x' in state:
                x = state.pop('x')
                att = m.main[sym['ATT']]  # (an equate: $9601)
                if att == redirect[0] and x >= 0xD4 and m.speed == 3.6:
                    v = m.main[x]
                    m.main[x] = state['old']           # the write didn't land here...
                    redirect[1](m, x, v)               # ...but there
            return orig(pc)
        m.code = code_hook
        try:
            m.run(limit=40_000_000, start=0x2000)
            raise AssertionError('did not finish')
        except rb.Done:
            pass
        text = ''.join(m.out)
        for line in text.split('\r'):
            assert len(line) <= 39, line
        return m, text

    m, text = run()
    assert 'NO FAILURE IN 255 ATTEMPTS.' in text, text      # (3 in the model)
    m, text = run((2, lambda mm, x, v: mm.main.__setitem__(0x5000 + x, v)))
    assert 'ATTEMPT 2 FAILED: PAGE 0 $D4-$FF' in text, text
    assert re.search(r'MAIN 44\b', text) and 'MAIN $50D4=8E' in text and 'MAIN $50D5=8F' in text, text
    assert re.search(r'CODE 0\b', text) and re.search(r'AUX  0\b', text), text
    m, text = run((3, lambda mm, x, v: mm.aux.__setitem__(x, v)))
    assert 'ATTEMPT 3 FAILED' in text and re.search(r'AUX  44\b', text) and 'AUX  $00D4=8E' in text, text
    m, text = run((2, lambda mm, x, v: mm.main.__setitem__(0xA700 + x, v)))
    assert re.search(r'CODE 44\b', text) and 'CODE $A7D4=8E' in text, text
    assert m.main[0xA7D4:0xA800] == m.main[0x9FD4:0xA000], 'program area not restored'
    print('  model checks passed: no failure; lost writes found in main ($50D4=8E ...), in the program area')
    print('  ($A7D4=8E ..., then restored from the copy) and in aux zero page')
    print('\n'.join('  | ' + l for l in text.split('\r')[-16:]))
    d = os.path.join(HERE, 'dist'); os.makedirs(d, exist_ok=True)
    disk = prodisk.boot_image('ZPHUNT', [], sys_first=[('ZPHUNT.SYSTEM', 0xFF, 0x2000, code)])
    open(os.path.join(d, 'ZPHUNT.po'), 'wb').write(disk)
    print('wrote dist/ZPHUNT.po  CRC32 %08x' % zlib.crc32(disk))


if __name__ == '__main__':
    main()
