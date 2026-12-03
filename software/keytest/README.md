# KEYTEST: the Laser 128 keyboard, key by key

Design: `docs/keyboard-video-design.md`. Current build CRC32 **c8bcdce0**, model-checked only. The first build
(bb8ee782) had one run by the owner (2026-12-03, machine not recorded); see *Hardware results* below.

## Using it
Boot `dist/KEYTEST.po`. Turn CAPS LOCK off (light out), then RETURN starts the guided test, F the free mode.

**Guided test.** A map of the keyboard (rows 3–8) shows each key in turn **flashing**; press it once, for about
half a second. The prompt says exactly what to do, e.g. `HOLD LEFT SHIFT, PRESS A` or `KEYPAD 7`. Keys that pass
turn **inverse**. Each key gets one verdict:

| Verdict | Meaning |
|---|---|
| OK | one code, the right one |
| DOUBLE | more than one code from one press: a second code while the key is still held, within 0.5 s, or within 0.1 s after release (bounce) |
| WRONG | only another code, then nothing for 10 seconds (shown in the summary as `[=7B`) |
| NONE | nothing within 10 seconds: skipped, so a dead key doesn't stall the test |

A wrong key does **not** end the step: the screen says `WRONG KEY $77: TRY AGAIN (10 S: SKIP)` and the test waits
for the right key again (10 s more), so a slip doesn't throw the test off. A key that only ever sends the wrong code
ends as WRONG after 10 s. The summary counts the slips (`WRONG KEYS RETRIED: n`).
| STUCK | still held after 5 seconds |

The order is row by row: F1–F10; ESC, 1–0, -, =, DELETE, keypad `*` `/`, PAUSE, BREAK; TAB, Q–P, [ ] \, keypad
7 8 9 -; CONTROL (with A), A–L, ; ', RETURN, keypad 4 5 6 +; left SHIFT (with A), Z–M, , . /, right SHIFT, keypad
1 2 3, ENTER; CAPS LOCK (on, then off again, each with A), `, open Apple, SPACE, closed Apple, the four arrows,
keypad 0 and . (91 steps, 90 keys; RESET is left out). Letters pass in either case. The Apple keys (the open and
closed triangles) are read at `$C061`/`$C062`, as on a //c: they work on the Laser (owner, 2026-12-03). CAPS LOCK
latches, and while it is on the Laser seems to report a key held, so its two steps judge the code only and never
look at the held flag.

The screen uses the alternate character set: the triangles and the arrows show as their **MouseText** glyphs, and
the flashing key is flashed by the program (the alternate set has no flashing characters). The summary lists the problem keys by short name (keypad
keys start with K, e.g. `K7`).

**Free mode.** Shows every code as it arrives, the key names that send it (from Tech Ref Table 6.2: many keys share
codes, e.g. F2 and Ctrl-A), whether a key is held now, the Apple keys, `$C063` (SHIFT on a //e with the shift-key wire; unknown on a Laser:
does it change with SHIFT?), and counts presses and doubles. For chasing
an intermittent key. Ctrl-Reset quits (both modes).

## Hardware results
- **First run** (owner, 2026-12-03, CRC32 bb8ee782, machine not recorded): the map and test ran. Problems, fixed in
  c8bcdce0 (model-checked only): a wrong key ended the step, so one slip threw the rest off; the arrows were drawn
  as `< > V ^`, and the `^` (up arrow) was mistaken for the `/?` key; turning CAPS LOCK on held the test until it
  was turned off again and then counted a DOUBLE. The open and closed triangles register on their own; CONTROL
  and SHIFT don't (expected: they make no code alone and are tested with A).
- **Second run** (owner, 2026-12-03, CRC32 c8bcdce0, the 128EX with the oxidized keyboard; serial to confirm,
  presumably 1002869): the triangles and arrows show as MouseText glyphs; a wrong key waits for the right one.
  CAPS LOCK, SHIFT and CONTROL register only together with another key (nothing on their own, in free mode too).
  `$C063` does not change while SHIFT alone is held, but shows SHIFT while another key is held with it. Every key
  registers; the trouble keys on that keyboard are **C and Z**, which need a hard press (oxidized contacts).
- Parked (owner): a better test for SHIFT, CONTROL and CAPS LOCK (one idea: hold them with the nearest working key,
  which a badly failing keyboard makes hard); an HGR-drawn keyboard map, as a later milestone. Free mode is good
  enough for most diagnosis.

## Built from
- `keytest.s`: the program (runs at `$2000`, writes the screen itself, calls no ROM routine; times everything in
  video frames from `$C019`).
- `build.py`: the keyboard layout as a table (from Tech Ref v1 Fig 6.2 a and Table 6.2: **to be checked against
  the owner's machines**; the 128EX and EX/2 keyboards are not confirmed to match), the generated tables, RAMDIAG's
  screen routines, and the model checks: a scripted keyboard (codes, hold times, bounces, Apple keys) on RAMDIAG's
  model Laser. Guided test: every key right except E bouncing, `[` always sending `$7B` and F7 dead, a slip (W
  before Q), and CAPS LOCK modelled as reading "key held" while on → `88 OF 91 OK`, `WRONG: [=7B`,
  `DOUBLE: E(2)`, `NONE: F7`, `WRONG KEYS RETRIED: 2`. Free mode: codes, names, one double counted. Logic only
  (the model does not draw MouseText or check flashing).
