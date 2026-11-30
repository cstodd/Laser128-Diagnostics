# Changelog

Newest first. Rule (see `CLAUDE.md`): add an entry at least every couple of hours of work, and before ending a
session.

## 2026-11-30
- **Project started**, prompted by the 128EX slow-DRAM hunt (`cstodd/Laser128-ROMHacks`
  `docs/laser128ex-3.6mhz-fault.md`): a RAM test that runs at every speed and names the chip would have found it
  in minutes.
- Tracking docs: `CLAUDE.md`, `README.md`, `docs/progress.md`, `docs/architecture.md`, `docs/building.md`,
  `docs/todo.md`.
- `docs/machines.md`: models and how to tell them apart; system RAM chip maps from the Tech Ref v2 for the New
  Laser 128 (D-93: main U36/U35, aux U39/U40) and the 128EX (D-100: main U8/U9, aux U7/U10), with schematic crops
  in `docs/ref/`. Original Laser 128 and EX/2 maps wait on the owner's photos.
- `docs/ramdiag-design.md`: RAMDIAG plan (self-relocating main test, aux reads from the language card, all three
  speeds, per-chip results, loop mode, model checks with fault injection, acceptance test with the old -12 chips).
- Copied the 65C02 assembler, model, disk tools, disassembler and ProDOS 2.4 disk from Laser128-ROMHacks.
