"""Build C019TEST.po: a bootable ProDOS disk that checks whether $C019 behaves like a vertical-blank flag.

Run from the repository root: python3 software/c019test/build.py
Boots ProDOS 2.4 -> BASIC.SYSTEM -> STARTUP, which runs C019TEST (Applesoft, c019test.bas).
"""
import os, re, sys, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import prodisk

src = open(os.path.join(HERE, 'c019test.bas')).read()
prog = prodisk.tokenize(src)

# Checks (logic only): the listing survives a tokenize/detokenize round trip, and every PRINTed string
# fits a 40-column screen.
back = prodisk.detokenize(prog)
norm = lambda s: re.sub(r'\s+', '', s.upper())
for a, b in zip(src.strip().splitlines(), back.splitlines()):
    assert norm(a) == norm(b), (a, b)
assert len(src.strip().splitlines()) == len(back.splitlines())
for line in src.splitlines():
    for s in re.findall(r'"([^"]*)"', line):
        assert len(s) <= 40, s
# The PRINT on line 80 with its numbers at their widest: "RUN 3: BIT 7 HIGH 3000 OF 3000 (100%)"
assert len("RUN 3: BIT 7 HIGH 3000 OF 3000 (100%)") <= 40

img = prodisk.boot_image('C019TEST', [('C019TEST', 0xFC, 0x0801, prog)],
                         startup='10 PRINT CHR$(4)"RUN C019TEST"')
os.makedirs(os.path.join(HERE, 'dist'), exist_ok=True)
out = os.path.join(HERE, 'dist', 'C019TEST.po')
open(out, 'wb').write(img)
print('wrote %s  %d bytes  CRC32 %08x' % (os.path.relpath(out), len(img), zlib.crc32(img)))
