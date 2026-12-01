# ZPPROBE: is zero page special on the 128EX at 3.6 MHz?

A one-screen test for the 128EX, made after RAMDIAG's error-log run (Sharp LH2464-12 chip B in U8): at 3.6 MHz
the **main zero-page test** read whole bytes as `$00` from `$0074` up, while all other main and aux tests were
clean (`docs/machines.md`, 128EX notes). ZPPROBE asks what that depends on.

## What it does
Each line writes a pattern (offset ^ page ^ `$A5`) to one page, waits, and reads it back:

| Lines | Page | Addressing | Speed | Wait (video frames) |
|---|---|---|---|---|
| 1 | `$00` | absolute,X | 1 MHz | 0 |
| 2–4 | `$00` | absolute,X | 3.6 MHz | 0, 1, 10 |
| 5–6 | `$00` | zero page,X | 3.6 MHz | 0, 10 |
| 7–8 | `$03` | absolute,X | 3.6 MHz | 0, 10 |
| 9–10 | `$40` | absolute,X | 3.6 MHz | 0, 10 |

Each line shows the error count, the first and last failing offsets, and the first wrong value read. Reading the
answers:
- errors only after a wait: the memory loses its contents (refresh);
- errors at once and only in page 0: something specific to zero page;
- errors only with one addressing mode: CPU timing;
- errors in the control pages too: an ordinary RAM problem.

It uses no zero page and no stack between setting the speed and reading back, writes the screen itself (no ROM
calls), and writes `$C074` (`$C0` = 3.6 MHz, `$00` = 1 MHz), so it is for the 128EX (and EX/2). Any key runs it
again; Ctrl-Reset reboots.

## Building
`python3 software/zpprobe/build.py` writes `dist/ZPPROBE.po` (reproducible). The screen routines are copied at
build time from `../ramdiag/ramdiag.s`. Model checks (logic only, RAMDIAG's model Laser): a clean run, and page 0
reading `$00` from `$74` up at 3.6 MHz, which shows in the absolute,X page-0 lines at 3.6 MHz only (139 errors:
offset `$A5` is meant to hold `$00`). The model's zero page,X reads bypass its fault hook, so those two lines are
checked only for the clean case.
