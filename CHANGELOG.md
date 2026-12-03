# Changelog

Newest first. Rule (see `CLAUDE.md`): add an entry at least every couple of hours of work, and before ending a
session.

## 2026-12-03
- **VIDTEST f7dcd638** (model-checked only), after the owner's run of 4191d336 on the 128EX ("looks great"): asks for
  the monitor on monochrome before the text screens and on color before the graphics (a key continues; the sweep now
  does its graphics half first, so a pass asks twice); ESC anywhere goes back to the list and starts afresh.
- CLAUDE.md: disk images go to the owner as download cards (the file-sending tool), with the CRC32.
- **VIDTEST** (`software/vidtest/`, CRC32 4191d336, model-checked only): 10 screens that advance every 4 s (any key
  holds, any key goes on): all 256 characters in 40 and 80 columns (80: each code from aux and from main, side by
  side), both character sets; lo-res bars (mixed) and checkerboard; hi-res bars (mixed) and one-dot grid; hi-res
  and text page 2; double hi-res bars (COLORTEST's colors). Then a display-memory sweep, row by row in screen
  order, of text and hi-res pages 1 and 2, main and aux, with a CPU read-back, and a results screen; then again.
  Runs at `$6000`; 80STORE off throughout; aux read back from a routine in page 1. Model checks: every screen's
  bytes and switches, the sweep's end state, injected faults found, a key holding a screen.
- **KEYTEST c8bcdce0 works on the 128EX** (owner; the oxidized keyboard): MouseText triangles and arrows, wrong
  keys wait. CAPS LOCK/SHIFT/CONTROL register only with another key; `$C063` shows SHIFT only with another key
  held. C and Z need a hard press. A proper SHIFT/CONTROL/CAPS LOCK test and an HGR map are parked; VIDTEST next.
- **KEYTEST c8bcdce0** (model-checked only), after the owner's first run of bb8ee782 (machine not recorded):
  a wrong key no longer ends the step (it says `WRONG KEY $xx: TRY AGAIN` and waits; WRONG only after 10 s with no
  right code; the summary counts the retries); the CAPS LOCK steps judge the code only, because CAPS LOCK on seemed
  to read as a held key and paused the test, then counted a DOUBLE; the alternate character set, so the triangles
  and arrows show as MouseText glyphs (the arrows were `< > V ^`, and `^` was mistaken for `/?`) and `` ` `` shows
  inverse correctly, with the flashing done in software; the LAST line no longer vanishes at the next key; free
  mode shows `$C063`. Owner's run: the open and closed triangles register at `$C061`/`$C062`.
- **Session end:** docs brought up to date for a fresh session: README (program table), CLAUDE.md (start-here
  adds `keyboard-video-design.md` and the program READMEs), `docs/progress.md` (where we are, next steps in order:
  owner's KEYTEST runs, build VIDTEST, then RAMDIAG room/aux test), `docs/building.md` (shared code, current CRCs,
  rebuild-all command). Nothing waiting uncommitted.
- **KEYTEST** (`software/keytest/`, CRC32 bb8ee782, model-checked only): a map of the keyboard; each of 90 keys (91
  steps, with SHIFT/CONTROL/CAPS LOCK combinations and the Apple keys) flashes in turn and is judged OK, DOUBLE
  (bounce), WRONG, NONE (skipped after 10 s) or STUCK, timed in video frames; a summary of problem keys; a free
  mode showing every code and its key names. Layout from Tech Ref v1 Fig 6.2 a, to be checked on the machines.
- **KEYTEST and VIDTEST designed** (`docs/keyboard-video-design.md`), from the Tech Ref v1 keyboard chapter (90 keys,
  keypad and F-keys share codes with other keys, `$C010` bit 7 = key held). Owner's decisions: separate disks,
  VIDTEST advances by itself (any key holds), KEYTEST row by row, KEYTEST first.
- **RAMDIAG milestone 3 works** (owner, 128EX S/N 1002869, CRC32 71a926d0): "NO ERRORS FOUND" with the 41464-10;
  with a Sharp LH2464-12 in U8 at 3.6 MHz, errors and the diagnosis "RAM TOO SLOW OR TIMING" (whole bytes in main).
  The Sharp-chip investigation is closed as far as software goes; progress and to-do updated for the next session.
- **RAMDIAG milestone 3** (CRC32 71a926d0, model-checked only): a diagnosis on the final screen from the counts:
  which tested speeds failed, which chips, and whether a bank shows whole-byte errors (then no chip is named: the
  128EX finding). Eleven model checks, each with its expected diagnosis. The image is now 8,134 of 8,192 bytes.
  `sim65.py`: ORA/ADC abs,X, ORA abs,Y, AND abs, ASL/ROL abs (synced to Laser128-ROMHacks; builds reproduce).
- **ZPPROBE 5** (CRC32 8564772d, model-checked only, owner's request): all of versions 2's and 3's lines in one
  screen (16 lines: addressing, language card fill/read/switch/none, 1/2.3/3.6 MHz, three seeds, waits, pages
  `$00`/`$03`/`$40`), each 50 runs with the lost-write check. ZPHUNT still reproduces (a4360155).
- **ZPHUNT on the 128EX** (owner, Sharp chip in U8): 10 failures, each time the lost writes landed nowhere it checks
  (main RAM, its own code, both language-card banks, aux zero page/stack). Conclusion recorded in
  `docs/machines.md`: a slow main chip makes the 128EX silently drop whole writes to main RAM at 3.6 MHz after the
  right sequence; RAMDIAG can't name that chip from the data, and milestone 3's diagnosis will say so.
- **ZPHUNT** (ZPPROBE 4, `software/zphunt/`, CRC32 a4360155, model-checked only): repeats the failing case until it
  fails, with markers everywhere it can check, then lists changed bytes in main RAM, its own code (against a copy,
  then restored), both language-card banks and aux zero page/stack. Model checks move the "lost" writes into main
  RAM, the program area and aux zero page, and ZPHUNT finds each. ZPPROBE's build now exposes its screen library.
- Corrected a CRC in the docs: RAMDIAG's error-log build is CRC32 **eabb303b** (`073a83e0` was the start of its
  MD5 checksum, copied by mistake).
- `sim65.py`: CMP zp,X, LDX abs,Y (synced to Laser128-ROMHacks; builds reproduce unchanged).
- **ZPPROBE 3 on the 128EX** (owner): with the 41464-10, no errors. With a Sharp chip in U8: at 3.6 MHz, right
  after a heavy language-card fill, zero page,X writes to main RAM **stop landing** from a random point to the end
  of the loop (8 of 50 runs; the bytes keep their old value, both halves, also on a 1 MHz re-read). Not with
  absolute,X, without the card, or at 1 or 2.3 MHz. Recorded in `docs/machines.md`; progress updated.
- **ZPPROBE 3** (CRC32 3cdbabb2, model-checked only): each line 50 runs; complement pre-fill so every lost write shows;
  the first bad byte re-read at 1 MHz (W: write lost, R: read wrong); one change per line from the failing case
  (addressing, no language card, 1 and 2.3 MHz, other data, language card only read or only switched, page `$40`).
- **Reproduced outside RAMDIAG** (owner, ZPPROBE 2 CRC32 03f62696, 128EX, Sharp chip in U8): page 0 written with
  zero page,X right after exercising the language card, at 3.6 MHz, fails about 1 run in 20–30; the bytes read back
  are the page's *old* contents (ZPPROBE's own print variables), so writes didn't land or reads were stale. Writing
  `$0074` does not change the speed (frame counts 4678/4677/4677). About 20 failures in all, always line 8 and
  no other line. Photo in `docs/ref/`.
- ZPPROBE 1 also clean straight after RAMDIAG had been failing, so heat alone isn't the trigger. **ZPPROBE 2**
  (CRC32 03f62696) copies RAMDIAG's conditions: code at `$A000`, RAMDIAG's seeds, the language card exercised first,
  and a frame-count check of whether writing `$0074` reaches the speed register `$C074` (the errors began exactly
  at `$0074`). Model-checked only.
- ZPPROBE (CRC32 680c34a8) on the 128EX with a Sharp chip in U8 (B, though A and B may have been swapped): no
  errors on any line. Next: the other chip, and ZPPROBE straight after a warm-up under RAMDIAG.

## 2026-12-01
- Reviewed RAMDIAG's zero-page test after the error-log run: no code path explains whole bytes reading `$00` from
  `$0074` up. Built **ZPPROBE** (`software/zpprobe/`, CRC32 680c34a8): writes and reads back page 0 (absolute,X and
  zero page,X) and control pages `$03`, `$40`, at 1 and 3.6 MHz, with 0, 1 or 10 video frames' wait, to tell a
  zero-page effect from lost contents (refresh) or CPU timing. Model-checked only.
- 128EX back on its 41464-10 chips (owner). Next owner idea: the Sharp chips through a RetroChipTester Pro.
- **Error-log run** (owner, 128EX, Sharp chip B in U8, CRC32 eabb303b, 3.6 MHz only): every logged error came from
  the main zero-page test, whole bytes reading `$00` from `$0074` up (U8 133, U9 139, whole-byte 132); main RAM
  above zero page and all of aux were clean at 3.6 MHz. Points at the zero-page test or zero page on the
  accelerated 128EX, not at the chip's own data. Photos in `docs/ref/`. The run also returned to the menu once
  without a reboot (cause unknown; possibly stray keys).
- Third U8 run (owner, chip B): U8 63, U9 58, U7 221, U10 204, the aux counts identical to chip A's U8 run, so the
  aux errors look systematic, not chip-specific. To see which accesses fail, RAMDIAG now counts **whole-byte errors** (both halves of a
  byte wrong) per bank and keeps an **error log** of the first 20 errors (bank, address, speed, test, written, read),
  shown with E on the results screen. Nine model checks. Disk CRC32 eabb303b. `sim65.py`: STY/STA zp,X, SBC abs
  (synced to Laser128-ROMHacks).
- **Single Sharp chip tests on the 128EX** (owner's runs, in progress): chip A in U7 clean for 10 passes; chip A in
  U8 fills both *aux* rows (221, 204); chip B in U8 fills both *main* rows. One chip should fill one row, so either
  RAMDIAG's own code/zero-page reads from main RAM are failing, or the slow chip upsets the 128EX's shared data bus
  and timing. Recorded in `docs/machines.md` with the checks that would tell them apart.
- `docs/progress.md` rewritten: an earlier update (836c9ce) had cut off its Open questions and Decisions
  sections; restored from history and brought up to date.
- **Acceptance test passed** (owner's run, RAMDIAG M2 CRC32 6c794ede): the 128EX (S/N 1002869) with its four old
  Sharp LH2464-12 refitted shows errors at 3.6 MHz only, in all four chips (U8 290, U9 277, U7 15, U10 16 after one
  full pass), none at 1 or 2.3 MHz, matching the November investigation. Photo in `docs/ref/`.
- RAMDIAG M2 on the EX/2, New Laser 128 and original: 3 full passes each, no errors.
- **RAMDIAG M2 works on the 128EX** (S/N 1002869, CRC32 6c794ede, owner's run): all 128K at 1, 2.3 and 3.6 MHz,
  4 full passes with no errors; status and results screens drawn correctly.
- RAMDIAG M2: after a stop the owner saw the final results drawn badly (CRC32 800c42d2 on the 128EX). Likely cause
  (not proven): the tests overwrite zero page, the stack and the screen holes, where the ROM's output routines keep
  their state (the 6.0 ROM uses `$057B`/`$077B`, for example). RAMDIAG now has its own screen output and calls no
  ROM routine at all; the model checks also compare the model's text page with the printed screen. New CRC32 6c794ede.
- `sim65.py`: LDY abs. Synced to Laser128-ROMHacks (builds reproduce unchanged).
- RAMDIAG M2 on the 128EX (owner, CRC32 800c42d2): it ran, but the status screen was garbage for long stretches:
  the text screen is inside main `$0200–$9FFF`, one of the largest regions. Split it into `$0800–$9FFF` and a
  short `$0200–$07FF` region, so the status is unreadable only for a few seconds per speed. New CRC32 72db408c.
- **RAMDIAG milestone 2** (CRC32 800c42d2, model-checked only): all 128K at every speed in seven regions (main
  above/below the program, both language cards, main and aux zero page/stack with a stackless routine, aux
  `$0200–$BFFF` from a kernel in the main language card), plus the execution test (code fetched from every page);
  results for all four chips, first failure with bank, LC bank or CODE FETCH. Slots grew to 8K (`$1000`, `$A000`).
- Found and fixed while building it: the loader overwrote itself once the image passed 4K (it now sits after the
  padded image); the model checks could stop early when the execution test ran code at RESULTWAIT's address in
  the old slot (they now check the code there).
- `sim65.py`: instruction fetches, zero page and the stack now go through `code()` and `zpm()`, so a subclass can
  model //e banking; three more opcodes. Synced to Laser128-ROMHacks (its builds reproduce unchanged).
- **RAMDIAG M1 on the other three** (CRC32 403bd4c3, owner's runs), all detected correctly, 3 full passes, no errors:
  EX/2 (S/N 1001583) frames 1417/1417/3248/4677, the same as the 128EX; New Laser 128 (S/N 151202) 1417 at every
  `$C074` value, "accelerator: no", so it ignores `$C074`; original (S/N 59554, ROM 3.0X fitted) 1417. All four
  share one frame length to within 12 cycles.
- **RAMDIAG M1 on the 128EX** (S/N 1002869, CRC32 403bd4c3, owner's run): model, ROM 6.0X and accelerator
  detected; frame counts 1417/1417/3248/4677 at `$C074` = 00/40/80/C0 (×2.29 and ×3.30 in the timing loop);
  4 full passes of main RAM at 1, 2.3 and 3.6 MHz with no errors, as expected with the 41464-10 chips. Screen photo
  `docs/ref/ramdiag-m1-128ex-1002869.webp`.
- **RAMDIAG milestone 1** (`software/ramdiag/`, disk CRC32 403bd4c3, model-checked only): ROM-banner and
  frame-count detection, the menu, and the main RAM test (`$0200–$BFFF`, address test then March C-) at every
  selected speed, with per-chip and per-speed counts. The program relocates itself between `$1000` and `$B000`
  using a table the build derives from two assemblies. Seven model checks with injected faults.
- `sim65.py`: more opcodes modelled (also synced to Laser128-ROMHacks, whose builds reproduce unchanged).
- **RAMDIAG design reviewed** with the owner: menu first (single keys; RETURN starts the defaults), quick check
  then full passes, count errors and keep going, execution test in milestone 2. Next: milestone 1.
- Added the owner's Tech Ref v1 scan as `docs/ref/Laser128-TechRef-v1.pdf` (17 MB), at the owner's request.
- **Tech Ref v1** (the owner's copy, for the original Laser 128) answered two questions (287c343):
  - Original RAM map (sheet E-9, PDF page 209): U65 main bits 0–3, U66 main 4–7, U67 aux 0–3, U68 aux 4–7
    (MCAS/ACAS as in Fig 4.18).
  - The daughterboard is the NTSC clock board (§8.6): an NE564 PLL with modulo-56/57 dividers makes
    F14M = 14.31818 × 56/57 = 14.06698 MHz, because the original has 64 cycles × 266 lines per field (§5.4.6).
    PAL models use other dividers and crystal. This replaces my earlier guess (an outside reference on the wire).
- **Original Laser 128 (S/N 59554):** RAM is four soldered TMM41464P-15 (8635/8636) at U65–U68; main/aux and bit
  assignment unknown (no schematic). Photos of the RAM, the board, the J13 memory-expansion header and the
  PLL daughterboard in `docs/ref/orig128-*`; a reading of the daughterboard (a guess) in `docs/machines.md`
  (2af1dbb).
- **C019TEST on all four:** original 83% ×3, EX/2 76/77/76%; all "works like a VBL flag". The EX/2's video timing
  differs from the other three.
- EX/2 serial number recorded: **1001583** (`CLAUDE.md`, `docs/machines.md`).
- **128EX/2 RAM** from the owner's photos (`docs/ref/ex2-board*.webp`): socketed Toshiba -12 system RAM at
  U7–U10 and socketed NEC D41464C-15 shadow video RAM at U35/U36, the 128EX's U-numbers in the 128EX's places.
  So the EX/2 has shadow video RAM, and RAMDIAG will use the 128EX chip map for it (inferred, not confirmed).
- **New Laser 128 (S/N 151202):** C019TEST reads 83% in all three runs, "works like a VBL flag", the same as the
  128EX. RAM photo (`docs/ref/new128-ram-photo-151202.webp`): four soldered Toshiba TMM41464AP-12 (8729),
  U35/U36 main and U39/U40 aux from back to front, confirming the Tech Ref map.
- **`$C019` works on the 128EX** (S/N 1002869, C019TEST CRC32 8f73b24a): 83% bit-7-high in all three runs,
  verdict "works like a VBL flag" (owner's run). Recorded in `docs/machines.md`.
- **Found VTech's own accelerator check** in ROMs 3.5, 4.3 and 6.0: `$CE4F` sets 2.3 MHz, counts one `$C019`
  frame with a 12-cycle loop, and keeps the new speed in `$07FE` only if the count reaches `$700`. RAMDIAG will
  detect the 128EX the same way. ROM 6.1 has no such test. Proposed to the owner: skip the
  separate VBLTIME disk and have RAMDIAG's detection screen print the counts.

## 2026-11-30
- **C019TEST** (`software/c019test/`): bootable ProDOS disk (`dist/C019TEST.po`, CRC32 8f73b24a) that samples
  `$C019` 3 × 3000 times and prints the share of bit-7-high reads with a verdict. Replaces the type-in program
  in `docs/todo.md` (the owner's keyboard is unreliable) and judges by the ratio (about 73% or 27% for a real
  VBL flag), not just "both counts above zero", which a floating bus would also pass. Untested on hardware.
- **Project started**, prompted by the 128EX slow-DRAM hunt (`cstodd/Laser128-ROMHacks`
  `docs/laser128ex-3.6mhz-fault.md`): a RAM test that runs at every speed and names the chip would have found it
  in minutes.
- Tracking docs: `CLAUDE.md`, `README.md`, `docs/progress.md`, `docs/architecture.md`, `docs/building.md`,
  `docs/todo.md`.
- `docs/machines.md`: models and how to tell them apart; system RAM chip maps from the Tech Ref v2 for the New
  Laser 128 (D-93: main U36/U35, aux U39/U40) and the 128EX (D-100: main U8/U9, aux U7/U10), with schematic crops
  in `docs/ref/`. Original Laser 128 and EX/2 maps wait on the owner's photos.
- `docs/ramdiag-design.md`: RAMDIAG plan (self-relocating main test, aux reads from the language card, all three
  speeds, per-chip results, loop mode, model checks with fault injection, acceptance test with the old -12 chips).
- Copied the 65C02 assembler, model, disk tools, disassembler and ProDOS 2.4 disk from Laser128-ROMHacks.
