# Waiting on the owner's hardware

Checks only real machines can answer. Tick them off here and put the results in the topic doc
(`machines.md`), with the machine's serial number.

- [ ] **`$C019` on the other machines** (C019TEST, `software/c019test/dist/C019TEST.po`, CRC32 8f73b24a):
      - [x] 128EX S/N 1002869: 83% ×3, "works like a VBL flag" (2026-12-01).
      - [x] New Laser 128 S/N 151202: 83% ×3, "works like a VBL flag" (2026-12-01).
      - [x] EX/2 S/N 1001583: 76%, 77%, 76%, "works like a VBL flag" (2026-12-01).
      - [x] Original Laser 128 S/N 59554: 83% ×3, "works like a VBL flag" (2026-12-01).
- [x] 128EX/2 RAM photos (owner's Applefritter photos, 2026-12-01): U7–U10 and U35/U36, as on the 128EX.
- [x] Original Laser 128 RAM photos (2026-12-01): U65–U68, TMM41464P-15, soldered.
- [ ] *(later, optional)* Original Laser 128: which of U65–U68 is main/aux and bits 0–3/4–7 (no schematic). A
      small disk that writes only one bank and one nibble, checked with the logic probe on each chip's data pins,
      would tell; until then RAMDIAG names the bank and bits there, not the chip.
- [x] EX/2 serial number: 1001583 (2026-12-01).
- [x] New Laser 128 RAM U-numbers match the Tech Ref (U35, U36, U39, U40): owner's photo, 2026-12-01.
- [ ] *(later)* Confirm the New Laser 128's `$C074` writes don't change the speed (RAMDIAG's detection screen will
      show it: its frame counts should be the same at every setting).
