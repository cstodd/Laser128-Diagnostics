# RAMDIAG

A bootable RAM test for the Laser 128 family that names the failing chip and runs at every CPU speed. Design:
`docs/ramdiag-design.md`. Chip maps: `docs/machines.md`.

## Status: milestone 1 (model-checked only; not yet run on hardware)
- Detects the model: ROM banner (read through `$C007`, as the ROMs do), then a frame count on `$C019` at each
  `$C074` setting (`$00`, `$40`, `$80`, `$C0`). Accelerator = count at `$80` ≥ `$700`, VTech's own rule.
- Menu: **S** speeds (all / one; accelerated machines only), **T** quick then full / quick only, **L** loop on/off,
  **RETURN** start.
- Tests **main RAM `$0200–$BFFF`** at each selected speed: address-in-data (the quick test), then March C- with
  `$00/$FF` and `$55/$AA` (full passes). The program moves itself between `$1000` and `$B000` so it can test the
  memory it was in.
- Counts errors per chip (bits 0–3, bits 4–7) and speed, the failed bits, and the first failure.
- Not yet: aux RAM, the language cards, zero page and stack, the execution test (milestone 2); the diagnosis line
  (milestone 3).

## Using it
Boot `dist/RAMDIAG.po` from the FloppyEmu. The menu shows the model, the ROM version and the frame counts; press
RETURN to start. Any key stops a looping run. Ctrl-Reset reboots (RAM has been overwritten, so there is nothing to
return to).

Please report, per machine: the menu's model line, ROM version, the four frame counts (or the one count) and the
accelerator line; then the results screen after a few passes.

## Building
`python3 software/ramdiag/build.py`: assembles `ramdiag.s` at `$1000` and at `$B000`, makes the relocation table
from the difference, runs seven model checks (`sim65.py`, logic only), and writes `dist/RAMDIAG.SYSTEM` and
`dist/RAMDIAG.po` (reproducible). The checks model a Laser with a VBL flag (17,024-cycle frames), a speed register,
a synthetic ROM banner, scripted keys and injected faults:

| Check | What it shows |
|---|---|
| Original, ROM 2.7X | detection; full-range quick pass with no errors; no `$C074` writes |
| 128EX, bit 5 bad at 3.6 MHz | accelerator found; errors in U9 (bits 4–7), 3.6 MHz column only |
| New Laser 128, bit 1 stuck in page `$0F` | no accelerator, 1 MHz only; U36 (bits 0–3); region B covered |
| EX/2, 3.6 MHz only | speed menu; only that column tested |
| Loop mode | a key stops it |
| Page `$41` reads page `$40` | the quick test catches an address fault |
| No banner | "unknown model", no speed writes |

## Files
- `ramdiag.s`: the program. `build.py`: build and model checks. `dist/`: the built files.
