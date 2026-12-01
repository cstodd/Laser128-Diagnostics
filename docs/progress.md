# Progress

Last updated: 2026-12-01

## Where we are
**Project started (2026-11-30).** Repository set up: tracking docs, the shared 65C02 tools copied from
`cstodd/Laser128-ROMHacks`, the RAM chip maps for the New Laser 128 and the 128EX from the Tech Ref, and a design
for the first program, **RAMDIAG** (`docs/ramdiag-design.md`). No program code yet.

| Part | Status |
|---|---|
| Tools (`software/`, `tools/`) | copied from Laser128-ROMHacks; import cleanly |
| Machine facts (`docs/machines.md`) | New 128 and 128EX RAM maps from the Tech Ref; original and EX/2 need photos |
| C019TEST (`software/c019test/`) | built (CRC32 8f73b24a); 128EX S/N 1002869: 83%, works. Others to run |
| RAMDIAG | designed, not started |

## Next
1. Owner's hardware checks (`docs/todo.md`): C019TEST on the New Laser 128 (the rest optional); RAM photos of the original and the EX/2.
2. Review the RAMDIAG design with the owner, then milestone 1: framework, model detection, main RAM with
   self-relocation at 1 MHz, with model checks (`sim65.py` needs the //e memory switches and fault injection).
3. Milestones 2–4 as in the design doc; the acceptance test is the 128EX with its old Sharp LH2464-12 chips
   refitted: RAMDIAG must report errors at 3.6 MHz only, in the right chips.

## Open questions
- RAM chip maps for the original Laser 128 and the EX/2 (not in the Tech Ref v2).
- Does the EX/2 have shadow video RAM like the 128EX? (Affects nothing in RAMDIAG, but belongs in
  `machines.md`.)

## Decisions
- Accelerator detection (2026-12-01): time one frame on `$C019` at 2.3 MHz, the same test VTech's ROMs 3.5–6.0
  use at `$CE4F` (`machines.md`). `$C019` works on the 128EX (C019TEST, 83%).
- Separate repository (owner's choice, 2026-11-30): diagnostics for the whole Laser family, starting with RAM.
- Boot disk, not ROM: the 6.0X boot menu has only ~134 spare bytes in its bank, far too little.
- Reboot to exit: the tests overwrite all of RAM, so there is no program to return to.
