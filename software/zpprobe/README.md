# ZPPROBE: is zero page special on the 128EX at 3.6 MHz?

Current version: **5** (all lines, 50 runs each; below). Versions 1–3 are in git history; version 4 is ZPHUNT
(`../zphunt/`).

One-screen tests for the 128EX, made after RAMDIAG's error-log run (Sharp LH2464-12 in U8): at 3.6 MHz RAMDIAG's
**main zero-page test** read whole bytes as `$00` from `$0074` up, while every other main and aux test was clean
(`docs/machines.md`, 128EX notes).

## Version 1 (CRC32 680c34a8): clean on hardware
Code at `$2000`, seed `$A5`; page 0 (absolute,X and zero page,X) and control pages `$03` and `$40`, at 1 and
3.6 MHz, reading back at once or after 1 or 10 video frames. Owner's runs (2026-12-03), Sharp chip in U8: **no
errors**, also straight after RAMDIAG had been failing (so not simply heat).

## Version 2 (CRC32 03f62696): copy RAMDIAG's conditions
What still differs between ZPPROBE 1 and RAMDIAG's zero-page test: RAMDIAG runs it from `$A000–$BFFF` (slot B),
with seed `$5A` (which puts `$2E` at `$0074`), right after testing the main language card. Version 2 runs from
`$A000` and covers each of these:

| Line | Page | Addressing | MHz | Seed | Wait | Language card first |
|---|---|---|---|---|---|---|
| 1 | `$00` | absolute,X | 1 | `$A5` | 0 | no |
| 2 | `$00` | absolute,X | 3.6 | `$A5` | 0 | no |
| 3 | `$00` | absolute,X | 3.6 | `$5A` | 0 | no |
| 4 | `$00` | absolute,X | 3.6 | `$5B` | 0 | no |
| 5 | `$00` | absolute,X | 3.6 | `$5A` | 10 | no |
| 6 | `$00` | absolute,X | 3.6 | `$5A` | 0 | yes |
| 7 | `$00` | zero page,X | 3.6 | `$5A` | 0 | no |
| 8 | `$00` | zero page,X | 3.6 | `$5A` | 0 | yes |
| 9 | `$03` | absolute,X | 3.6 | `$5A` | 0 | no |
| 10–11 | `$40` | absolute,X | 3.6 | `$5A` | 0, 10 | no |

Then a **speed check**: three frame counts at 3.6 MHz: as set, after writing `$2E` to `$0074`, and after writing
`$FF` there. About 4677 each (the 128EX's 3.6 MHz count) means a write to `$0074` doesn't touch the speed register
`$C074`; about 1417 after `$2E` means it does (a guess worth ruling out: the errors began exactly at `$0074`, and
`$2E` in `$C074` would mean 1 MHz).

Reading the lines: errors only from `$A000` (not in version 1) point at the code's location; only with seed `$5A`
or `$5B` at the data; only with the language card first at what RAMDIAG does just before; only after a wait at
lost contents.

## Version 2 on hardware
Owner, 2026-12-03, Sharp chip in U8: **line 8 failed about 1 run in 20–30, about 20 times, and no other line
ever did** (zero page,X, 3.6 MHz, seed `$5A`, language card exercised first). The bytes read back were the page's
old contents (ZPPROBE's own print variables). The speed check gave 4678 / 4677 / 4677: writing `$0074` doesn't
reach `$C074`. Details in `docs/machines.md`.

## Version 3 (CRC32 3cdbabb2): the current one
Each line runs **50 times** by itself; the page is first filled with the complement of the pattern (at 1 MHz), so
every write that doesn't land shows as an error; and the first bad byte is re-read at 1 MHz: **W** = still wrong
(the write didn't land), **R** = right on re-read (the read was wrong). Columns: FL = failed runs out of 50, ERRS =
errors in all 50, then the first failing run's first and last offset and the value read.

| Line | Page | Addressing | MHz | Seed | Language card first | Changes from line 1 |
|---|---|---|---|---|---|---|
| 1 | `$00` | zero page,X | 3.6 | `$5A` | Y: fill and check | (the failing case) |
| 2 | `$00` | absolute,X | 3.6 | `$5A` | Y | addressing |
| 3 | `$00` | zero page,X | 3.6 | `$5A` | – | no language card |
| 4 | `$00` | zero page,X | 1 | `$5A` | Y | speed |
| 5 | `$00` | zero page,X | 2.3 | `$5A` | Y | speed |
| 6 | `$00` | zero page,X | 3.6 | `$A5` | Y | data |
| 7 | `$00` | zero page,X | 3.6 | `$5A` | R: read only | language card read, not written |
| 8 | `$00` | zero page,X | 3.6 | `$5A` | S: switch only | language card switched, not used |
| 9 | `$40` | absolute,X | 3.6 | `$5A` | Y | page |
| 10 | `$40` | absolute,X | 3.6 | `$5A` | – | page, no language card |

## Version 5 (CRC32 8564772d): the current one, everything at once
Version 3's method (50 runs per line, complement pre-fill, re-read at 1 MHz: W = write lost, R = read wrong) on
all of versions 2's and 3's lines. WT = frames waited between the write and the read-back; FIRST = first bad
offset of the first failed run. One keypress takes roughly half a minute (the 10-frame lines are the slow ones).

| Line | Page | Addressing | MHz | Seed | Language card first | Wait |
|---|---|---|---|---|---|---|
| 1 | `$00` | zero page,X | 3.6 | `$5A` | Y | 0 |
| 2 | `$00` | absolute,X | 3.6 | `$5A` | Y | 0 |
| 3 | `$00` | zero page,X | 3.6 | `$5A` | – | 0 |
| 4 | `$00` | absolute,X | 3.6 | `$5A` | – | 0 |
| 5 | `$00` | zero page,X | 1 | `$5A` | Y | 0 |
| 6 | `$00` | zero page,X | 2.3 | `$5A` | Y | 0 |
| 7 | `$00` | zero page,X | 3.6 | `$A5` | Y | 0 |
| 8 | `$00` | zero page,X | 3.6 | `$5B` | Y | 0 |
| 9 | `$00` | zero page,X | 3.6 | `$5A` | R (read only) | 0 |
| 10 | `$00` | zero page,X | 3.6 | `$5A` | S (switch only) | 0 |
| 11 | `$00` | zero page,X | 3.6 | `$5A` | Y | 10 |
| 12 | `$00` | absolute,X | 3.6 | `$A5` | – | 10 |
| 13 | `$03` | absolute,X | 3.6 | `$5A` | Y | 0 |
| 14 | `$40` | absolute,X | 3.6 | `$5A` | Y | 0 |
| 15 | `$40` | absolute,X | 3.6 | `$5A` | – | 10 |
| 16 | `$00` | absolute,X | 1 | `$A5` | – | 0 |

## Building
`python3 software/zpprobe/build.py` writes `dist/ZPPROBE.po` (reproducible): a loader at `$2000` that copies the
program to `$A000`. The screen and frame-timing routines are copied at build time from `../ramdiag/ramdiag.s`.
Model checks (version 5; logic only, RAMDIAG's model Laser, 2 runs per line): clean; a read fault at 3.6 MHz only
(the absolute,X page-0 lines at 3.6 MHz fail every run, verdict R); a byte stuck at every speed (verdict W). The model's zero page,X reads bypass
its fault hook, so those lines are checked only when clean.
