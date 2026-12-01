# Waiting on the owner's hardware

Checks only real machines can answer. Tick them off here and put the results in the topic doc
(`machines.md`), with the machine's serial number.

- [ ] **`$C019` on the other machines** (C019TEST, `software/c019test/dist/C019TEST.po`, CRC32 8f73b24a):
      - [x] 128EX S/N 1002869: 83% ×3, "works like a VBL flag" (2026-12-01).
      - [x] New Laser 128 S/N 151202: 83% ×3, "works like a VBL flag" (2026-12-01).
      - [ ] EX/2 and original Laser 128: optional; their ROM version alone identifies them.
- [x] 128EX/2 RAM photos (owner's Applefritter photos, 2026-12-01): U7–U10 and U35/U36, as on the 128EX.
- [ ] **RAM chip photos: original Laser 128 (S/N 59554).** The system RAM area with the chips'
      markings and U-numbers readable, plus the buffer chips next to them (they show which chips are main and
      which aux). Also: socketed or soldered, and the chip type and speed (e.g. 4464-12).
- [ ] Record the **EX/2's serial number** (also missing from `cstodd/Laser128-ROMHacks`).
- [x] New Laser 128 RAM U-numbers match the Tech Ref (U35, U36, U39, U40): owner's photo, 2026-12-01.
- [ ] *(later)* Confirm the New Laser 128's `$C074` writes don't change the speed (RAMDIAG's detection screen will
      show it: its frame counts should be the same at every setting).
