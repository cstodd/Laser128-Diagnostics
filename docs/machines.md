# The Laser 128 models: identification and RAM layout

What the diagnostics need to know about each machine. Every fact has a source; **?** means not yet known.

## Models
| Model | ROM versions | CPU speeds | System RAM | Notes |
|---|---|---|---|---|
| Original Laser 128 | VTech 860801/860915, 2.7, 2.9, 3.0 | 1 MHz | 128K (main + aux) | Quad Hi-Res; no `$C074` |
| New Laser 128 | 3.3, 3.5, probably some 4.x | 1 MHz | 128K | redesigned gate arrays; `$C074` written by the ROM but no accelerator (to confirm) |
| 128EX | 4.x, 6.0 | 1 / 2.3 / 3.6 MHz | 128K + 64K shadow video RAM | 1 MB expansion RAM card fitted |
| 128EX/2 | 6.1 | 1 / 2.3 / 3.6 MHz | 128K + 64K shadow video RAM (photo) | MSM6242 clock at `$C078`, MIDI |

Source: `cstodd/Laser128-ROMHacks` `docs/models-and-versions.md` (ROM survey, the 1989 User's Guide, the 1988 EX/2
ad). Owner's machines: see `CLAUDE.md`. Note the owner's New Laser 128 runs ROM 6.0, so **the ROM alone can't
tell a New Laser 128 from a 128EX**.

## Detecting the model (plan)
1. **ROM version:** find the banner ("ROM Version n.n" / "128EX/2 ROM Version 6.1", high-bit ASCII) in the ROM
   and read the version. 2.x/3.0 or VTech's 1986 ROMs → original Laser 128; 6.1 → EX/2.
2. **Accelerator present?** (separates 128EX from New Laser 128 on 3.3–6.0 ROMs): set 2.3 MHz (`$C074` = `$80`)
   and count a fixed loop over one frame of the vertical-blank flag `$C019`. This is **VTech's own method**: the
   speed-key routine at `$CE4F` in ROMs 3.5, 4.3 and 6.0 (chip offset `$0E4F`, main `$C800` bank) does exactly
   that, with a 12-cycle loop (`INX`/`BNE`/`INY`, `BIT $C019`, `BPL`/`BMI`), and stores the new speed in `$07FE`
   only if the count reaches `$700` (1792 loops, i.e. the CPU ran faster than about 1.26 × 1 MHz). If a frame is
   17,024 cycles as on the original Laser 128 (Tech Ref v1; assumed for the others), one frame is about 1419 loops at 1 MHz and about 3260 at
   2.3 MHz. So on a New Laser 128 the check fails and the speed keys do nothing, which matches the owner's
   New Laser 128 (S/N 151202) with the 6.0X boot menu (`cstodd/Laser128-ROMHacks` `docs/boot-menu-research.md`).
   Called from `$FA0E` (speed keys at reset; chip `$3A0E`) and chip `$5645` (6.0). ROM 6.1 (EX/2) has no `$C019` test: it sets the
   speed from its saved settings without checking. RAMDIAG will use the same test, and print the counts.
3. **EX/2 cross-check:** the clock at `$C078` (`cstodd/Laser128-ROMHacks` `docs/ex2-settings-and-clock.md`).

### `$C019` on real Lasers
Bit 7 of `$C019` is a vertical-blank flag, low during vertical blank as on a //e (the `$CE4F` routine above waits
for high, then low, then counts one frame). Measured with C019TEST (`software/c019test/`, disk CRC32
`8f73b24a`): the share of reads with bit 7 high.

| Machine | Result | Verdict |
|---|---|---|
| 128EX S/N 1002869 (ROM 6.0X), 2026-12-01 | 83%, 83%, 83% | works like a VBL flag |
| New Laser 128 S/N 151202 (ROM 6.0X), 2026-12-01 | 83%, 83%, 83% | works like a VBL flag |
| 128EX/2 S/N 1001583 (ROM 6.1X), 2026-12-01 | 76%, 77%, 76% | works like a VBL flag |
| Original Laser 128 S/N 59554 (ROM 2.7), 2026-12-01 | 83%, 83%, 83% | works like a VBL flag |

The flag works on all four models. The original, the New Laser 128 and the 128EX read exactly 83%; the EX/2 reads
76–77%. Both differ from the //e's 73%. The original has 266 lines per field (Tech Ref v1, below), so the flag is
low for about 45 of 266 lines there; the others probably share that frame (a guess), which would make it about 62
lines on the EX/2. So the EX/2's video timing differs from the others; why is not known. It doesn't matter for
timing: only the edges are used.

### Frame counts and speeds (RAMDIAG)
RAMDIAG counts the ROM's 12-cycle loop over one `$C019` frame after each `$C074` write (`software/ramdiag/`).

| Machine | RAMDIAG | `$00` | `$40` | `$80` | `$C0` |
|---|---|---|---|---|---|
| 128EX S/N 1002869, 2026-12-01 | M1, CRC32 403bd4c3 | 1417 | 1417 | 3248 (×2.29) | 4677 (×3.30) |
| 128EX/2 S/N 1001583, 2026-12-01 | M1, CRC32 403bd4c3 | 1417 | 1417 | 3248 (×2.29) | 4677 (×3.30) |
| New Laser 128 S/N 151202, 2026-12-01 | M1, CRC32 403bd4c3 | 1417 | 1417 | 1417 | 1418 |
| Original Laser 128 S/N 59554 (ROM 3.0X fitted), 2026-12-01 | M1, CRC32 403bd4c3 | 1417 (no `$C074` writes) | | | |

- **All four have the same frame length** to within one loop (12 cycles), and the original's is documented as
  17,024 cycles (Tech Ref v1). The EX/2's different `$C019` duty (76–77%) is not a different frame length.
- **The New Laser 128 ignores `$C074`:** the same count at every value (the 1418 is one loop of jitter).
- **The EX/2's speeds equal the 128EX's**, count for count.
- `$00` and `$40` are both 1 MHz. 1417 loops is about 17,000 cycles, which fits a 17,024-cycle frame (64 × 266, as
  on the original) or the //e's 17,030; the loop's overhead is too coarse to tell them apart.
- The ratios are the speed *of this loop*, which reads `$C019` every 12 cycles. If each I/O read costs about 0.5 µs
  whatever the speed (a guess: I/O kept at 1 MHz timing) and the fast clocks are F14M/6 and F14M/4 (also a guess),
  both ratios fit: 11/2.34 + 0.54 µs and 11/3.52 + 0.51 µs per loop. Code that runs from RAM, like RAMDIAG's tests,
  should run nearer the full speed. Not measured.

## System RAM chips
Each 64K bank is two 64K × 4 DRAMs (18-pin, 4464 / 41464 type): one holds data bits 0–3, the other bits 4–7. So
"bank + nibble" names one chip.

| Model | Main bits 0–3 | Main bits 4–7 | Aux bits 0–3 | Aux bits 4–7 | Source |
|---|---|---|---|---|---|
| Original Laser 128 | **U65** | **U66** | **U67** | **U68** | Tech Ref **v1** sheet E-9 (PDF page 209): U65 IO1–4 = MD0–3, U66 = MD4–7 (both on MCAS), U67 = AD0–3, U68 = AD4–7 (both on ACAS1); Fig 4.18 and §8.4 (printed p. 124): main on MCAS, aux on ACAS, common RAS. `docs/ref/orig128-system-ram-e9.webp`, `orig128-ram-block-fig4-18.png`. Chips confirmed by the owner's photo |
| New Laser 128 | **U36** | **U35** | **U39** | **U40** | Tech Ref v2 D-93 ("New Laser 128 sheet 3 of 6"): U36 MRD0–3, U35 MRD4–7, U39 ARD0–3, U40 ARD4–7; buffers U42 (main, MAINOE), U43 (aux, AUXOE); `docs/ref/new128-system-ram-d93.png`. **Board confirmed** on S/N 151202 (owner's photo) |
| 128EX | **U8** | **U9** | **U7** | **U10** | Tech Ref v2 D-100 (128EX sheet 2): U8 D0–3 and U9 D4–7 on RCAS; U7 D0–3 and U10 D4–7 on ACAS (A = aux, as the New 128 sheet labels it); buffer U17; `docs/ref/128ex-system-ram-d100.png`. Service text (D-88): "U7, U8, U9 and U10 are the system RAM" |
| 128EX/2 | U8 *(inferred)* | U9 *(inferred)* | U7 *(inferred)* | U10 *(inferred)* | not in the Tech Ref v2. Owner's photos show the 128EX's U-numbers in the 128EX's places (main RAM U7–U10, video RAM U35/U36, disk RAM U37), so the 128EX map is assumed; which chip holds which bits is **not confirmed** (a real fault, or the EX/2 schematic, would confirm it) |

Other RAM, not tested by the CPU: 128EX video shadow RAM U35/U36 (D-100; written along with display memory, read
only by the video circuit, so faults show on screen, not in RAMDIAG); disk-controller RAM U37 (D-86/D-88).

Hardware notes:
- Original Laser 128 S/N 59554 (owner's photos, 2026-12-01, `docs/ref/orig128-*-59554.webp`): four Toshiba
  **TMM41464P-15** (64K × 4, 150 ns), date codes 8635/8636 (weeks 35–36 of 1986), **soldered**, in a box marked
  "RAM" at the right rear under the drive, as on the New Laser 128. From the back to the front: U65, U66, U67, U68.
  Between them and the ports is J13, a 30-pin "MEM. EXP. CON." header found only on this board, with no mounting
  provision for a card; whether a card was ever sold for it is not known. The "CHAR GEN" video ROM
  (VT27-0430-0) is socketed by the owner (for the Quad Hi-Res dump), not originally.
  The **daughterboard** (702052C, 35-2103-07) is the **NTSC clock board** (Tech Ref v1 §8.6, printed pp. 127–129,
  Fig 8.10(a)): crystal oscillator XTAL3 (14.31818 MHz, U26 74S04, trimmer VC1), modulo-57 and modulo-56 dividers
  (U53–U56, 74HCT163) and an NE564 PLL that together make the master clock **F14M = 14.31818 × 56/57 =
  14.06698 MHz**. PAL models use a 17.73447 MHz crystal and modulo-5/modulo-4 dividers instead (F14M =
  14.1875 MHz), so this is the region-specific part of the board, as the owner guessed. VC1 is the factory
  "fine tuning" trimmer (§8.6.4: adjust only if characters shake). Why 56/57: the original Laser 128 has **64 CPU
  cycles per line and 266 lines per field** (NTSC), not the //e's 65 × 262, and F14M is chosen so that each field
  holds a whole number of colour-subcarrier cycles (§5.4.6, printed p. 70; `docs/ref/orig128-f14m-p70.webp`).
  So on the original: CPU clock F14M/14 = **1.0048 MHz**, a field is **17,024 cycles** (//e: 17,030), about
  59.0 Hz. Whether the later models keep 64 × 266 is not known.
- 128EX/2 S/N 1001583 (owner's photos from an Applefritter thread, 2026-12-01:
  `docs/ref/ex2-board*.webp`): system RAM **U7–U10, socketed**, Toshiba (T logo) 18-pin, read by the owner as
  "TMM4164CP-12"; an 18-pin part is 64K × 4, so presumably a TMM41464-family -12 (120 ns). In a box marked "RAM"
  near the keyboard, in the order U10, U9, U8, U7, as on the 128EX. Shadow video RAM **U35, U36, socketed**: NEC
  D41464C-15 (150 ns), date code about 8808 (owner's reading), in a box marked "RAM" in the New Laser 128's main-RAM
  place. Next to them U37, Hyundai HY6116ALP-10 (2K × 8 SRAM, 8918A), the disk-controller RAM as on the 128EX.
  The clock card (OKI M6242, battery) and a memory expansion card are also visible.
  The EX/2 runs at 3.6 MHz on -12 system RAM, the same speed grade that was marginal in the 128EX (another
  maker, though): a good RAMDIAG target.
- New Laser 128 S/N 151202 (owner's photo, 2026-12-01, `docs/ref/new128-ram-photo-151202.webp`): four Toshiba
  **TMM41464AP-12** (64K × 4, 120 ns), date code 8729 (week 29 of 1987), **soldered**, in a box marked "RAM" at
  the right rear under the disk drive, in front of the mouse and parallel ports. From the back (ports) to the front
  (keyboard): **U35, U36** (main), **U39, U40** (aux), matching D-93; U40's label is nearly scratched off. To the
  left, two KS74HCTLS245N (Korea, 737): presumably the U42/U43 data buffers of D-93 (their U-numbers aren't
  readable in the photo). The -12 speed is fine at 1 MHz; the same speed failed in the 128EX only at 3.6 MHz.
- 128EX S/N 1002869: original Sharp **LH2464-12** (120 ns) were marginal at 3.6 MHz (all four); fixed with
  41464-10. Symptoms looked nothing like a RAM fault (`cstodd/Laser128-ROMHacks`
  `docs/laser128ex-3.6mhz-fault.md`). That is the case RAMDIAG must catch.
  **Confirmed by RAMDIAG** (M2, CRC32 6c794ede, 2026-12-01, the four Sharp chips refitted): errors at 3.6 MHz only,
  in all four chips, all bits; none at 1 or 2.3 MHz. Main (U8 290, U9 277) had far more errors than aux (U7 15,
  U10 16) in the same pass; why is not known (a guess: the main and aux CAS paths have different timing margins,
  or the main chips are the weaker pair). With the 41464-10 the same machine shows no errors.
  **One Sharp chip at a time** (owner's runs, RAMDIAG M2 CRC32 6c794ede, 2026-12-01; the other three sockets with
  41464-10; investigation in progress):

  | Sharp chip | Socket | Result at 3.6 MHz |
  |---|---|---|
  | A | U7 (aux, bits 0–3) | no errors in 10 passes |
  | A | U8 (main, bits 0–3) | errors in **both aux rows**: U7 221, U10 204 (main rows not reported) |
  | B | U8 | errors in **both main rows**, U8 and U9 (counts not reported) |
  | B | U8, after a reboot (chips untouched since the previous run) | U8 63, U9 58, U7 221, U10 204 |

  | B | U8, error-log build (CRC32 eabb303b), 3.6 MHz only | partial run: 205/210/52/55, then back at the menu (no reboot) |
  | B | U8, same build, stopped after the first errors | U8 133, U9 139, aux 0; whole-byte errors main 132; **all logged errors from the main zero-page test**: `$0074`–`$0077` wrote `2E 2F 2C 2D` (the address pattern) read `00`. Photos `docs/ref/ramdiag-log-128ex-sharpB-U8-*.webp` |

  | B (owner unsure: A and B may have been swapped) | U8, **ZPPROBE** (CRC32 680c34a8), 2026-12-03 | no errors on any line: zero page and the control pages, 1 and 3.6 MHz, with and without a wait |

  | (as above) | U8, ZPPROBE 1 straight after RAMDIAG had been failing | still no errors: not simply heat |

  | (as above) | U8, **ZPPROBE 2** (CRC32 03f62696), 2026-12-03 | **line 8 fails about 1 run in 20–30** (after 20, 15, 31, 28, 17 runs): page 0, zero page,X, 3.6 MHz, seed `$5A`, language card exercised first. 9 errors `$CE`–`$FE` read `00`, or 1 error at `$FE` read `01`. All other lines clean; frame counts at 3.6 MHz 4678 / 4677 / 4677 (so writing `$0074` does **not** reach `$C074`). Photo `docs/ref/zpprobe2-128ex-sharp-U8.webp` |

  After about 20 failures (owner, same session): **always line 8**, never any other line.

  **ZPPROBE 3** (CRC32 3cdbabb2, 50 runs per line, complement pre-fill, re-read at 1 MHz), 2026-12-03:
  - all four 41464-10: **no errors** in 3 × 50 runs of every line;
  - Sharp chip in U8, first 50: line 1 (zero page,X, 3.6 MHz, seed `$5A`, language card filled first) failed
    **8 of 50**, 640 errors, first failing run `$D4`–`$FF` read `71` **W**; line 6 (seed `$A5`) failed 1 of 50,
    243 errors, `$0D`–`$FF` read `57` **W**; every other line 0 (absolute,X; no language card; card only read or
    only switched; 1 and 2.3 MHz; page `$40`). Photo `docs/ref/zpprobe3-128ex-sharp-U8.webp`.

  So: **writes are lost**, not misread. The bytes still hold the pre-fill (`$D4^$5A^$FF = $71`,
  `$0D^$A5^$FF = $57`), also on the 1 MHz re-read, and both halves of each byte, so whole write cycles to main RAM
  don't land. It starts at a random point in the loop and lasts to its end (until the speed drops to 1 MHz). It
  needs all of: the Sharp chip in U8, 3.6 MHz, zero page,X writes, and a heavy language-card fill/check just
  before. This fits the November symptoms (program text changing, ProDOS rejecting good commands). Why the
  accelerated memory timing gets into this state is not known; a guess is that the controller slips a cycle.

  **ZPHUNT** (ZPPROBE 4, CRC32 a4360155), 2026-12-03, Sharp chip in U8: **10 failures, every time "the writes went
  nowhere we look"**: no changed bytes in main RAM (`$0200–$03FF`, `$0800–$93FF`, `$A800–$BFFF`), its own code,
  either language-card bank, or aux zero page/stack. So the lost writes aren't redirected to another address in
  those areas; the simplest reading is that the write cycles are simply not committed (to U8 or U9) until the
  speed changes. Not checked: aux `$0200–$BFFF`, main stack, screen, shadow video RAM.

  **Conclusion (2026-12-03):** on the 128EX, a too-slow main DRAM chip doesn't just give bad data on its own four
  bits: at 3.6 MHz, after the right sequence (here, a heavy language-card fill and then zero page,X writes), the
  machine silently **drops whole writes to main RAM**. That matches the November symptoms, and it means RAMDIAG can't
  name the slow chip on a 128EX: it shows as whole-byte errors in whichever region is running. Why the slow chip
  upsets the controller is beyond software; a scope on WE and CAS of U8/U9 during a ZPHUNT failure could show it.

  ZPPROBE 2's failing addresses are exactly its own print routines' zero-page variables (`$CE`, `$CF`, `$D7`,
  `$E0`, `$E1`, `$E3`, `$EB`, `$EC`, `$FE`), and the values read are what printing leaves there (`$FE` = 1). Line 7
  had written the same pattern before, so the read-back found the *old* contents: line 8's writes didn't land
  (from some point in the loop on) or its reads returned stale data. Whole bytes, not bits. RAMDIAG's "from `$0074`
  up" fits the same picture.

  The counts vary from run to run (the identical 221/204 was a coincidence or a misreading). The error-log run is
  the clearest: with a Sharp chip in U8, the main RAM tests above zero page (address, March, execution) and all the
  aux tests were clean at 3.6 MHz; the errors were whole bytes reading `$00` from `$0074` up, about the 140 bytes
  `$0074–$00FF`, in the **zero-page test only**. So the chip isn't simply returning bad data on its four lines.
  Candidates: a fault in RAMDIAG's zero-page routine that only shows on hardware, or something about zero page on
  the accelerated 128EX. The returns to the menu may be the owner's unreliable keyboard (a stray key stops the run,
  a second leaves the results screen), or the program's flow going wrong.

  A single 64K × 4 chip drives only four data lines, so one bad chip should fill one row. Errors across a whole
  bank (both rows) mean something beyond that chip's own data. On the 128EX all four chips share one data bus
  (RD0–RD7, one buffer U17; D-100), unlike the New Laser 128. Candidate explanations, both unconfirmed:
  1. **RAMDIAG's own reads fail:** its code, zero page and stack are in main RAM (U8/U9), also during the aux test
     (the kernel runs from the main language card). A slow U8 misreading an instruction, the expected value or a
     pointer shows up as errors in whichever bank is being tested, in any bit.
  2. **The slow chip upsets the shared timing:** all four chips share RAS, the address lines, OE and the data bus;
     a chip that loads them differently, or releases the bus late, could make the other chips' reads fail too.
  Distinguishing checks: chip B in an aux socket (U10), where its misreads can't touch RAMDIAG's code (errors only
  in U10 = an ordinary chip fault; errors across aux = 2); and the first-error line (`WROTE`/`READ` differing in
  both halves of the byte = a whole-byte error, not one chip's data). The scope on RAS/CAS with a Sharp chip in U8
  versus all 41464-10 would show 2 directly.
- 128EX: the memory controller times its strobes from a PCA EP8703 delay line (U16, taps 30/60/90/120/150 ns) in
  accelerated cycles only.

The Tech Ref v1 is the owner's scan of the *LASER 128 Technical Reference Manual* (229 pages, covers the original
Laser 128): `docs/ref/Laser128-TechRef-v1.pdf`. PDF page = printed page + 3 in chapter 5 and + 4 in chapter 8;
schematics at PDF pages ~200–215 (RAM: page 209, sheet E-9). Copyrighted (VTech), kept for research; the repo is
private.
The Tech Ref v2 is the *LASER 128 Series Technical Reference Manual* (415 pages), on the Asimov mirror:
`mirrors.apple2.org.za/ftp.apple.asimov.net/documentation/hardware/machines/Laser 128 Series Technical Reference Manual.pdf`.
Schematics: New Laser 128 D-91–D-96 (PDF pages 392–397), 128EX D-99–D-105 (PDF 400–406), service descriptions
D-84–D-90 (PDF 385–391).
