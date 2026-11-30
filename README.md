# Laser 128 Diagnostics

Diagnostic programs for the VTech Laser 128 family (original Laser 128, New Laser 128, 128EX, 128EX/2): the
built-in self-tests these machines never had. First up: **RAMDIAG**, a bootable main/aux RAM test that runs at
every CPU speed and names the failing chip.

Status: design stage (`docs/progress.md`). Start with `CLAUDE.md`.

| Doc | What |
|---|---|
| `docs/progress.md` | status, next steps, open questions |
| `docs/machines.md` | the four models: identification, RAM chip maps, sources |
| `docs/ramdiag-design.md` | the RAM test's design |
| `docs/architecture.md` | how it all fits together; repository layout |
| `docs/building.md` | tools and build commands |
| `docs/todo.md` | checks waiting on real hardware |
| `CHANGELOG.md` | dated log |
