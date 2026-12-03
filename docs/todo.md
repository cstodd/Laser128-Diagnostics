# Waiting on the owner's hardware

Checks only real machines can answer. Tick them off here and put the results in the topic doc
(`machines.md`), with the machine's serial number.

- [ ] **VIDTEST** (`software/vidtest/dist/VIDTEST.po`, CRC32 f7dcd638), 128EX first: let it run one pass (about
      1.5 minutes); any key holds a screen to look closely. For each of the 11 screens, does it look as the table in
      `software/vidtest/README.md` says? During the sweep, does anything change ahead of the filling edge, or stay
      behind it? Photograph the results screen and anything odd, with the screen number. (Color adapter: Laser
      on MONO.)
      - [x] 4191d336 on the 128EX (2026-12-03): looks great; asked for the monitor prompts and ESC (done in f7dcd638).
- [ ] **KEYTEST** (`software/keytest/dist/KEYTEST.po`, CRC32 c8bcdce0): the guided test on each machine (start with the
      one whose keyboard is unreliable); photograph the summary and note the machine. Check: do the triangles and
      arrows show as MouseText glyphs on the map? Does a wrong key now wait for the right one? Do both CAPS LOCK
      steps pass without a pause? In free mode: does CAPS LOCK on show `KEY HELD: YES`, and does `$C063` change
      with SHIFT? A few minutes of free mode on any bad key.
      - [x] c8bcdce0 on the 128EX with the oxidized keyboard (2026-12-03): glyphs right, wrong key waits; CAPS LOCK,
            SHIFT, CONTROL register only with another key; `$C063` shows SHIFT only with another key held; C and Z
            need a hard press. Serial to confirm (presumably 1002869). Other machines still to run.
      - [x] First build bb8ee782 (2026-12-03, machine not recorded): ran; wrong key advanced, CAPS LOCK paused the
            test, arrows unclear; the triangles register. Fixed in c8bcdce0.
- [x] **RAMDIAG milestone 3** (`software/ramdiag/dist/RAMDIAG.po`, CRC32 71a926d0) on the 128EX: with the
      41464-10 (expect `DIAGNOSIS: NO ERRORS FOUND.`) and with a Sharp chip in U8, 3.6 MHz only (expect `ERRORS ONLY
      AT 3.6 MHZ`, `WHOLE BYTES IN MAIN:`, `RAM TOO SLOW OR TIMING: TRY -10 RAM.`). **Done 2026-12-03: both as
      expected** (owner).
- [x] **RAMDIAG milestone 2** (`software/ramdiag/dist/RAMDIAG.po`, CRC32 6c794ede) on each machine, 128EX first.
      - [x] 128EX S/N 1002869 (2026-12-01): 4 full passes, no errors, screens fine.
      - [x] EX/2, New Laser 128, original: 3 full passes each, no errors (2026-12-01).
      (800c42d2, the first M2 build, ran on the 128EX but left the status unreadable while main $0200-$9FFF
      was tested, because the screen is in it; the screen pages are now a short region of their own. Stopping
      it also drew the results badly: RAMDIAG now writes the screen itself instead of calling the ROM.)
      RETURN starts with the defaults; let it run a few full passes (several minutes per pass on the 128EX:
      it tests all 128K at three speeds), then any key. Report the results screen; if it hangs, the NOW line.
- [x] **RAMDIAG milestone 1** (`software/ramdiag/dist/RAMDIAG.po`, CRC32 403bd4c3) on each machine.
      - [x] 128EX S/N 1002869 (2026-12-01): detected correctly, frames 1417/1417/3248/4677, 4 passes, no errors.
      - [x] EX/2 S/N 1001583, New Laser 128 S/N 151202, original S/N 59554 (ROM 3.0X): all detected correctly,
            3 full passes each, no errors (2026-12-01).
      Report: the menu's model line, ROM version, frame counts and accelerator line; then the results after a
      few passes (RETURN starts with the defaults; any key stops). Main RAM only so far.
- [x] **`$C019` on the other machines** (C019TEST, `software/c019test/dist/C019TEST.po`, CRC32 8f73b24a):
      - [x] 128EX S/N 1002869: 83% ×3, "works like a VBL flag" (2026-12-01).
      - [x] New Laser 128 S/N 151202: 83% ×3, "works like a VBL flag" (2026-12-01).
      - [x] EX/2 S/N 1001583: 76%, 77%, 76%, "works like a VBL flag" (2026-12-01).
      - [x] Original Laser 128 S/N 59554: 83% ×3, "works like a VBL flag" (2026-12-01).
- [x] 128EX/2 RAM photos (owner's Applefritter photos, 2026-12-01): U7–U10 and U35/U36, as on the 128EX.
- [x] Original Laser 128 RAM photos (2026-12-01): U65–U68, TMM41464P-15, soldered.
- [x] Original Laser 128 chip map: answered from the owner's Tech Ref v1 (sheet E-9), no hardware check needed.
- [x] EX/2 serial number: 1001583 (2026-12-01).
- [x] New Laser 128 RAM U-numbers match the Tech Ref (U35, U36, U39, U40): owner's photo, 2026-12-01.
- [x] New Laser 128: `$C074` writes don't change the speed (RAMDIAG M1: 1417 at every value, 2026-12-01).
      Was: confirm the New Laser 128's `$C074` writes don't change the speed (RAMDIAG's detection screen will
      show it: its frame counts should be the same at every setting).
- [x] **Acceptance test:** RAMDIAG M2 on the 128EX with the old Sharp LH2464-12 refitted: errors at 3.6 MHz only,
      in all four chips (2026-12-01). Refit the 41464-10 afterwards.
- [ ] **One Sharp chip at a time in the 128EX** (in progress; results so far in `machines.md`, 128EX notes):
      - [x] Chip A in U7: clean, 10 passes. Chip A in U8: both aux rows fail. Chip B in U8: both main rows fail.
      - [x] Third run, chip B in U8 after a reboot: U8 63, U9 58, U7 221, U10 204. The aux counts equal chip A's in
            U8, so the aux errors look systematic, not chip-specific.
      - [x] Error-log build (CRC32 eabb303b), chip B in U8, 3.6 MHz only: all errors from the main zero-page test,
            whole bytes reading `$00` from `$0074` up (`machines.md`).
      - [x] Code review of RAMDIAG's zero-page test: nothing found that could stop the writes at `$0074` or clear
            that block; the model runs it cleanly, also with zero-page faults.
      - [x] ZPPROBE with "chip B" (possibly A: labels uncertain) in U8: no errors at all (2026-12-03).
      - [x] ZPPROBE 1 straight after RAMDIAG had been failing (warm): still no errors (2026-12-03).
      - [x] ZPPROBE 2, Sharp chip in U8: line 8 (zero page,X after the language card, 3.6 MHz) fails about 1 run
            in 20–30; old contents read back (`machines.md`).
      - [x] ZPPROBE 3 with all four 41464-10: no errors (3 × 50 runs). With the Sharp chip in U8: line 1 failed
            8 of 50, writes lost (W) from a random point to the end of the page (`machines.md`).
      - [x] ZPHUNT with the Sharp chip in U8: 10 failures, the writes went nowhere it looks (`machines.md`).
      - [ ] *(optional, scope)* WE and CAS on U8/U9 while ZPHUNT is failing, against the 41464-10.
      - [ ] *(optional)* **ZPPROBE 5** (CRC32 8564772d, all 16 lines × 50 runs) with the Sharp chip in U8 and with
            the 41464-10, for the full picture in one screen each.
      - [ ] (done) **ZPPROBE 2** (CRC32 03f62696: code at `$A000`, RAMDIAG's seeds, language card first, and a check whether
            writing `$0074` changes the speed) with the Sharp chip in U8: photograph the screen.
      - [ ] **ZPPROBE** (`software/zpprobe/dist/ZPPROBE.po`, CRC32 680c34a8) on the 128EX with a Sharp chip in U8
            (chip B), and once with all 41464-10 for comparison: photograph the one screen.
      - [ ] If RAMDIAG returns to the menu again: did the STOPPED screen flash first (a stray key)?
      - [ ] *(owner's idea)* Run the four Sharp LH2464-12 through the RetroChipTester Pro, labelled A–D (A and B as
            used above), and note any per-chip differences, especially any speed or timing results.
      - 41464-10 refitted in the 128EX (2026-12-01), so it's back to normal.
      - [ ] Chip B in U10 (aux): only U10 failing, aux both rows, or clean?
      - [ ] *(scope)* RAS, CAS and a data line at 3.6 MHz with a Sharp chip in U8 versus all 41464-10.
