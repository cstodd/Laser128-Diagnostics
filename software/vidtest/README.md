# VIDTEST: the Laser 128 display, screen by screen

Design: `docs/keyboard-video-design.md`. Built and model-checked (CRC32 **4191d336**); **not yet run on hardware**.

## Using it
Boot `dist/VIDTEST.po`. A list of the screens shows for 10 s (any key starts at once). Then the screens change by
themselves, about 4 s each. **Any key holds a screen; any key again goes on** (both debounced, for an unreliable
keyboard). After the last screen, a results screen for 10 s, then the whole sequence again with the pass count
going up. Ctrl-Reset quits.

| # | Screen | Look for |
|---|---|---|
| 1 | 40 columns, all 256 character codes in a 16 × 16 grid (row = high digit, column = low digit), primary set | a wrong or broken character; `00`–`3F` inverse, `40`–`7F` flashing, `80`–`FF` normal |
| 2 | the same with the alternate set | `40`–`5F` MouseText (the triangles at `40`/`41`, arrows at `48 4A 4B 55`), `60`–`7F` inverse lower case |
| 3 | 80 columns, every code **twice**: left from aux RAM, right from main | each pair must be two of the same character |
| 4 | the same with the alternate set | as 2 and 3 |
| 5 | lo-res, 16 color bars `0`–`F` above 4 text lines (mixed mode) | a missing, wrong or repeated bar (`5` and `A` are both grey) |
| 6 | lo-res checkerboard, full screen | an irregular block |
| 7 | hi-res, 8 color bars `BLK GRN VIO WHT BLK2 ORNG BLUE WHT2`, 4 text lines | BLK2/WHT2 (high bit set) look like BLK/WHT |
| 8 | hi-res one-dot grid: a line every 8 rows and every 7 dots, full screen | a missing or doubled line |
| 9 | **hi-res page 2 and text page 2**: the same 8 colors as bands across, 4 text lines | bands, not bars (page 1 had bars); the text says page 2 |
| 10 | double hi-res, 16 color bars (COLORTEST's layout and numbering) | a missing or wrong bar |
| 11 | **memory sweep**, about 40 s (below) | |

**The sweep** fills each display page row by row, top to bottom, slowly enough to follow: 80-column text pages 1
and 2 (four fills each: `$00 $FF $55 $AA`, every bit both ways), double hi-res pages 1 and 2 (white, then black:
bits 0–6 of main and aux), hi-res pages 1 and 2 (orange, then green: they differ only in bit 7, the bit only hi-res
shows). Watch the edge of each fill: **nothing should change ahead of it, and nothing should stay behind it** (a
dot or character of the old fill). After each fill the CPU reads the page back.

**The results screen** lists, for text and hi-res pages 1 and 2, main and aux, the bytes that read back wrong over
all passes (`OK` when none). A number there is a RAM fault, which RAMDIAG will place. A screen that looked wrong
while the results say OK points at the video side: the video circuit or character ROM, and on a 128EX also the
**shadow video RAM U35/U36**, which only the video circuit reads (`docs/machines.md`); this sweep is the only test
of it. Bit 7 of aux hi-res memory is never displayed, so it is checked only by the CPU read-back.

**Color through an A2C DVI or similar adapter:** set the Laser's COLOR/MONO switch to **MONO** and the adapter to
color (found in `cstodd/Laser128-QHGR`): on COLOR the graphics show in black and white.

## Built from
- `vidtest.s`: the program (runs at `$6000`, copied there by a loader at `$2000`, because the hi-res pages are
  `$2000`–`$5FFF`; writes the screen itself, calls no ROM routine; times everything in video frames from `$C019`).
  80STORE stays off, so `PAGE2` always selects display page 2; aux memory is written with RAMWRT and read back by a
  small routine copied to `$0140` (page 1 is not switched by RAMRD).
- `build.py`: the screen images (text and lo-res), the hi-res and double hi-res line tables (colors from
  `cstodd/Laser128-QHGR`'s COLORTEST, hardware-tested), the mode setters, the screen sequence, RAMDIAG's screen
  routines, and the model checks on RAMDIAG's model Laser: every screen's memory and soft switches when shown,
  4 s apart; the sweep leaving each page with its last fill; the results all OK; injected read faults (aux `$0900`
  bit 3, main `$4000` bit 7) reported as `TEXT PAGE 2` aux 2 and `HI-RES PAGE 2` main 1; a key holding a screen.
  **Logic only:** the model draws nothing, so whether the screens look right is for the owner's eyes.

## Hardware results
None yet.
