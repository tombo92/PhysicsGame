# PhysicsGame (Bob) – Hinweise für Claude Code

Godot 4.8 Spiel, als Web-Build über den Homeserver ausgeliefert (Submodul `modules/physics` dort). Befehle und Prüfungen: README, Abschnitt „Checks before a pull request“.

## Git
- Nie direkt auf `main` pushen. Immer Branch und Pull Request, Merge nur durch Tom.
- `web/` nie in einem PR ändern: die CI exportiert und committet es nach dem Merge (Wiederherstellen: `git checkout origin/main -- web`).
- Versionen: jeder Merge, der das Spiel ändert, wird automatisch ein Patch-Release (`VERSION` zählt der Bot hoch). Für Minor/Major im PR selbst `VERSION` erhöhen (z. B. `1.1.0`). Siehe README, „Versions and releases“.
- Submodul `.ai-toolchain`: nach dem Clone `git submodule update --init --recursive`, dann `bash .ai-toolchain/setup.sh`. Danach die Claude-Code-Sitzung neu starten.

## Tests
- Godot: `godot --headless --path godot -s tests/run_tests.gd` (eine Suite: `-- test_layout`)
- Lint: `cd godot && gdlint $(git ls-files '*.gd')`
- CSP: `python3 tests/web/check_csp.py`
- Browser (echter Build, echte CSP): `python3 tests/web/smoke.py`, neue oder geänderte Level: `python3 tests/web/play_levels.py --chapter <id>`

## AI-Toolchain
Agents und Skills liegen im Submodul `.ai-toolchain` (Symlinks in `.claude/`). Ablauf: `/feature <Aufgabe>`, Spiele zusätzlich `game-designer`, `game-content`, `game-art`, `playtest`.
