# Building and checking

Plain Python 3, no other dependencies. Run commands from the repository root.

## Tools
- `software/asm65.py`: `asm65.assemble(source, org)` returns `(bytes, symbols)`. Syntax: `LABEL:`, `NAME = value`,
  `OP operand`, `.byte`, `.word`, `.aschi "text"` (high-bit ASCII). Expressions: `$hex`, decimal, labels, `+`/`-`,
  `<`/`>`. No macros, no unnamed labels.
- `software/sim65.py`: `Sim(code, org)`; subclass and override `rd()`/`wr()` to model soft switches and faults.
  It traps HOME, COUT, PRBYTE, CROUT and RDKEY. Not every 65C02 opcode is modelled; it stops with "opcode xx not
  modelled": add it (and check the other repos' builds still reproduce, since the file is shared in spirit with
  Laser128-ROMHacks). **Logic only:** no timing, no real bank decoding.
- `software/prodisk.py`: `boot_image(volname, files, run=None, startup=None, sys_first=())` makes a bootable 140K
  ProDOS 2.4 image; `files` are `(name, type, aux, data)`; `.SYSTEM` files that should run first go in
  `sys_first`. Also `tokenize()` for Applesoft listings.
- `tools/dis65c02.py`: `python3 -I tools/dis65c02.py FILE START END` (hex offsets).

## Programs
- `software/c019test/`: `python3 software/c019test/build.py` writes `dist/C019TEST.po`, a one-question
  hardware check (is `$C019` a VBL flag?). Applesoft on a ProDOS 2.4 boot disk.
- `software/keytest/`: `python3 software/keytest/build.py` writes `dist/KEYTEST.po` (the keyboard layout is a table
  in `build.py`).
- `software/zphunt/`: `python3 software/zphunt/build.py` writes `dist/ZPHUNT.po` (ZPPROBE 4: where lost writes go).
- `software/zpprobe/`: `python3 software/zpprobe/build.py` writes `dist/ZPPROBE.po`, a one-screen zero-page probe
  for the 128EX (uses RAMDIAG's screen routines and model).
- `software/ramdiag/`: `python3 software/ramdiag/build.py` assembles the kernel and RAMDIAG (twice: `$1000`,
  `$A000`), makes the relocation table, runs its model checks (about 30 s) and writes `dist/RAMDIAG.po`. See
  `software/ramdiag/README.md`.

Each program has `software/<name>/build.py`, which assembles it, runs its model checks (stopping on
the first failure) and writes `dist/` (binary, `.po` disk). Builds must reproduce `dist/` byte for byte.

**Shared code:** ZPPROBE, ZPHUNT, KEYTEST and VIDTEST copy RAMDIAG's screen routines (`HOME`, `COUT`, `PRINTI`, `PRDEC`,
`GETKEY`, `FRAME`, `PRNTH`, the row tables) out of `software/ramdiag/ramdiag.s` at build time, through
`software/zpprobe/build.py` (`lib()`, `block()`); ZPHUNT, KEYTEST and VIDTEST also use RAMDIAG's model Laser
(`software/ramdiag/build.py`). After changing those routines, rebuild everything and check which CRCs changed:

```
for b in c019test ramdiag zpprobe zphunt keytest vidtest; do python3 software/$b/build.py | tail -1; done
```

Current CRC32s: C019TEST 8f73b24a, RAMDIAG 71a926d0, ZPPROBE (version 5) 8564772d, ZPHUNT a4360155, KEYTEST
c8bcdce0, VIDTEST 4191d336. RAMDIAG's build takes about 45 s (its model checks), VIDTEST about 12 s, the others a
few seconds.

`software/sim65.py` is shared with `cstodd/Laser128-ROMHacks`: copy it there after changing it, and check that
repo's builds still reproduce (`for b in software/*/build.py; do python3 $b; done`, then `git status`).

## Hardware testing
Copy the `.po` to the FloppyEmu (or a CFFA), boot it on the Laser, and report results with the machine's serial
number and the image's CRC32 (`python3 -c "import zlib,sys;print('%08x'%zlib.crc32(open(sys.argv[1],'rb').read()))" FILE`).
