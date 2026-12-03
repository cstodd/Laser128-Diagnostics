# Progress

Last updated: 2026-12-01

## Where we are
**RAMDIAG works and passed its acceptance test (2026-12-01).** It tests all 128K of system RAM (main, aux, both
language cards, zero page and stack, plus an execution test) at every CPU speed and names the chip. It runs cleanly
on all four of the owner's machines, and on the 128EX with its old Sharp LH2464-12 refitted it reported errors at
3.6 MHz only, in all four chips, which is the fault that prompted the project.

| Part | Status |
|---|---|
| Tools (`software/`, `tools/`) | from Laser128-ROMHacks; `sim65.py` extended (//e banking hooks, more opcodes) and synced back |
| Machine facts (`docs/machines.md`) | RAM chip maps for all four: original (Tech Ref v1), New 128 and 128EX (Tech Ref v2), EX/2 (inferred from the 128EX); frame counts and speeds measured on all four |
| C019TEST (`software/c019test/`) | built (CRC32 8f73b24a); works on all four machines (83%; EX/2 76–77%) |
| ZPPROBE / ZPHUNT (`software/zpprobe/`, `software/zphunt/`) | **investigation concluded (2026-12-03):** on the 128EX a slow chip in U8 makes the machine silently drop whole writes to main RAM at 3.6 MHz after the right sequence; the writes land nowhere checked. None with the 41464-10 |
| RAMDIAG (`software/ramdiag/`) | **milestone 3 built and model-checked** (CRC32 71a926d0): the diagnosis. Milestone 2 (6c794ede) works on all four machines and passed the acceptance test. Image 8,134 of 8,192 bytes: full |

## Next
1. **Owner:** RAMDIAG milestone 3 (CRC32 71a926d0) on the 128EX: with the 41464-10 ("NO ERRORS FOUND"), and with a
   Sharp chip in U8 (expected: "ONLY AT 3.6 MHZ", "WHOLE BYTES IN MAIN", "RAM TOO SLOW OR TIMING").
2. Make room in RAMDIAG before adding anything (the image is nearly 8K); then run the aux test entirely from aux
   RAM (kernel in the aux language card, ALTZP on).
3. Later modules (`docs/ramdiag-design.md`): keyboard, video, speaker, serial, printer, disk, mouse, EX/2 clock.

## Open questions
- EX/2: which chip holds which bits is inferred from the 128EX, not confirmed (no EX/2 schematic).
- 128EX with the Sharp chips: main had about 18× the errors of aux in the same pass. Why is not known.
- Why a slow chip in U8 makes the 128EX drop whole writes at 3.6 MHz (`machines.md`): beyond software; a scope
  on WE/CAS of U8/U9 during a ZPHUNT failure could show it. For RAMDIAG it is settled: on the 128EX a slow main chip
  shows as whole-byte errors in whichever region runs, so the diagnosis must say "whole-byte errors at 3.6 MHz:
  main RAM too slow or timing" rather than name a chip.
- The speed ratios in the frame-timing loop (×2.29, ×3.30, not 2.3 and 3.6): the guess is that I/O reads stay at
  1 MHz timing (`machines.md`). Not measured.

## Decisions
- RAMDIAG never calls the ROM (2026-12-01): it writes the screen itself, because the tests overwrite the zero page,
  stack and screen holes the ROM's output routines rely on.
- RAMDIAG (2026-12-01): menu first (RETURN starts the defaults), quick check then full passes, count errors and
  keep going, execution test in milestone 2.
- Accelerator detection (2026-12-01): time one frame on `$C019` at 2.3 MHz, the same test VTech's ROMs 3.5–6.0
  use at `$CE4F` (`machines.md`). `$C019` works on all four models (C019TEST).
- Separate repository (owner's choice, 2026-11-30): diagnostics for the whole Laser family, starting with RAM.
- Boot disk, not ROM: the 6.0X boot menu has only ~134 spare bytes in its bank, far too little.
- Reboot to exit: the tests overwrite all of RAM, so there is no program to return to.
