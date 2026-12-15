# Architecture: how the spec maps onto code

The game lives in [`godot/`](../godot), a Godot 4.8 project. The reference
design is [`docs/design/master-spec.md`](design/master-spec.md); section
numbers below (§) refer to it.

The homeserver mounts this repo and `router.py` serves the committed web
export in `web/` at `/game/bob`. The older vanilla-JS "Meet Bob" intro
(`templates/`, `static/`) moved to `/game/bob/intro`.

## Layers

```
godot/
  sim/        simulation kernel: no nodes, no input, no rendering
  game/       levels, sessions, progress: still no nodes
  autoload/   BobInput (input abstraction), GameProgress (save file)
  scenes/     everything you can see: menu, level screen, world view
  levels/     data-driven level JSON + index.json (play order)
  data/       concept graphs and Bob's evolution ladder
  tests/      headless test runner
  tools/      dev helpers (replay a solution, autopilot, screenshots)
```

Everything in `sim/` and `game/` is plain `RefCounted` code, so the tests
can replay a level thousands of steps without a scene tree, and the same
code drives the real game.

## Simulation kernel (§9.1)

`SimKernel` holds `Particle`s (Bob is one) and a `WorldGeometry` (bounds,
walls, hazards, force zones, goal). It is stepped at a fixed 1/120 s and
never reads the clock or input, so runs are deterministic. Units are SI
with y up; only the renderer flips y.

Vector/scalar fields, waves, rays and statistical ensembles will hang off
the kernel as the matching domain modules arrive.

## Rule stack and domain modules (§9.2, §9.3)

A level lists the modules it needs (`"modules": ["mechanics"]`).
`DomainRegistry.build_stack()` turns that into a `RuleStack`, always with
`MechanicsModule` as the bottom layer. Each step runs three phases across
every layer in stack order:

1. `accumulate_forces` — each layer adds forces
2. `integrate` — the base layer advances velocity and position
3. `resolve_constraints` — collisions, 1D projection, bounds

To add a domain: subclass `DomainModule`, add it to
`DomainRegistry.create()`, and levels can use it. All nine spec domains
already have ids in the registry; a level that asks for one that is not
implemented yet fails validation with a readable message.

## Mechanics (MVP, §14)

- Forces: world field (gravity + force zones, in N/kg) and Bob's own push
  (`thrust`, from the player).
- Integration: semi-implicit Euler, speed capped at 30 m/s.
- 1D levels are mechanics with the y axis projected away.
- Walls and bounds bounce with a per-surface restitution. Slow contacts
  are treated as resting, and the surface cancels the part of the
  acceleration pointing into it, so the acceleration arrow reads 0 when
  Bob sits on the floor instead of showing gravity.

## Levels (§11)

Levels are JSON, listed in play order in `levels/index.json`; the format
is documented in [`docs/levels.md`](levels.md). `LevelData` parses and
validates them, `LevelSession` plays one (objectives, fuel, time limit,
win/lose) with no rendering, and the level screen just feeds it input.

Every level ships with a recorded `solution`. The tests replay it and fail
if the level is not winnable, or if doing nothing wins.

## Input abstraction (§3)

`BobInput` (autoload) turns every device into one push vector, length ≤ 1,
y up:

- keyboard: arrows / WASD
- gamepad: left stick or d-pad
- mouse and touch: a floating joystick: press anywhere that is not a
  button and drag. Touch arrives as emulated mouse events, so one code
  path covers both and the GUI keeps working on phones.

Actions are registered in code (`_register_actions`), not in
`project.godot`.

## Concepts, progress and Bob's evolution (§4, §6, §9.4)

`data/concept_graph.json` holds the physics and math graphs and the eight
evolution stages with the concepts each requires. Winning a level adds its
`physics_unlock` / `math_unlock` to `ProgressModel`; Bob's form is the
furthest stage whose requirements are met, in order. The MVP campaign
takes Bob from Point Bob to Force-aware Bob. Progress is saved to
`user://progress.json` (IndexedDB on the web).

## Visual language (§12)

`Palette` keeps early worlds nearly monochrome on purpose: the only
saturated colours are the mechanics perception layer (cyan velocity
arrow, orange acceleration arrow, motion trail) and goal/danger cues.
Colour is meant to arrive with the optics domain.

## Platforms (§3)

- Renderer: Compatibility (OpenGL ES 3 / WebGL 2) on every platform, the
  only one that runs in browsers and the safest on older phones.
- Stretch mode `canvas_items` + aspect `expand` at a 1280×720 base, so the
  UI scales and the world view fits whatever space is left. Mobile is
  locked to sensor landscape.
- `export_presets.cfg` has Web (single-threaded, so no
  cross-origin-isolation headers are needed), Linux, Windows, macOS,
  Android and iOS. Every preset includes `*.json`, which Godot would
  otherwise leave out of the export. Export templates and signing are not
  in the repo.
- Web build: `godot/tools/export_web.sh` writes `web/` (PWA off, `bob.wasm`
  gzipped). The export is deterministic and CI fails if `web/` is stale.
  The page needs `'wasm-unsafe-eval'` in its CSP; the homeserver grants it
  to `/game/bob` only (Homeserver ADR-013).

## Running

```sh
godot --path godot                                    # play
godot --headless --path godot --import                # once, after adding class_name scripts
godot --headless --path godot -s tests/run_tests.gd   # tests (also in CI)
```

Dev helpers, all headless:

```sh
# replay a level's solution, or one you pass in
godot --headless --path godot -s tools/try_solution.gd -- levels/mech_02_brakes.json
# fly through waypoints and print a solution + fuel used
godot --headless --path godot -s tools/autopilot.gd -- levels/mech_07_spikes.json '[[16,11.5],[20,7],[2.5,2.5]]' 3
```
