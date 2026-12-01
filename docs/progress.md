# Progress

Last updated: 2026-12-01

## Where we are
**Project started (2026-11-30).** Repository set up: tracking docs, the shared 65C02 tools copied from
`cstodd/Laser128-ROMHacks`, the RAM chip maps for the New Laser 128 and the 128EX from the Tech Ref, and a design
for the first program, **RAMDIAG** (`docs/ramdiag-design.md`). No program code yet.

| Part | Status |
|---|---|
| Tools (`software/`, `tools/`) | copied from Laser128-ROMHacks; import cleanly |
| Machine facts (`docs/machines.md`) | RAM chips known on all four; bit/bank map: New 128 and 128EX (Tech Ref), EX/2 (inferred), original (unknown) |
| C019TEST (`software/c019test/`) | built (CRC32 8f73b24a); works on all four machines (83%; EX/2 76–77%) |
| RAMDIAG | designed, not started |

## Next
1. Review the RAMDIAG design with the owner, then milestone 1: framework, model detection, main RAM with
   self-relocation at 1 MHz, with model checks (`sim65.py` needs the //e memory switches and fault injection).
2. Milestones 2–4 as in the design doc; the acceptance test is the 128EX with its old Sharp LH2464-12 chips
   refitted: RAMDIAG must report errors at 3.6 MHz only, in the right chips.

## Open questions
- RAM chip map for the original Laser 128: the chips are U65–U68, but which is main/aux and which bits is not known
  (no schematic). EX/2: which chip holds which bits is inferred from the 128EX, not confirmed.
- What the original Laser 128's daughterboard (PLL + counters + 14.318 MHz crystal) is for (`machines.md`).

## Decisions
- Accelerator detection (2026-12-01): time one frame on `$C019` at 2.3 MHz, the same test VTech's ROMs 3.5–6.0
  use at `$CE4F` (`machines.md`). `$C019` works on all four models (C019TEST).
- Separate repository (owner's choice, 2026-11-30): diagnostics for the whole Laser family, starting with RAM.
- Boot disk, not ROM: the 6.0X boot menu has only ~134 spare bytes in its bank, far too little.
- Reboot to exit: the tests overwrite all of RAM, so there is no program to return to.
