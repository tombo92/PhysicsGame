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

Each one exists because a bug once got past us. CI runs lint, CSP and the
Godot tests on every pull request; the web export and the browser check run
only after the merge, on main (the repository is private and its CI minutes
are billed). For changes that reach the web page (export, engine, HTML/JS,
new levels), run the web build and the browser checks locally before the
pull request.

| Check | Command | Catches |
|---|---|---|
| Godot tests | see above | logic, levels winnable and forgiving, data typos (`test_content.gd`), screens that do not fit a phone (`test_layout.gd`) |
| Lint | `cd godot && gdlint $(git ls-files '*.gd')` | style, unused variables (config: `godot/.gdlintrc`, `pip install gdtoolkit`) |
| CSP | `python3 tests/web/check_csp.py` | `JavaScriptBridge.eval`, `eval()`, foreign hosts: anything the live page's CSP blocks |
| Web build | `godot/tools/export_web.sh` | the export fails or the slim engine misses something (CI exports on main; the result is what the browser checks play) |
| Browser | `python3 tests/web/smoke.py` | the real build under the homeserver's CSP on an upright and a sideways phone: engine starts, no CSP violation or console error, music only after a tap |
| Levels in the browser | `python3 tests/web/play_levels.py --chapter ch6_waves` (or level ids) | a level that breaks only in the slim web engine (e.g. a deprecated call like `Image.create`): seeds the save, plays the chapter intro and the level's solution plan, reports console errors, screenshots in /tmp/bob-levels. Run it for every new or changed level. |

After a deploy, run the browser check against the live site:
`python3 tests/web/smoke.py --url https://tombra.ddns.net`. It also fails
when the live CSP header differs from `tests/web/homeserver_csp.txt`.
Setup: `pip install -r tests/web/requirements.txt && python -m playwright install chromium`.

### web/ is built by CI, not by pull requests

`web/` is generated. A pull request must not change it (the `web-guard` job
fails otherwise): after a merge to main, CI exports the game, runs the
browser check on that build and commits `web/` to main as
`chore(web): export of <sha>`. The homeserver pins that commit through its
own bump pull request, so nobody merges, exports or resolves conflicts in
`web/` by hand. This is why parallel branches no longer conflict there.

For a local look run `godot/tools/export_web.sh` (not committed). If an old
branch still carries `web/` changes: `git checkout origin/main -- web`
(or `godot/tools/resolve_web_conflict.sh` during a merge).

### Versions and releases

`VERSION` is the version Bob shows (intro page, `/health`, the Homeserver's
arcade hub). Releases started at **v1.0.0** and are made by CI, in the same
`publish-web` job that commits `web/`
([`.github/scripts/release_version.py`](.github/scripts/release_version.py)):

| Merged change | Release |
|---|---|
| anything that ships (game, `web/`, `router.py`, templates, static, engine) | patch, e.g. v1.0.0 → v1.0.1; the bot writes the number to `VERSION` (and Godot's version strings) in its `chore(web): export of <sha>, v1.0.1` commit |
| the pull request raises `VERSION` itself (e.g. to `1.1.0` or `2.0.0`) | exactly that number: this is how a minor or major release is made |
| only docs, tests, CI or `*.md` | none |

Each release is a git tag `vX.Y.Z` plus a GitHub release with notes generated
from the merged pull requests. Rules are tested by
`python3 -m unittest discover -s tests/release` (part of the lint job).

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
