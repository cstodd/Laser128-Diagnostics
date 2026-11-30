# C019TEST: is `$C019` a vertical-blank flag on Lasers?

A bootable disk that answers one question for RAMDIAG's model detection (`docs/machines.md`): does bit 7 of
`$C019` (RDVBLBAR on a //e) follow the vertical blank on a Laser? If it does, RAMDIAG can time a loop between
VBL edges at 1 and 3.6 MHz and tell a 128EX from a New Laser 128.

## Using it
1. Put `dist/C019TEST.po` on the FloppyEmu (5.25" mode) and boot the Laser from it.
2. Don't touch the keyboard. The program samples `$C019` 3000 times, three times over, and prints how often
   bit 7 was high, then a verdict. It takes under a minute.
3. Write down (or photograph) the three lines and the verdict, with the machine and its serial number.
4. Any key runs it again. To rerun later from BASIC: `RUN C019TEST`.

## Reading the result
| Result | Meaning |
|---|---|
| about 73% (or about 27%) every run | a working VBL flag (70 of 262 lines are vertical blank; 27% means the polarity is inverted, as on a IIgs) |
| 0% or 100% | stuck: not wired, or not a VBL flag |
| about 50% | floating bus or keyboard data: not a VBL flag |
| anything else | unclear; report the numbers |

The verdict bands are 15–40% and 60–85%. The keyboard strobe is cleared before each run, because on a //e the
low `$C01x` reads also return keyboard data, and an unwired `$C019` might return the strobe in bit 7.

## Files
- `c019test.bas`: the Applesoft listing (the same program is on the disk as `C019TEST`; `STARTUP` runs it).
- `build.py`: tokenizes it, checks the round trip and that every message fits 40 columns (model-only checks;
  nothing here emulates Applesoft or the Laser), and writes `dist/C019TEST.po` (reproducible).
