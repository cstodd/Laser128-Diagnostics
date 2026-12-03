# KEYTEST and VIDTEST: design (Dec 2026)

The next two diagnostics after RAMDIAG.

## Owner's decisions (2026-12-03)
1. **Separate disks first** (KEYTEST.po, VIDTEST.po); a combined menu disk later.
2. **VIDTEST advances automatically**: each screen for a few seconds; any key holds it, another key continues.
3. **KEYTEST goes row by row** across the whole keyboard (keypad, F-keys and combinations included).
4. **KEYTEST first.**

## Facts they rest on
From the *LASER 128 Technical Reference Manual* v1 (`docs/ref/Laser128-TechRef-v1.pdf`), chapter 6.1, printed
pp. 72–76 (PDF +3):
- 90 keys: typewriter layout, a **numeric keypad**, **ten function keys** F1–F10, PAUSE, BREAK, the two Apple keys
  (filled and open triangle), four cursor keys, CONTROL-RESET. Auto-repeat. A back-panel switch selects the USA
  (STD) or Dvorak (ALT) layout (Fig 6.2 a/b). Front-panel lights: POWER, DISK, CAPS LOCK; switches on the keyboard
  row: 40/80, PARALLEL/SERIAL, COLOR/MONO (Fig 6.1).
- **Codes (Table 6.2):** keypad digits, `.`, `+`, `-`, `*`, `/` send the same codes as the main keys; ENTER sends
  `$0D` like RETURN; F1–F8 send `$00`–`$07`, F9 `$0C`, F10 `$18` (the same as Ctrl-@ … Ctrl-G, Ctrl-L, Ctrl-X);
  PAUSE `$13`, BREAK `$03`; cursor keys `$08` `$15` `$0A` `$0B`.
- **Hardware (Table 6.3):** `$C000` bit 7 = a key has been pressed, bits 0–6 the code; **`$C010` bit 7 = a key is
  held down now** (reading `$C010` also clears the strobe).
- The Apple keys (open and closed triangles) read at `$C061` / `$C062` bit 7, as on a //c (owner's first KEYTEST
  run, 2026-12-03). SHIFT and CONTROL alone make no code. CAPS LOCK latches; while it is on, the test behaved as if
  a key were held (`$C010` bit 7), a guess from that run. On the 128EX (owner, 2026-12-03, KEYTEST c8bcdce0):
  CAPS LOCK, SHIFT and CONTROL register only together with another key; `$C063` shows SHIFT only while another
  key is held with it, not SHIFT alone.
- The keyboard encoder of the original Laser 128 is an 8048 (U69, sheet E-9); the later models' is not known.
- Whether the 128EX and EX/2 have the same 90-key layout is not confirmed (the owner can tell from the machines).

For video: the //c-compatible modes (40/80-column text, normal/inverse/flashing, MouseText, lo-res, hi-res, double
lo-res, double hi-res, mixed modes, pages 1 and 2); the original Laser 128's Quad Hi-Res (`cstodd/Laser128-QHGR`);
and the **128EX's shadow video RAM** (U35/U36, D-100): every CPU write to display memory also goes there and only
the video circuit reads it, so **RAMDIAG can't test it, but a video test can**: a fault shows on screen.

## KEYTEST
### Guided test (the main one)
The screen shows a small map of the keyboard. One key is highlighted; you press it; the test checks what arrives
and moves on. Because the test knows which key it asked for, keys that share a code are no problem. For each key:
- **OK**: one press, one code, the right code.
- **WRONG**: a different code (wiring, matrix or switch fault, or the STD/ALT switch). After the owner's first run:
  a wrong code doesn't end the step (a slip would throw the test off); the test says so and waits for the right
  key, and only ends as WRONG if 10 s pass with no right code.
- **DOUBLE**: two or more codes from one press (bounce: the "keyboard unreliable" symptom). Counted using `$C010`:
  codes that arrive while the key is still held down, faster than auto-repeat would send them.
- **NONE**: nothing within a timeout (about 10 seconds), so a dead key can't stall the test; it moves on by itself.
- The time the key was held (from `$C010`), to spot keys that only make contact briefly.

At the end: a summary map with every key marked OK / WRONG / DOUBLE / NONE, and the counts.

Keys that make no code (SHIFT, CAPS LOCK, CONTROL alone, RESET) are tested in combination: for example "hold
SHIFT and press A" expects `$41`. The Apple keys are read at `$C061`/`$C062`, if that works on the Laser.

### Free mode
Any key shows its code, its name(s) from Table 6.2, whether a key is held down now, the Apple keys, and a running
count of presses and repeats. For chasing an intermittent key by pressing it over and over.

## VIDTEST
**Built** (2026-12-03, `software/vidtest/`, now CRC32 f7dcd638; the first build looked great on the 128EX); the README there has the screen
list, what to look for, and the memory sweep. Differences from the table below: the 80-column screens show every
code twice (aux, then main) so a bank fault shows as a mismatched pair; the hi-res page 2 screen also shows text
page 2 in its 4 text lines; the sweep fills row by row in screen order so an address fault shows as a change ahead
of the edge, and the CPU reads each page back, separating RAM faults from video-side faults.

A sequence of test screens. Each pattern is chosen so that a stuck bit, a wrong address line or a bad character in
the video ROM stands out to the eye:

| Screen | What it shows | What a fault looks like |
|---|---|---|
| 40-column text | all 256 character codes; then normal, inverse, flashing | a wrong or broken character |
| 80-column text | the same from aux and main | a column of wrong characters |
| MouseText | ALTCHARSET on | wrong symbols |
| Lo-res | 16 colour bars; a checkerboard | a wrong colour or stripe |
| Hi-res | colour bars, white, a one-pixel grid, then one bit at a time across the screen | a missing or stuck line of pixels |
| Double hi-res | 16 colour bars | wrong colours in alternate bytes (aux) |
| Mixed modes, page 2 | graphics with 4 text lines; page 2 | wrong page or mode switching |
| Memory sweep | every display byte stepped through bit patterns, page 1 and 2, main and aux | pixels that don't change: a stuck bit in display memory, or in the 128EX's shadow video RAM |

Quad Hi-Res (original Laser 128 only) could come later, from the QHGR work.

## Shared decisions
1. **(owner) One disk or two?** Separate KEYTEST and VIDTEST disks are simplest to start. Later, one diagnostics
   disk with a small menu that starts RAMDIAG, KEYTEST or VIDTEST (RAMDIAG itself has no room left).
2. **(owner) VIDTEST pacing**, given the unreliable keyboard: advance automatically (each screen for a few
   seconds, any key holds the current screen, another key continues), or one key per screen.
3. **(owner) KEYTEST order**: row by row across the keyboard (simplest to follow), or a shorter "quick" set first
   (letters and digits) and the rest after.
4. Both write the screen themselves, never through the ROM, and exit with Ctrl-Reset, like RAMDIAG.
5. Model checks as before (`sim65.py`: scripted keys with timing for KEYTEST, screen-memory checks for VIDTEST).
   The model can't show what the picture looks like, so VIDTEST's real test is the owner's eyes; photos go in
   `docs/ref/`.
