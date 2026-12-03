# Progress

Last updated: 2026-12-03

## Where we are
**RAMDIAG milestone 3 works (2026-12-03).** It tests all 128K of system RAM at every CPU speed, names the chip
when one chip's bits fail, and ends with a diagnosis. On the 128EX it reports "NO ERRORS FOUND" with the 41464-10
and "RAM TOO SLOW OR TIMING" with a Sharp LH2464-12 in U8. The Sharp-chip investigation (ZPPROBE, ZPHUNT) is
concluded as far as software can go: a slow main chip makes the 128EX silently drop whole writes to main RAM at
3.6 MHz (`machines.md`); the next step there would be the scope on the board.

| Part | Status |
|---|---|
| Tools (`software/`, `tools/`) | from Laser128-ROMHacks; `sim65.py` extended (//e banking hooks, more opcodes) and synced back |
| Machine facts (`docs/machines.md`) | RAM chip maps for all four: original (Tech Ref v1), New 128 and 128EX (Tech Ref v2), EX/2 (inferred from the 128EX); frame counts and speeds measured on all four |
| C019TEST (`software/c019test/`) | built (CRC32 8f73b24a); works on all four machines (83%; EX/2 76–77%) |
| ZPPROBE / ZPHUNT (`software/zpprobe/`, `software/zphunt/`) | **investigation concluded (2026-12-03):** on the 128EX a slow chip in U8 makes the machine silently drop whole writes to main RAM at 3.6 MHz after the right sequence; the writes land nowhere checked. None with the 41464-10 |
| KEYTEST (`software/keytest/`) | built and model-checked (CRC32 bb8ee782): guided key-by-key test (OK/DOUBLE/WRONG/NONE/STUCK) and free mode. Not yet run |
| RAMDIAG (`software/ramdiag/`) | **milestone 3 works** (CRC32 71a926d0; owner's runs on the 128EX, 2026-12-03). Milestone 2 works on all four machines and passed the acceptance test. Image 8,134 of 8,192 bytes: full |

## Next
1. *(after KEYTEST/VIDTEST)* Make room in RAMDIAG (the image is nearly 8K) before adding anything; then run the aux test entirely from aux
   RAM (kernel in the aux language card, ALTZP on) and run M3 on the other three machines.
2. Optional, owner: the scope on WE/CAS of U8/U9 during a ZPHUNT failure (why the 128EX drops writes); ZPPROBE 5's
   full screens; the Sharp chips through the RetroChipTester (`docs/todo.md`).
3. **KEYTEST, then VIDTEST** (`docs/keyboard-video-design.md`, owner's decisions 2026-12-03): KEYTEST built
   (CRC32 bb8ee782), waiting for the owner's runs; VIDTEST next.
4. Later modules (`docs/ramdiag-design.md`): speaker, serial, printer, disk, mouse, EX/2 clock.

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
