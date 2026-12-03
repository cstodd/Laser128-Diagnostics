# RAMDIAG: design (draft, Nov 2026)

A bootable main/aux RAM test for the Laser 128 family that **names the failing chip** and **runs at every CPU
speed**, so a fault like the 128EX's slow DRAM (fine at 1 and 2.3 MHz, wrong at 3.6 MHz; see
`cstodd/Laser128-ROMHacks` `docs/laser128ex-3.6mhz-fault.md`) shows up in minutes, not days.
Nothing here is built yet; this is the plan to review before writing code.

## Status (2026-12-03)
Milestone 3 (the diagnosis) is built and model-checked (`software/ramdiag/README.md`); its rules come from the
Sharp-chip investigation (`machines.md`): on the 128EX a slow main chip shows as whole-byte errors across the bank,
so the diagnosis names a chip only when its own four bits fail alone.

## Status (2026-12-01)
**Acceptance test passed** (2026-12-01): on the 128EX with its old Sharp LH2464-12 refitted, RAMDIAG reported
errors at 3.6 MHz only, in all four chips (`software/ramdiag/README.md`, hardware results). All four machines run
it cleanly with good RAM.
Milestone 1 (main RAM) ran on all four machines; milestone 2 (all 128K, execution test) is built and
model-checked. Details and the model checks: `software/ramdiag/README.md`. Changes from the plan below: the
slots are 8K (`$1000`, `$A000`), and the aux `$0200–$BFFF` test runs from the **main language card** as planned,
as a separately assembled copy of the test engine (the kernel).

## Settled since the draft (2026-12-01)
- **Chip maps for all four models** (`machines.md`): original U65/U66 main, U67/U68 aux (Tech Ref v1); New Laser
  128 U36/U35 main, U39/U40 aux; 128EX U8/U9 main, U7/U10 aux (Tech Ref v2); EX/2 as the 128EX (inferred from
  photos, shown as such). Bits 0–3 first in each pair.
- **Model detection:** the ROM banner for the version, then VTech's own accelerator test (ROM `$CE4F`): time one
  `$C019` frame at 2.3 MHz. `$C019` works on all four (C019TEST). The frame wait has a timeout, so a dead flag
  can't hang RAMDIAG; it then reports "no VBL" and runs at 1 MHz only.
- **Speed values are measured, not assumed.** The docs give `$C074` = `$00`/`$80`/`$C0`, but the ROM itself
  writes `$40` (default) and `$56`/`$96`/`$D6` (bits 7–6 = 01/10/11). RAMDIAG times a frame after each speed
  write and prints the counts (expected about 1419 at 1 MHz, if a frame is 17,024 cycles as on the original),
  which also answers which values work and whether the New Laser 128 ignores them.


1. Identify the model (`machines.md`): ROM version, accelerator present or not.
2. Test all CPU-visible system RAM: main and aux, each `$0000–$BFFF` plus both language-card banks
   (`$D000–$DFFF` ×2, `$E000–$FFFF`), so 2 × 64K.
3. At 1 MHz, and also at 2.3 and 3.6 MHz when there is an accelerator (`$C074` = 0 / `$80` / `$C0`).
4. Report per **bank × nibble** (= one chip) and per speed: error count, first failure (address, wrote, read),
   the bits that failed, and the **chip's U-number** for the detected model; for unknown chip maps, "main, bits
   4–7".
5. Loop mode: repeat until a key is pressed and keep counts, because marginal chips fail intermittently.
6. A one-line diagnosis for the common patterns, e.g. "errors only at 3.6 MHz, in every chip: DRAM too slow for
   3.6 MHz (try -10 parts) or memory timing".
7. Fit on a 140K boot disk, run from the boot-menu ROM or any boot, take over the machine, and **reboot to exit**
   (it destroys all of RAM, so there is nothing to return to).

## How a disk program can test all of RAM
It is a ProDOS system file (`RAMDIAG.SYSTEM`, first `.SYSTEM` file on its disk). Once loaded it never calls
ProDOS again: interrupts off, all of RAM its own.
- **Main `$0200–$BFFF`:** the program (target ≤ 4K) runs from a low slot (`$1000–$1FFF`) while it tests the rest,
  then copies itself to a high slot (`$B000–$BFFF`) and tests the low part, including the slot it left.
- **Main text page `$0400–$07FF`** is the screen: tested like the rest (the screen shows garbage meanwhile) and
  redrawn afterwards. 80STORE off throughout, so page 2 can't redirect it.
- **Main zero page and stack (`$0000–$01FF`):** a routine that uses no stack (no `JSR`, interrupts off) and only
  absolute,X addressing, with its state kept outside page 0/1.
- **Main language card:** both banks, from code in main RAM (the same switch rules as LCTEST in
  `cstodd/Laser128-ROMHacks` `software/lctest/`).
- **Aux `$0200–$BFFF`:** writing is easy (RAMWRT on: code still comes from main). Reading needs RAMRD on, and
  RAMRD also redirects the CPU's own instruction fetches from `$0200–$BFFF`, so the read/compare loop runs from
  the **main language card** (unaffected by RAMRD with ALTZP off), after the main language card has passed.
- **Aux zero page, stack and language card:** ALTZP on maps all three to aux. The code then runs from main
  `$0200–$BFFF`, again with no stack and interrupts off.
- **Display:** 40-column text page 1 through the ROM's COUT at 1 MHz between test phases; the ROM's zero-page
  locations are restored before it is used.

## Patterns (per region, per speed)
1. **Address in data:** byte = low ^ high ^ pass seed, written over the whole region, then read back; the seed
   changes each pass. Catches address and decoding faults.
2. **March C-** with `$00`/`$FF`, then again with `$55`/`$AA`:
   ⇕w0; ⇑(r0,w1); ⇑(r1,w0); ⇓(r0,w1); ⇓(r1,w0); ⇕r0. Catches stuck bits, transitions, and most coupling faults.
3. *(later)* **Execution test:** copy a small checksum routine into each page and run it there. Instruction fetches
   have their own timing; on the 3.6 MHz fault, misread code was the most visible symptom.

## Results screen (sketch, 40 columns)
```
LASER 128EX (ROM 6.0X), ACCELERATOR: YES
PASS 3   1 MHZ   2.3 MHZ   3.6 MHZ
MAIN U8  (0-3)  OK      OK       214
MAIN U9  (4-7)  OK      OK       187
AUX  U7  (0-3)  OK      OK         9
AUX  U10 (4-7)  OK      OK        12
FIRST: MAIN $2C41 @3.6 WROTE 6D READ 2D
ONLY AT 3.6 MHZ, ALL CHIPS: RAM TOO SLOW
FOR 3.6 MHZ (TRY -10 PARTS) OR TIMING.
ANY KEY: STOP  (TESTS DESTROY RAM)
```

## Checking it
- `software/sim65.py` extended with the //e-style memory switches (RAMRD, RAMWRT, ALTZP, 80STORE, language card)
  and fault injection: a stuck bit in one chip, a wrong bank select, and "reads wrong only at speed n".
  Each build runs those and checks the screen text and counts. Model-only, as always.
- **Hardware validation:** the owner still has the four Sharp LH2464-12 from the 128EX. Fitting one or all of them
  again should make RAMDIAG report errors at 3.6 MHz only, in the right chips. That is the acceptance test.

## Milestones
1. Framework, model detection, main `$0200–$BFFF` with self-relocation, 1 MHz; model checks.
2. Aux, both language cards, zero page/stack (main and aux); all speeds.
3. Results screen, loop mode, chip tables for all four models (original and EX/2 after the owner's photos).
4. Hardware validation on the 128EX (the -12 chips) and the New Laser 128; then the EX/2 and the original.

## Later modules (ideas)
Keyboard matrix, video patterns (text, lo-res, hi-res, double hi-res), speaker, serial loopback, printer port,
disk read, mouse, the EX/2 clock, the expansion RAM (CARD.TEST already covers the 1 MB card in
`cstodd/Laser128EX-Expansion`), and a boot-menu entry to start the diagnostics disk.
