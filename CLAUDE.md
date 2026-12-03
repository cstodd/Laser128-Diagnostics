# CLAUDE.md: working on Laser128-Diagnostics

Diagnostic software for the VTech **Laser 128** family (original Laser 128, New Laser 128, 128EX, 128EX/2): the
built-in self-tests these machines never had. It starts with **RAMDIAG**, a bootable main/aux RAM test that names
the failing chip and runs at every CPU speed. Owner: Chris (GitHub `cstodd`), a hobbyist; Claude does most of the
design, code and docs.

## Start here (fresh session)
Read these in order instead of re-deriving anything:
1. `docs/progress.md`: where the project is, what's next, open questions.
2. `CHANGELOG.md`: the most recent entries.
3. `docs/architecture.md`: how the programs, the hardware and the repo fit together.
4. `docs/building.md`: tools, how to build and check.
5. `docs/todo.md`: checks waiting on the owner's hardware.
Then the topic doc for the task: `docs/machines.md` (models, detection, RAM chip maps, with sources),
`docs/ramdiag-design.md` (the RAM test), `docs/keyboard-video-design.md` (KEYTEST and VIDTEST). Each program's
own `software/<name>/README.md` has its details, model checks and hardware results.

## The owner's machines
| Machine | Serial | ROM | Notes |
|---|---|---|---|
| Original Laser 128 | 59554 | 2.7 (socketed) | no accelerator, no port switches |
| New Laser 128 | 151202 | 6.0 (owner-installed) | port 5/7 switches, expansion RAM header, no accelerator |
| 128EX | 1002869 | 6.0X (boot menu) | 1, 2.3, 3.6 MHz; main DRAM replaced with 41464-10 (Nov 2026: the original Sharp LH2464-12s failed at 3.6 MHz) |
| 128EX/2 | 1001583 | 6.1X (boot menu) | MSM6242 clock at `$C078`; internal 5.25" |
A second 128EX is in storage. Bench: Siglent SDS1202X-E scope, Rigol supply, UNI-T UT61E and BK 2709B meters,
logic probe, FloppyEmu (5.25" / 3.5" / SmartPort modes), CFFA card, T48 EPROM programmer.

## Related repositories (same owner)
- `cstodd/Laser128-ROMHacks`: ROM analysis, the boot-menu ROMs, BANKTEST/LCTEST, and
  `docs/laser128ex-3.6mhz-fault.md` (the slow-DRAM hunt that prompted this project; on that repo's branch
  `claude/serene-johnson-t997qc`, not yet merged). This repo's
  `software/asm65.py`, `sim65.py`, `mkdisk.py`, `prodisk.py`, `tools/dis65c02.py` and the ProDOS 2.4 disk were
  copied from there (Nov 2026); fix bugs in both places.
- `cstodd/Laser128EX-Expansion`: the owner's 1 MB SRAM + RTC card; CARD.TEST tests the expansion RAM.
- `cstodd/Laser128-QHGR`: Quad Hi-Res investigation.

## Rules
- **Keep `CHANGELOG.md` current:** an entry at least every couple of hours of work, and always before ending a
  session or a long pause. Newest first, dated, short bullets of what changed and why, with commit hashes where
  useful. Update `docs/progress.md` whenever status, next steps or open questions change.
- **Hardware results** go in the topic doc with the machine (serial number) and the disk image's CRC32. Never
  mark something "tested on hardware" without an explicit report from the owner. Keep dead ends, briefly.
- **Model vs hardware:** `software/sim65.py` checks program logic only, not timing, bank switching on real Lasers,
  or video. Say which results are model-only.
- **Machine facts need a source** (Tech Ref page, ROM address, owner measurement). Mark guesses as guesses.
- **Builds are reproducible:** each `build.py` regenerates its `dist/` byte for byte from an unchanged tree.
- **Deliver disk images as download cards:** whenever a `.po` (or anything else for the owner's bench) is built or
  changed, send it with the file-sending tool (SendUserFile, `display: attach`) and give its CRC32 in the caption.
  A path in text is not downloadable for the owner.
- **Owner instructions:** plain English; one monitor command per line (values after `addr:` are *stored*); the
  owner's keyboard is unreliable, so prefer programs on disk to typing; screens fit 40 columns.
- **Git:** develop on the branch the session is given; commit and push when a piece of work is done; no pull
  requests unless asked. Never put model names/IDs in commits or files. Keep the owner's email private.
- **Network:** when a site is blocked, propose adding it to the environment's allowed hosts rather than guessing.
