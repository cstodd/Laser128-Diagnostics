# Architecture

## What the programs are
Boot disks (140K ProDOS `.po` images) that run on the Laser 128 family. A diagnostic is a ProDOS **system file**
(`NAME.SYSTEM`), the first `.SYSTEM` file on its disk, so ProDOS runs it straight after booting. Programs that
need all of RAM (RAMDIAG) take over the machine and reboot to exit; smaller ones may return to ProDOS.

## The hardware in one paragraph
A Laser 128 is an Apple //c-compatible 65C02 machine: 64K main + 64K aux RAM switched by the //e soft switches
(RAMRD `$C002/3`, RAMWRT `$C004/5`, ALTZP `$C008/9`, 80STORE `$C000/1`, PAGE2 `$C054/5`), a 16K language card
(`$C080–$C08F`), ROM at `$C100–$FFFF` with banked `$C800` space, and the Laser's own gate arrays. The 128EX and
EX/2 add a speed register at `$C074` (0 / `$80` / `$C0` = 1 / 2.3 / 3.6 MHz) and shadow video RAM so the CPU can
run fast. Expansion RAM (1 MB) is reached through `$C0D0–$C0D3`. Details per model: `machines.md`.

## Repository layout
| Path | Contents |
|---|---|
| `CLAUDE.md` | start here: rules, the owner's machines, related repos |
| `CHANGELOG.md` | dated log, newest first |
| `docs/progress.md` | status, next steps, open questions, decisions |
| `docs/building.md` | tools, build and check commands |
| `docs/todo.md` | checks waiting on the owner's hardware |
| `docs/machines.md` | models, detection, RAM chip maps, with sources |
| `docs/ramdiag-design.md` | the RAM test's design |
| `docs/ref/` | evidence: Tech Ref schematic crops |
| `software/asm65.py` | small two-pass 65C02 assembler (from Laser128-ROMHacks) |
| `software/sim65.py` | 65C02 model for logic checks (from Laser128-ROMHacks; extend as needed) |
| `software/mkdisk.py`, `software/prodisk.py` | ProDOS disk builder, bootable-disk maker, Applesoft tokenizer |
| `software/prodos/ProDOS_2_4.dsk` | ProDOS 2.4 (freely distributable): boot blocks, PRODOS, BASIC.SYSTEM |
| `software/<program>/` | one directory per program: source, `build.py`, `README.md`, `dist/` (`c019test/`, `ramdiag/`, `zpprobe/`, `zphunt/`, `keytest/`, `vidtest/`) |
| `tools/dis65c02.py` | disassembler (the assembler uses its opcode table) |
