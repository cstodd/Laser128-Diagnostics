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
| RAMDIAG (`software/ramdiag/`) | **milestone 2 built and model-checked** (CRC32 6c794ede): all 128K, all speeds, execution test. **Works on all four machines; acceptance test passed** (128EX with the old Sharp chips: errors at 3.6 MHz only, in all four chips). Milestone 1 (CRC32 403bd4c3) worked on all four machines |

## Next
1. **Owner:** RAMDIAG milestone 2 (CRC32 6c794ede) on the EX/2, the New Laser 128 and the original (`docs/todo.md`); the
   128EX is done.
2. Milestone 3: the diagnosis line, and anything the hardware runs turn up.
