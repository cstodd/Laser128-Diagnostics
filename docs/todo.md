# Waiting on the owner's hardware

Checks only real machines can answer. Tick them off here and put the results in the topic doc
(`machines.md`), with the machine's serial number.

- [ ] **Does the vertical-blank flag `$C019` work?** On each machine (128EX, New Laser 128, EX/2, original),
      from BASIC:
      ```
      10 A = 0 : B = 0 : FOR I = 1 TO 3000 : IF PEEK(49177) > 127 THEN A = A + 1 : GOTO 30
      20 B = B + 1
      30 NEXT : PRINT A,B
      ```
      Both numbers above zero: the flag toggles, and RAMDIAG can detect the accelerator by timing (128EX vs New
      Laser 128). One of them zero: another detection method is needed.
- [ ] **RAM chip photos: original Laser 128 (S/N 59554) and 128EX/2.** The system RAM area with the chips'
      markings and U-numbers readable, plus the buffer chips next to them (they show which chips are main and
      which aux). Also: socketed or soldered, and the chip type and speed (e.g. 4464-12).
- [ ] Record the **EX/2's serial number** (also missing from `cstodd/Laser128-ROMHacks`).
- [ ] *(later)* Confirm the New Laser 128's RAM U-numbers match the Tech Ref (U35, U36, U39, U40), and that its
      `$C074` writes don't change the speed.
