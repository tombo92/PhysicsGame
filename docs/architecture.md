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

## Oscillations (chapter 5)

`WaveModule` (`sim/modules/wave_module.gd`, domain id `wave`) sits above
mechanics. It owns cups (spring or pendulum oscillators Bob rides), clocks
(pendulums that only tick) and gates (walls open once per period). While
Bob rides a cup the module pins him to it after mechanics has integrated;
the sideways part of his push drives the cup, a mostly-up push held 0.15 s
hops him out. The spring is linear; the pendulum is the full
theta'' = -(g/L) sin theta (4 semi-implicit substeps per frame, energy
steady), so it is isochronous for small swings only and can loop over the
top. Runs stay deterministic, so recorded solutions replay exactly. The
view reads `release_serial`, `clock_serial`, `cup_serial` and
`loop_serial` to play hop, tick and loop effects. Chapter 6 (waves) adds ropes (analytic pulses and standing waves Bob stands on; they only lift him) to the module, and ponds to `WorldGeometry` (a static, time-averaged interference hazard; the view animates the ripples). `WaveView` draws ropes and ponds.

## Light (chapter 7)

`OpticsModule` (`sim/modules/optics_module.gd`, domain id `optics`) sits
above mechanics. It owns lamps (sockets), mirrors, glass polygons,
receivers ("sleeping lamps"), doors and light bridges. Rolling into a lamp
seats Bob there: the session stops spending juice, and the stick aims the
beam instead of pushing him (15° steps, only into the half circle the lamp
faces, so aiming can never mean "pull back"; pulling back for 0.3 s hops
him out). The beam is traced in 2D against segments and circles: mirrors
reflect, glass refracts by Snell's law with total internal reflection, and
white light splits into three colours in glass with `dispersion`. Doors and
bridges react to lit receivers; doors block light too, so the module
retraces until nothing changes. Tracing only happens when something the
light depends on changed (aim, a lamp lit, a mirror notch), so runs are
cheap and replay exactly. `LightView` (`scenes/light_view.gd`) draws it all,
and `scenes/darkness.gdshader` dims the world except around Bob, lamps,
awake receivers, the goal and the beams. Winning the prism level adds the
concept `colour`: from then on `Palette.colour` is 1 and the backdrop of
every screen keeps soft colour clouds. Dev helper: `tools/aim_sweep.gd`
lists, per lamp and mirror notch, which aims wake which receivers.


## Momentum (chapter 8)

`MomentumModule` (`sim/modules/momentum_module.gd`, domain id `momentum`)
adds pucks as ordinary kernel particles, so mechanics integrates them and
bounces them off walls; the module only resolves collisions between round
bodies (impulse along the line of centres, several passes per step so a row
of touching pucks hands a hit on within one step), sticky catches (Bob and
the puck share momentum and keep their distance), pressure plates that
latch under heavy enough pucks, and the doors they open. In a level with
`bob.pebbles` the session gives Bob no thrust: the module throws a pebble
opposite the stick every 0.35 s, Bob recoils by m u / M and gets lighter,
and the juice bar counts pebbles. `MomentumView` (`scenes/momentum_view.gd`)
draws pucks, plates, doors, momentum arrows (m v) and the dotted cue line
that shows where a resting Bob will go; `StoryMomentum` draws the intro.

## Heat (chapter 9)

`ThermoModule` (`sim/modules/thermo_module.gd`, domain id `thermo`) keeps
one temperature per gas zone (0..1) and derives everything from it
analytically, so runs replay exactly: hot gas lifts Bob (`lift` * T),
`flows` move heat from hot to cold zones (the sum stays the same), piston
lids sit `rise` * T above their rest position, ice melts once its zone is
warm enough. Stoves are sockets like the lamps of chapter 7: seated, the
stick's sideways part turns the heat up or down, pulling down hops out, and
sitting costs no juice (`LevelSession.in_lamp` covers both). The particles
are drawn by `ThermoView` only (Lissajous paths whose speed grows with
sqrt(T)), so they cost nothing in the simulation.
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
  button and drag; a full push is a 90 logical-pixel drag. Touch arrives
  as emulated mouse events, so one code path covers both and the GUI keeps
  working on phones. Until the first push a ghost finger shows the
  gesture.

Actions are registered in code (`_register_actions`), not in
`project.godot`.

## Concepts, progress and Bob's evolution (§4, §6, §9.4)

`data/concept_graph.json` holds the physics and math graphs and the eight
evolution stages with the concepts each requires. Winning a level adds its
`physics_unlock` / `math_unlock` to `ProgressModel`; Bob's form is the
furthest stage whose requirements are met, in order. The MVP campaign
takes Bob from Point Bob to Force-aware Bob. Progress is saved to
`user://progress.json` (IndexedDB on the web).

## Story chapters (§2, §6)

`data/chapters.json` splits the levels into topics. Each chapter has a
kicker ("Chapter 1 · Mechanics"), a title, its levels in order and an
`intro`: a list of beats, each `{ "scene": "<id>", "text": "..." }`.
`ChapterCatalog` reads it; `StoryIntro` plays it: a title card, then each
beat's animated scene with its line typed out. Tap to hurry the text or
go on, Skip to leave; beats also advance on their own after a reading
pause. The intro plays before a chapter's first level the first time
(remembered in `Settings`) and can be replayed from the menu ("Story").

Scenes are drawn in code, one `_scene_<id>` function each in
`scenes/story_intro.gd`, and listed in `StoryIntro.SCENES`. A new topic
is data only unless it needs a new kind of scene. `tests/test_chapters.gd`
checks that every level sits in exactly one chapter and every beat names
a scene that exists.

## Visual language (§12)

Art direction: ink and moonlight. Bob lives in deep blue-black space (a
gradient, a faint nebula, drifting dust, a vignette: `Backdrop`); he is
the warm light source, and the only saturated colours are the mechanics
perception layer (cyan velocity, amber acceleration, a light trail) and
goal (mint) / danger (red) cues, which glow. Colour is still meant to
arrive with the optics domain. `Palette` holds the colours.

`UiKit` is the shared look: the Fredoka font (OFL, `assets/fonts/`,
subset to Latin), the theme (rounded panels, a primary amber button, text
links), soft glow textures, press "juice" on every button, and
`draw_bob()`, which draws Bob with moods (normal, blink, happy, wow,
sleep, dead) and squash and stretch. Icons are vector-drawn
(`IconButton`), since the web build cannot fall back to system fonts.

Feedback (`WorldView`): exhaust particles while pushing, a bump, wobble,
small shake and sound on collisions, a burst and rings on a win, Bob
popping into sparks on spikes. Particles and glows sit on an additive
layer.

## Sound and music

- `Sfx` synthesises every effect at startup (no audio files): UI taps
  (`tap`, `back`, `toggle`), story `whoosh`, `bonk` on walls, `boing` on
  bounce pads, `win`, `fail`, `sparkle` on evolving, `sputter` when the
  juice runs dry, a `tick` for the last five seconds of a time limit, and
  a looping push hiss whose volume and pitch follow the push. It also
  buzzes phones that support vibration.
- `Music` plays one looping track per chapter (`godot/music/<chapter
  id>.ogg`) and crossfades when the chapter changes; the menu plays the
  chapter the player is up to. Win and evolve jingles duck it briefly.
- Toggles: the menu's speaker button is the master switch (effects,
  music, vibration); the note button only silences music. Both live in
  `Settings` (`user://settings.json`).
- Web: browsers unlock audio on the first tap, and Godot resumes a
  suspended audio context on every tap (iOS suspends it after a call or
  lock). To keep the first load small the tracks are not in the `.pck`:
  `godot/music/` has a `.gdignore` (Godot never imports them; imported
  but excluded tracks also made the export's file order depend on the
  file system, which broke the reproducible-build check),
  `tools/export_web.sh` copies them next to the page as `music_<id>.ogg`, and `Music` fetches the
  current chapter's track only after the first tap, so someone who leaves
  on the title screen downloads no music. Tracks pause while the tab is
  hidden. The editor reads them from disk; native exports have no music
  yet.
- The tracks are original, generated by `tools/music/compose.py` (numpy +
  ffmpeg, Vorbis q0 mono 32 kHz, seamless loops) and released as CC0; see
  `godot/music/LICENSE.md`. `tests/test_audio.gd` keeps each track under
  200 KB.

## Screens and layout

`Main` swaps screens with a short fade and keeps the UI readable on any
display: the window's short side is always 520–800 logical pixels
(about 1.4 logical pixels per CSS pixel on phones), so text and the
60-pixel minimum touch targets have the same physical size everywhere.

- Menu: one scrolling column in portrait; Bob on the left and the
  chapters on the right on wide screens. A big Play/Continue button
  starts the next unfinished level.
- Level: in portrait the speed/acceleration chips sit under the top bar
  and 2D levels suggest turning the phone; in landscape the chips move
  into the top bar so the world gets the height. The result card goes
  compact on short screens.
- Native phone builds keep buttons out of notches and home indicators
  (`UiKit.safe_insets`); browsers already keep the page inside the safe
  area.

## Platforms (§3)

- Renderer: Compatibility (OpenGL ES 3 / WebGL 2) on every platform, the
  only one that runs in browsers and the safest on older phones.
- Stretch mode `canvas_items` + aspect `expand`; `Main` sets the base
  size at runtime (see Screens and layout), and the world view fits
  whatever space is left. Phones may use either orientation.
- `export_presets.cfg` has Web (single-threaded, so no
  cross-origin-isolation headers are needed), Linux, Windows, macOS,
  Android and iOS. Every preset includes `*.json`, which Godot would
  otherwise leave out of the export. Export templates and signing are not
  in the repo.
- Web build: `godot/tools/export_web.sh` writes `web/` (PWA off; `bob.wasm`,
  `bob.js` and `bob.pck` also as `.br`, the wasm as `.gz`). The export is
  deterministic. Pull requests do not commit `web/`: after a merge CI exports
  it, runs the browser check and commits it to main (`publish-web` job); the
  homeserver bot then opens a pin-bump pull request (ADR-020 there).
- Loading screen: the page is Godot's export with our own shell,
  `godot/tools/web_shell.html` (preset `html/custom_html_shell`). Its
  loader is inline HTML/CSS/SVG plus a small script that runs before
  `bob.js`: Bob rolls along a line to a flag with the real download
  progress, hops when tapped, says rotating lines, and when the game is
  up `scenes/main.gd` calls `window.bobHere()` with the menu Bob's spot,
  so he glides there before the page clears. No extra requests (the test
  `tests/test_web_shell.gd` keeps it small and self-contained); keep the
  `GODOT_CONFIG`/`bob.js` lines as they are, `router.py` rewrites them.
- Title-screen Bob looks like his current form (`scenes/bob_forms.gd`, one
  look per `evolution` stage in `data/concept_graph.json`; a new stage
  needs a look, a test checks it). Easter eggs live in
  `scenes/easter_eggs.gd` (menu: rare, once per session, input cancels;
  costumes on every Bob: Santa hat 1-26 Dec, bunny ears Good Friday to
  Easter Monday (computed), hearts 14 Feb, witch hat 31 Oct) and in the
  loading screen (same costumes, the wrong-equation egg). Force one with
  `?egg=hat|easter|valentine|halloween|equation|sneeze|apple|ghost|pi`.
- Slim engine: `web/` is exported with Bob's own web template,
  `engine/web_nothreads_release.zip` (15 MB wasm instead of 32 MB, 3 MB
  brotli), built from `engine/bob_engine.py` by `godot/tools/build_engine.sh`
  (~6 min with a warm cache). It leaves out 3D, physics servers,
  navigation, XR, the advanced GUI (RichTextLabel, Tree, TextEdit...) and
  most modules (only GDScript, FreeType, the fallback text server, Ogg and
  Vorbis are on). **Using such a feature in the game needs it switched on
  in `engine/bob_engine.py` plus a rebuild, or the web build breaks while
  the desktop game works.**
- 3D chapters: a Godot page runs one engine for its whole life and the slim
  one has no 3D nodes. The 3D engine is a second template, built by
  `godot/tools/build_engine.sh 3d` from `engine/bob_engine_3d.py` (3D
  rendering + physics; ~0.5 MB more brotli). `export_web.sh` then also writes
  `web/3d/` (same pack, other `bob.js`/`bob.wasm`) and the router serves it at
  `/game/bob?engine=3d` (falls back to 2D if absent). Game code for a 3D
  chapter must only load 3D scenes on that engine: check
  `ClassDB.class_exists("Node3D")`; if false on the web, navigate with
  `JavaScriptBridge.eval("window.location.href='/game/bob?engine=3d'")` (progress
  in `user://` lives in IndexedDB and carries over). Needs beyond the 3D
  profile (glTF, CSG, JPEG...) go into `bob_engine_3d.py` only, never the 2D one.
  Desktop and mobile exports are unaffected.
- Loading: the homeserver serves the files per `router.py`: brotli or gzip
  by `Accept-Encoding`, and the page loads engine and pack from
  `play/v/<content hash>/...` with a one-year cache (new build = new hash).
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
# screenshot a level (or the menu, or a chapter intro) at a phone size
xvfb-run godot --path godot --resolution 844x390 -s tools/screenshot.gd -- 6 3 /tmp/level.png
xvfb-run godot --path godot --resolution 390x844 -s tools/screenshot.gd -- intro1 2 /tmp/intro.png
# random search for a solution where Bob mostly coasts (launches, orbits)
godot --headless --path godot -s tools/search_solution.gd -- levels/field_03_orbit.json 3 4000
# fly through waypoints and print a solution + fuel used
godot --headless --path godot -s tools/autopilot.gd -- levels/mech_07_spikes.json '[[16,11.5],[20,7],[2.5,2.5]]' 3
# re-compose the chapter music (needs numpy and ffmpeg; commit the .ogg files)
python3 godot/tools/music/compose.py
```
