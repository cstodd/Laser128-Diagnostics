# RAMDIAG

A bootable RAM test for the Laser 128 family that names the failing chip and runs at every CPU speed. Design:
`docs/ramdiag-design.md`. Chip maps: `docs/machines.md`.

## Status: milestone 3 (CRC32 71a926d0): works on the 128EX (owner, 2026-12-03)
Milestone 3 adds a **diagnosis** to the final results screen (after a stop or at the end), from the counts:

| The counts show | Diagnosis |
|---|---|
| no errors | `DIAGNOSIS: NO ERRORS FOUND.` |
| errors only above 1 MHz (1 MHz tested), whole bytes in a bank | `ERRORS ONLY AT 3.6 MHZ` (or `2.3`, `ABOVE 1 MHZ`), `WHOLE BYTES IN MAIN:`, `RAM TOO SLOW OR TIMING: TRY -10 RAM.` |
| errors only above 1 MHz, one chip | `IN MAIN U9 ONLY:`, `THAT CHIP IS TOO SLOW. TRY A -10 PART.` |
| errors at 1 MHz too, one chip | `IN MAIN U9 ONLY:`, `REPLACE THAT CHIP (FAILED BITS $20).` |
| errors at 1 MHz too, whole bytes in a bank | `NOT ONE CHIP: BUFFER, ADDRESS, CONTROL.` |
| several chips separately | `IN SEVERAL CHIPS: RAM TOO SLOW.` (timing) or `SEE THE COUNTS.` |
| 1 MHz not tested | `(1 MHZ NOT TESTED)`, and `TEST AT 1 MHZ TOO TO TELL MORE.` for a single chip |

A bank counts as "whole bytes" when both its chips have errors and the whole-byte count is at least a quarter of
the larger chip's count. Why: on the 128EX a slow chip in U8 makes the machine drop whole writes to main RAM at
3.6 MHz (`docs/machines.md`, 128EX notes), so the errors fill both rows and no chip can be named. Known limit: an
address fault that flips one data bit (model check 7) is diagnosed as that chip.

**Size:** the image is 8,134 bytes of its 8,192-byte slot. Anything more needs room made first (for example the
140-byte error log buffer, or shared code between the screens).

## Milestone 2
- **Detects the model:** ROM banner (read through `$C007`, as the ROMs do), then a frame count on `$C019` at each
  `$C074` setting (`$00`, `$40`, `$80`, `$C0`). Accelerator = count at `$80` ≥ `$700`, VTech's own rule.
- **Menu:** **S** speeds (all / one; accelerated machines only), **T** quick then full / quick only, **L** loop
  on/off, **RETURN** start.
- **Tests all 128K of system RAM** at each selected speed, in eight regions:

  | Region | How |
  |---|---|
  | main `$3000–$BFFF` | program in slot A (`$1000–$2FFF`) |
  | main `$0800–$9FFF` | program moved to slot B (`$A000–$BFFF`) |
  | main `$0200–$07FF` | short, because it holds the text screen: the status is garbage only for those seconds |
  | main language card | `$D000` bank 2, `$D000` bank 1, `$E000–$FFFF` |
  | main `$0000–$01FF` | a routine that uses no zero page and no stack |
  | aux `$0000–$01FF` | the same with ALTZP on |
  | aux language card | ALTZP on |
  | aux `$0200–$BFFF` | a copy of the test engine runs from the main language card with RAMRD and RAMWRT on |

- **Tests:** the quick pass is address-in-data; full passes add March C- (`$00/$FF` and `$55/$AA`) and an
  **execution test**: each page of every region except zero page and stack is filled with 127 `EOR #` instructions
  and an `RTS`, then called, and the result checked. Wrong instruction fetches give a wrong result, which is counted
  like a data error and marked **CODE FETCH**. A fetch error can also crash the machine: the screen then still
  shows the region and speed being tested (except during the short main `$0200–$07FF` region, the screen itself).
- **Results:** errors per chip (main/aux × bits 0–3/4–7) and speed, failed bits per bank, **whole-byte errors** per
  bank (both halves of a byte wrong, which one chip can't do by itself), and the first failure (bank, address,
  speed, written/read, language-card bank or code fetch).
- **Error log:** press **E** on the final results screen: the first 20 errors (up to 4 per region and speed) with
  bank, address, speed, test (ADDR, MARCH, CODE, ZP), the value written and the value read, and the
  language-card bank.
- **Screen output without the ROM:** the tests overwrite zero page, the stack and the screen holes, where the
  ROM's output routines keep their state, so RAMDIAG writes characters into text page 1 itself (`HOME`, `COUT`,
  `PRBYTE` in `ramdiag.s`) and never calls the ROM. The model checks compare the model's text page with the
  printed results.
- Not yet: the diagnosis line (milestone 3).

Model output for a 128EX with main language-card bank 1 bit 0 stuck low and aux `$4100–$41FF` bit 6 wrong at
2.3 MHz only (regions shrunk for the model, so the counts are small):
```
RAMDIAG M2  LASER 128EX
ROM 6.0X   PASS 2 FULL


CHIP            1 MHZ 2.3 MHZ 3.6 MHZ
MAIN U8   0-3    3072    3072    3072
MAIN U9   4-7       0       0       0
AUX  U7   0-3       0       0       0
AUX  U10  4-7       0    1536       0

FAILED BITS: MAIN $01  AUX $40
FIRST ERROR: MAIN $D001 1 MHZ
WROTE 8B READ 8A LC BANK 1

DONE.  ANY KEY: MENU
CTRL-RESET: QUIT (RAM IS OVERWRITTEN)
```

## Hardware results
| Date | Build (disk CRC32) | Machine | Result |
|---|---|---|---|
| 2026-12-01 | M1 `403bd4c3` | 128EX S/N 1002869 | detected; frames 1417/1417/3248/4677; 4 full passes, main RAM, no errors |
| 2026-12-01 | M1 `403bd4c3` | EX/2 S/N 1001583, New Laser 128 S/N 151202, original S/N 59554 (ROM 3.0X) | detected; 3 full passes each, no errors |
| 2026-12-01 | M2 `800c42d2` | 128EX S/N 1002869 | ran; status unreadable while main `$0200–$9FFF` was tested, results drawn badly after a stop (both fixed) |
| 2026-12-01 | M2 `6c794ede` | 128EX S/N 1002869 | all 128K at 1, 2.3 and 3.6 MHz; 4 full passes, no errors; status and results screen fine |
| 2026-12-01 | M2 `6c794ede` | EX/2 S/N 1001583, New Laser 128 S/N 151202, original S/N 59554 | 3 full passes each, no errors |
| 2026-12-03 | M3 `71a926d0` | 128EX S/N 1002869, 41464-10 | no errors; `DIAGNOSIS: NO ERRORS FOUND.` |
| 2026-12-03 | M3 `71a926d0` | 128EX S/N 1002869, one Sharp LH2464-12 in U8, 3.6 MHz | errors; diagnosis `RAM TOO SLOW OR TIMING` (whole bytes in main), as expected |
| 2026-12-01 | M2 `6c794ede` | **128EX S/N 1002869 with the four old Sharp LH2464-12 refitted** | **acceptance test passed:** errors at 3.6 MHz only, in all four chips (after 1 full pass: U8 290, U9 277, U7 15, U10 16; 0 at 1 and 2.3 MHz); failed bits `$FF` in main and aux; first error main `$A3F1` at 3.6 MHz, wrote `08` read `60`. Matches the 2026-11 finding that all four were marginal at 3.6 MHz. Photo `docs/ref/ramdiag-m2-128ex-1002869-sharp-lh2464-12.webp` |

## Using it
Boot `dist/RAMDIAG.po` from the FloppyEmu. The menu shows the model, the ROM version and the frame counts; press
RETURN to start. Any key stops a looping run. Ctrl-Reset reboots (RAM has been overwritten, so there is nothing to
return to). If the machine hangs, note the NOW line: which speed and region.

## Building
`python3 software/ramdiag/build.py`. Sources: `zp.s` (shared zero-page names), `ramdiag.s` (the program),
`engine.s` (the page tests), `kernel.s` (the engine's entry at `$D000`). The build:
1. assembles the kernel (`zp.s` + `kernel.s` + `engine.s`) at `$D000`;
2. assembles the program (`zp.s` + `ramdiag.s` + `engine.s` + the kernel as data) at `$1000` and at `$A000`, and
   makes the relocation table from the difference (every differing byte must differ by `$90`);
3. writes the file as `JMP loader`, the image padded to 8K, then the loader, so that copying the image down to
   `$1000` can't overwrite the loader;
4. runs eleven model checks (`sim65.py`, logic only) on a model Laser with //e memory switching (RAMRD, RAMWRT,
   ALTZP, the language card), a VBL flag, a synthetic ROM banner, scripted keys, and faults on data reads or on
   instruction fetches; regions are shrunk (patched tables) so it runs in about 30 s;
5. writes `dist/RAMDIAG.SYSTEM` and `dist/RAMDIAG.po` (reproducible).

| Check | What it shows |
|---|---|
| Original, ROM 3.0X, full size, quick | detection; all 128K with no errors; no `$C074` writes |
| 128EX: main LC bank 1 bit 0; aux bit 6 at 2.3 MHz | U8 at every speed, tagged LC BANK 1; U10 in the 2.3 MHz column only; no whole-byte errors |
| 128EX: aux `$4300` reads `$00` at 3.6 MHz, then **E** | whole-byte errors counted; the error log lists only that address |
| New Laser 128: main `$0080` bit 3; aux `$0140` bit 7 | zero page → U36, stack → U40; 1 MHz only |
| 128EX: code fetches wrong in main page `$40` at 3.6, aux page `$42` at 2.3 | only the execution test sees them: U8 at 3.6, U10 at 2.3, CODE FETCH |
| EX/2: aux LC bank 2 bit 1 at 3.6, 3.6 MHz only | U7?, tagged LC BANK 2; only that column tested |
| Loop mode | a key stops it |
| Main page `$41` reads page `$40` | the quick pass catches an address fault |
| No banner | "unknown model", no speed writes |
| Every scenario above | the expected diagnosis lines (milestone 3) |
| 128EX: main `$4000` page bit 5 wrong at 3.6 MHz only | `ONLY AT 3.6 MHZ`, `IN MAIN U9 ONLY: THAT CHIP IS TOO SLOW` |
| 128EX: main `$4000` page reads `$00` at every speed | `AT 1 MHZ TOO`, `WHOLE BYTES IN MAIN`, `NOT ONE CHIP` |

## Files
`ramdiag.s`, `engine.s`, `kernel.s`, `zp.s`: the program. `build.py`: build and model checks. `dist/`: built files.
