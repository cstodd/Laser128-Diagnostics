# ZPPROBE: is zero page special on the 128EX at 3.6 MHz?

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

## Building
`python3 software/zpprobe/build.py` writes `dist/ZPPROBE.po` (reproducible): a loader at `$2000` that copies the
program to `$A000`. The screen and frame-timing routines are copied at build time from `../ramdiag/ramdiag.s`.
Model checks (logic only, RAMDIAG's model Laser): clean, with the speed-check counts unchanged; and page 0 reading
`$00` from `$74` up at 3.6 MHz, which shows in lines 2–6 only (the model's zero page,X reads bypass its fault hook).
