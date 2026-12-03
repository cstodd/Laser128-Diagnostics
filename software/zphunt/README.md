# ZPHUNT (ZPPROBE 4): where do the lost writes go?

For the 128EX. ZPPROBE 3 showed that with a Sharp LH2464-12 in U8, at 3.6 MHz, right after a heavy language-card
fill, zero page,X writes to main RAM **stop landing** from a random point to the end of the loop (8 of 50 runs);
with the 41464-10 never (`docs/machines.md`, 128EX notes). ZPHUNT asks where those writes go.

## What it does
It repeats exactly that case (complement in page 0 at 1 MHz; 3.6 MHz; fill and check the language card bank 2;
zero page,X writes of offset ^ `$5A`; check at 1 MHz) up to 255 times. Before each attempt it puts a marker
(`$C3`) everywhere it can check afterwards. On the first failure it lists the bytes that changed:

| Area | Where | Expected |
|---|---|---|
| MAIN | `$0200–$03FF`, `$0800–$93FF`, `$A800–$BFFF` | the marker |
| CODE | the program, `$A000–$A7FF` | its copy at `$9800–$9FFF` (then restored) |
| LC2 | language card bank 2, `$D000–$FFFF` | each byte = its address's low byte (left by the fill) |
| LC1 | language card bank 1, `$D000–$DFFF` | the marker |
| AUX | aux `$0000–$01FF` | the marker |

A lost write is the value (offset ^ `$5A`), so a change at offset `$D4` holding `$8E` is the lost write to
`$00D4` found. "NONE" means the writes went nowhere ZPHUNT looks: not into main RAM outside the screen, zero page
and stack, nor the language card, nor aux zero page and stack. Aux `$0200–$BFFF` is not checked.

Not checked: main page 1 (the stack), the screen `$0400–$07FF`, `$9400–$97FF` (the aux copy and variables),
aux `$0200–$BFFF`. If a write lands in the program's own code it may crash before it can report; then note when.

## Building
`python3 software/zphunt/build.py` writes `dist/ZPHUNT.po` (reproducible). It uses ZPPROBE's build (RAMDIAG's
screen routines, the loader to `$A000`) and RAMDIAG's model Laser. The model can't lose a write by itself, so the
checks intercept the zero page,X store on a chosen attempt and, from offset `$D4`, move the write elsewhere:
no failure (all 255 attempts, 3 in the model); writes moved to main `$50xx`; into the program area (`$A7xx`,
found as CODE and restored); and into aux zero page. Logic only.
