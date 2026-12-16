# PhysicsGame — "Bob"

A browser physics game that teaches mechanics from the ground up, starting
with the simplest object that can still do something interesting: a point.

## Why a point?

Bob has no size, no shape, no mass and no friction, and he moves along a
single axis. That is not a limitation — it is the teaching device. With
everything else removed there are only two quantities left to notice,
position and velocity, and exactly one relationship between them:

```
v = Δx / Δt
```

Each later stage switches one more thing on (acceleration, then mass and
force, then friction, then a second dimension), so every new idea shows up
as a visible change in the same x–t graph the player already understands.

## Status

Two things live in this repo:

- **The Godot game** in [`godot/`](godot) — the real game, built to the
  [master design spec](docs/design/master-spec.md) for Web, iOS, Android
  and desktop. Four chapters and sixteen levels so far: life on a line
  (velocity, acceleration), up and gravity (forces, obstacles), energy
  (inertia, trajectories, bounces, work) and fields (flows, inverse-square
  wells, orbits, superposition), each with an animated story intro and
  its own music.
  Architecture: [`docs/architecture.md`](docs/architecture.md); level
  format: [`docs/levels.md`](docs/levels.md).
- **The web build** in [`web/`](web) — the Godot game exported for
  browsers. The homeserver serves it at `/game/bob`. Rebuild it with
  `godot/tools/export_web.sh` whenever the game changes; CI fails if it
  is out of date. It uses a slim engine build (`engine/`, see
  `docs/architecture.md`), so the first load is ~3 MB. The page needs `'wasm-unsafe-eval'` in its CSP, which
  the homeserver grants to `/game/bob` only (its ADR-013).
- **The browser intro** ("Meet Bob", below) — the original vanilla-JS
  preview covering position and velocity, now at `/game/bob/intro`.

### Playing and testing the Godot game

```sh
godot --path godot                                    # play (Godot 4.8)
godot --headless --path godot --import                # once after adding classes
godot --headless --path godot -s tests/run_tests.gd   # tests, also run in CI
godot --headless --path godot -s tests/run_tests.gd -- test_layout   # one suite
```

### Checks before a pull request

CI runs all of these; each one exists because a bug once got past us.

| Check | Command | Catches |
|---|---|---|
| Godot tests | see above | logic, levels winnable and forgiving, data typos (`test_content.gd`), screens that do not fit a phone (`test_layout.gd`) |
| Lint | `cd godot && gdlint $(git ls-files '*.gd')` | style, unused variables (config: `godot/.gdlintrc`, `pip install gdtoolkit`) |
| CSP | `python3 tests/web/check_csp.py` | `JavaScriptBridge.eval`, `eval()`, foreign hosts: anything the live page's CSP blocks |
| Web build | `godot/tools/export_web.sh` | a stale `web/` (CI re-exports and compares) |
| Browser | `python3 tests/web/smoke.py` | the real build under the homeserver's CSP on an upright and a sideways phone: engine starts, no CSP violation or console error, music only after a tap |
| Levels in the browser | `python3 tests/web/play_levels.py --chapter ch6_waves` (or level ids) | a level that breaks only in the slim web engine (e.g. a deprecated call like `Image.create`): seeds the save, plays the chapter intro and the level's solution plan, reports console errors, screenshots in /tmp/bob-levels. Run it for every new or changed level. |

After a deploy, run the browser check against the live site:
`python3 tests/web/smoke.py --url https://tombra.ddns.net`. It also fails
when the live CSP header differs from `tests/web/homeserver_csp.txt`.
Setup: `pip install -r tests/web/requirements.txt && python -m playwright install chromium`.

### Parallel branches and web/

`web/` is generated and marked binary (`.gitattributes`), so two branches
that both change the game always conflict there. Do not pick a side:
resolve the other conflicts, then run `godot/tools/resolve_web_conflict.sh`,
which re-exports and stages `web/`. The branch merged second rebuilds.

## Running the browser intro

This repo is consumed as a git submodule by the
[homeserver](https://github.com/tombo92/Homeserver) gateway, which mounts
it at `modules/physics/` and autodiscovers `router.py`. The Godot game
is then served at `/game/bob` and the intro at `/game/bob/intro`.

```
modules/physics/
  router.py          FastAPI router (pages, assets, health)
  web/               Godot web export (/game/bob, /game/bob/play/<file>)
  templates/bob.html the intro page
  static/bob.css
  static/bob.js      physics, rendering and the intro script
  VERSION
```

No build step and no dependencies beyond the gateway's FastAPI.

## Design notes

- Constant velocity is integrated exactly (`x += v·dt`), so there is no
  numerical drift to explain away while teaching the basics.
- The frame delta is clamped, so switching tabs does not teleport Bob.
- The intro is playable with a mouse, touch, or the keyboard (arrows to
  push, space to stop).
- Honours `prefers-reduced-motion`.
