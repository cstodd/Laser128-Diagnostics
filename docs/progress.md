# Progress

Last updated: 2026-12-01

## Where we are
**Project started (2026-11-30).** Repository set up: tracking docs, the shared 65C02 tools copied from
`cstodd/Laser128-ROMHacks`, the RAM chip maps for the New Laser 128 and the 128EX from the Tech Ref, and a design
for the first program, **RAMDIAG** (`docs/ramdiag-design.md`). No program code yet.

| Part | Status |
|---|---|
| Tools (`software/`, `tools/`) | copied from Laser128-ROMHacks; import cleanly |
| Machine facts (`docs/machines.md`) | RAM chip maps for all four: original (Tech Ref v1), New 128 and 128EX (Tech Ref v2), EX/2 (inferred from the 128EX) |
| C019TEST (`software/c019test/`) | built (CRC32 8f73b24a); works on all four machines (83%; EX/2 76–77%) |
| RAMDIAG (`software/ramdiag/`) | milestone 1 built and model-checked (disk CRC32 403bd4c3): detection, menu, main RAM at all speeds. Not yet on hardware |

## Next
1. **Owner:** boot RAMDIAG milestone 1 on each machine (`docs/todo.md`): menu details (model, ROM, frame counts,
   accelerator) and a few passes of results. Most useful first: the 128EX.
2. Milestone 2: aux RAM, both language cards, zero page/stack (main and aux), the execution test; `sim65.py`
   needs the //e memory switches (RAMRD, RAMWRT, ALTZP, language card) for its checks.
3. Milestones 3–4 as in the design doc; the acceptance test is the 128EX with its old Sharp LH2464-12 chips
   refitted: RAMDIAG must report errors at 3.6 MHz only, in the right chips.

## Open questions
- EX/2: which chip holds which bits is inferred from the 128EX, not confirmed (no EX/2 schematic).
- Do the New Laser 128, 128EX and EX/2 keep the original's 64-cycle, 266-line frame? (Only affects the expected
  frame counts RAMDIAG prints, not detection.)

## Decisions
- RAMDIAG (2026-12-01): menu first (RETURN starts the defaults), quick check then full passes, count errors and
  keep going, execution test in milestone 2.
- Accelerator detection (2026-12-01): time one frame on `$C019` at 2.3 MHz, the same test VTech's ROMs 3.5–6.0
  use at `$CE4F` (`machines.md`). `$C019` works on all four models (C019TEST).
- Separate repository (owner's choice, 2026-11-30): diagnostics for the whole Laser family, starting with RAM.
- Boot disk, not ROM: the 6.0X boot menu has only ~134 spare bytes in its bank, far too little.
- Reboot to exit: the tests overwrite all of RAM, so there is no program to return to.
