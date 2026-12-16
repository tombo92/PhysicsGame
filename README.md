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
```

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
