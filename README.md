# Laser 128 Diagnostics

Diagnostic programs for the VTech Laser 128 family (original Laser 128, New Laser 128, 128EX, 128EX/2): the
built-in self-tests these machines never had. Each is a bootable ProDOS disk image in `software/<name>/dist/`.

| Program | What | Status |
|---|---|---|
| RAMDIAG | all 128K of system RAM at every CPU speed; names the failing chip; diagnosis | works (milestone 3) |
| KEYTEST | the keyboard, key by key (bounces, wrong codes, dead keys), and a free mode | works on the 128EX |
| VIDTEST | the display: text 40/80, MouseText, lo-res, hi-res, double hi-res, page 2, and a display-memory sweep | built, not yet run |
| VIDTEST | video modes and display memory (incl. the 128EX's shadow video RAM) | designed |
| C019TEST | is `$C019` a VBL flag? (answered: yes, on all four) | done |
| ZPPROBE, ZPHUNT | the 128EX's dropped writes with a slow DRAM chip | investigation tools |

Status and next steps: `docs/progress.md`. Start with `CLAUDE.md`.

| Doc | What |
|---|---|
| `docs/progress.md` | status, next steps, open questions |
| `docs/machines.md` | the four models: identification, RAM chip maps, sources |
| `docs/ramdiag-design.md` | the RAM test's design |
| `docs/keyboard-video-design.md` | KEYTEST and VIDTEST: design and the owner's decisions |
| `docs/architecture.md` | how it all fits together; repository layout |
| `docs/building.md` | tools and build commands |
| `docs/todo.md` | checks waiting on real hardware |
| `CHANGELOG.md` | dated log |
