# Bob Goes 3D — When and How the Third Dimension Enters

> Status: proposal, 2026-12-17. Answers Tom's question "Ab wann soll
> dreidimensional gedacht werden?" and plans the entry into 3D. Builds on
> [`master-spec.md`](master-spec.md) §8, [`evolution-roadmap.md`](evolution-roadmap.md)
> (ch11 "Another Direction") and Tom's chapter order of 2026-12-17
> (charge, magnetism, radioactivity directly after ch4 fields).
> Nothing here is built. **Tom decided (2026-12-17): option A, the 3D
> chapter comes right after magnetism** (§2). Reviewed by the
> `game-designer` agent (ai-toolchain); its findings are folded in (§9).

## TL;DR

- **3D thinking starts with magnetism, not with a new engine.** The first
  thing in Bob's physics that truly needs a third axis is the magnetic
  field: B points *out of the screen* (⊙) and pushes Bob *sideways*
  (F = q v × B). That works in the 2D engine with glyphs, and it gives Bob
  his first "there is another direction" moment for free.
- **The real 3D chapter follows right after magnetism** (recommended),
  with the charged-particle **corkscrew** in a B field as its signature
  level. The physics question the 2D chapter raises ("where does ⊙
  point?") is answered one chapter later instead of eight.
- **In 3D Bob has a body and walks** (Tom, 2026-12-17). He stands on the
  floor, the stick sets where he walks, he hops in the side-on view. He
  no longer flies as a pushed point; the 2D push-and-juice mode stays for
  field and orbit levels (§10).
- **The stick stays 2D; the camera picks the plane.** No camera drag, no
  second control: the stick always walks in the screen's plane, and the
  level switches between a few fixed views (side-on lane, floor) through
  world objects (a gate Bob walks through). Bob learns 3D as "two 2D
  views at once", which *is* the hidden math (vector components,
  projection).
- **After the 3D chapter 2D and 3D levels mix** (Tom, 2026-12-17): not
  every level has to be 3D, but from then on 3D appears more often, where
  it shows a fact better by playing it. And from that chapter on the
  **2D Bob can use his body as an extra ability**, because he is now aware
  of the third dimension (§10).
- **First build step is a spike** (one greybox level on `?engine=3d`,
  measured on a phone) before any chapter work. The 3D engine and the
  `?engine=3d` route already exist (PhysicsGame `engine/`, `web/3d/`,
  Homeserver ADR-017).

## 1. Why not earlier, why not later

The spec ladder (§8) says 1D → 2D → 3D → fields. Bob already ships
1D, 2D, energy and fields in 2D, and those chapters do not need depth:
every force in them lies in one plane. Depth only becomes *necessary*
where a quantity points out of the plane of motion:

| Where the 3rd axis appears in physics | Chapter | Needs a 3D engine? |
|---|---|---|
| Magnetic field B ⊥ to the plane, Lorentz force ⊥ to v and B | magnetism (new ch6) | No: ⊙/⊗ glyphs, circles stay in plane |
| Helix of a charge with a velocity component along B | 3D chapter | Yes |
| Angular momentum vector ⊥ to the spin plane, gyroscope | rotation | Glyph for spin; the gyroscope needs 3D |
| Inclined orbits, passing *over* a well | 3D chapter | Yes |
| Projection, shadows, viewing angle | 3D chapter | Yes |

So "when does Bob think in 3D?" has two answers: **in his head** from the
magnetism chapter on (⊙ arrows, cross product as "turning push"), and
**on screen** from the chapter right after it.

## 2. Options for the 3D chapter's position (Tom chose A, 2026-12-17)

Chapter order today (Tom, 2026-12-17): 1 line, 2 up, 3 energy, 4 fields,
5 charge, 6 magnetism/induction, 7 radioactivity, then oscillations,
waves, light, momentum, heat, rotation.

| Option | 3D chapter comes … | Pro | Con |
|---|---|---|---|
| **A (recommended)** | right after magnetism (new ch7, radioactivity moves one back) | ⊙ question answered immediately; corkscrew is the strongest 3D aha; cross product learned once, used at once; greyscale world (colour arrives later with light) makes shading the "depth arrives" payoff before "colour arrives" | the trunk switches engine mid-game (one page reload); from then on 2D and 3D levels mix (§10) |
| B | strictly per spec, right after ch2 | follows §8 literally | moves 7 built chapters; new players meet a reload and a camera in their first 10 minutes; ch3–4 gain nothing from depth |
| C | at the end, after rotation (today's roadmap ch11) | least risk, gyroscope fits | ⊙ stays unexplained for ~7 chapters; the biggest "wow" comes last, after most players stopped |

After the 3D chapter Bob does not "go back": he knows that his flat world
is *a slice* of a deeper one (intro line: "Bob will pretend he never saw
this. Bob saw this."). Later chapters mix 2D and 3D levels (§10).

## 3. Control: the stick stays 2D, the camera picks the plane

**Update 2026-12-17: Bob walks.** The first spike let Bob roll and fly as
a ball; Tom: in 3D Bob has a body and should walk accordingly. The spike
now has a figure (head, torso, arms, legs, walk cycle from the distance
walked, turns to where he goes, arms up and legs tucked while hopping,
squash on landing). Rules that follow: feet on the floor, walk speed
4.5 units/s with a 0.1 s ramp, a hop of about 1 unit (cannot clear a
wall), no juice needed for walking. The *lane view* locks his depth so he
walks only left and right, like in the 2D chapters, and stick up hops; the
*floor view* lets him walk anywhere on the floor, stick up = away, no hop.
Everything below about "flying through a ring" now reads "walking through
a gate".

**Look (Tom, 2026-12-17):** out of proportion on purpose, a huge head on a
tiny body, and the body itself properly proportioned; cute. Details in
`docs/art-style.md`. Consequence for the camera: from the tilted floor view
the big head hides most of the body, so Bob reads as a face from the front
and as a ball from above; the lane view is where the figure is seen.

The one-stick rule holds (no tap, no second button, no drag). The
roadmap's "fixed orbit camera with one-finger drag" **breaks it**: the
floating joystick appears wherever the finger lands, so a drag gesture
for the camera would collide with every push. Replaced by:

- **The stick always pushes in the screen plane**, exactly like 2D.
  Nothing new to learn on the first 3D level.
- **Fixed views.** Each level has 1–3 camera views: front (x/y, like 2D),
  floor (x/z) and side (z/y). Floor and side views are tilted 20–25° from
  straight on, never exactly top-down, so the drop line and the shadow
  stay readable. **The floor view is a floor view:** Bob moves on (or at
  a fixed height over) the floor, stick up = away into depth, and the
  stick cannot lift him there.
- **Up means something new, so show it where the eye is:** for 2 s after
  every swing the joystick ring shows a floor arrow and an "away" glyph,
  and a short floor arrow appears under Bob.
- **View rings** (world object, the verb comes from the world): Bob
  flies through a ring and the camera swings 90° to the next view in
  600 ms (ease-out). **The sim pauses during the swing** (pure camera
  move, replays stay deterministic), so Bob never falls uncontrolled.
  A held push keeps its direction *in world space* until the finger lifts
  or the stick drops below the 0.12 dead zone; only then does the stick
  use the new view's mapping (exit-gap rule, as for lamps and cups). The
  ring and Bob still answer every input within 100 ms (glow, squash).
  Velocity is kept, so Bob's motion visibly "turns into" the new plane.
- **Depth cues, always on:** blob shadow on the floor (no shadow maps),
  a drop line from Bob to the floor, a floor grid with 1-unit cells,
  and slight fog with distance. Pre-colour world: shading in the ink and
  moonlight greys only.
- **Camera:** perspective with a narrow field of view (30°) so sizes
  read almost like 2D. Sizes in CSS px on a 360 px short side (the game
  scales its short side to ≥ 520 logical px, so 44 CSS px ≈ 64 logical
  px): Bob ≥ 24 CSS px **at the far end of the level's depth range**
  (perspective shrinks him; cap the depth range accordingly), flag and
  view rings ≥ 44 CSS px. Checked per level and view with the screenshot
  tool.

Variant considered and left out: tilt (gyro) for the depth axis. It is a
second control, fails on desktop and in reduced-motion settings.

## 4. Chapter sketch: "Another Direction" → Deep Bob (4 levels)

Adjusted from roadmap ch11 and cut to 4 levels like chapters 1–6: a
first 3D chapter already brings a reload and a new camera. Gyroscope
moves to the rotation chapter (needs spin first); Tilted Orbit and Three
Moons become tier-2 remixes (§4.1).

| Level | View(s) | Aha |
|---|---|---|
| deep_01 Sideways Into Depth | lane → floor | The wall blocks the lane and a hop does not clear it. The gate is *behind* Bob: walking back through it unlocks depth, then Bob walks *away* around the wall (the gate alone never wins) |
| deep_02 Two Views ★ | front + floor, one ring | The same push in two views adds up to one diagonal path in space (components) |
| deep_03 Shadows Lie | front, tilted | The floor shadow says the path is blocked; the drop line shows Bob is above the bar (projection) |
| deep_04 Corkscrew ★ (Bob curls up: point mode, §10) | along B → across B | A charge (Charged Bob from the charge chapter) spirals in a B field: a circle seen along B, a wave seen across B, a helix in space. The player sets only the speed along B on a 5-stop launcher (stops ≥ 44 CSS px apart) so the pitch reaches the flag after exactly 2 turns; doing nothing loses (test) |

### 4.1 Tier-2 remixes (later)

- Tilted Orbit: one idea only, the plane can tilt; any push of ≥ 0.5 s
  along z at any time tilts it (no node timing).
- Three Moons: fly through the null point (a sphere of 0.6 units,
  ≥ 44 CSS px; it is a saddle, so no stopping needed), with the second
  view as a 30 % look-only inset.

- **Deep Bob** (`third_dimension`): shaded body and a real floor shadow.
  His card says "can see depth", not a verb (the push stays the push).
  In later 2D chapters a 2 px shading on his lower half stays as a
  souvenir (canvas gradient, 0 KB). Voice: "There is another direction. Of course there
  is." (callback to ch2).
- Hidden math: 3D vectors, components, projection, cross product
  (tier 2: (x, y, z) readouts and 3D Pythagoras; tier 3 as in
  `tiers-roadmap.md`).
- Sound: the music gets a stereo-widened copy of the ch2 theme; view
  swings get a soft whoosh (synthesised, 0 KB).

## 5. Technology

What exists: `engine/bob_engine_3d.py` + `engine/web_nothreads_3d_release.zip`,
`web/3d/` (bob.js, bob.wasm.br/.gz), router `?engine=3d`, Homeserver
ADR-017. The 3D engine is a superset of the 2D one and loads the same pck.

What has to be built:

1. **Sim:** the kernel itself is almost dimension-free, but particles,
   geometry and modules use Vector2, and walls are Rect2 with axis-based
   collision. 3D mechanics is therefore a rewrite, not a port: a 3D
   particle/geometry pair (boxes) and a 3D mechanics + field module
   (gravity wells, flows, B field). Levels already carry
   `"dimensions": 2` (all 40), so `dimensions: 3` selects it. Keep it
   deterministic (stored solutions replay), no Godot physics.
2. **View layer:** `world_view_3d` as its own scene (world_view.gd is
   near the 1000-line lint limit): MeshInstance3D primitives (spheres,
   boxes), blob shadow quad, grid, view-ring camera. Compatibility
   renderer (WebGL2), no real-time shadows, no post effects.
3. **Engine switch:** entering a `dimensions: 3` level from the 2D engine
   reloads to `?engine=3d` behind the Bob loading screen ("Bob is
   unpacking a third direction…"). This happens mid-game for every
   player, so it has to feel like the reward: target ≤ 2 s at 10 Mbit. Once on the 3D engine, stay on it
   (it plays 2D levels too); no reload back. Progress lives in
   IndexedDB and must carry over: test it.
4. **Tests and tools:** level validator understands `dim`; solver/policy
   tools in 3D; screenshot tool per view; web check of the 3D build with
   `tests/web/play_levels.py`. CI must build/verify the second engine
   (it is committed like the 2D one).
5. **Homeserver:** CSP already grants `'wasm-unsafe-eval'` to
   `/game/bob`; check that `?engine=3d` is covered by the same rule and
   that the 3D files fall under the immutable `/play/v/` cache.

## 6. Hooks to add now (small, invisible)

- Level format: the existing `dimensions` field; the validator rejects 3
  until the 3D kernel exists (no second field).
- `chapters.json`: optional `engine` field ("2d" | "3d").
- `concept_graph.json`: the evolution list is linear and must follow
  chapter order; insert Deep Bob (`third_dimension`) at the chapter's
  position when it is built, not before.

## 7. Steps (effort in threads: S < 1, M ≈ 2–3, L ≥ 4)

| Step | Effort | Done when |
|---|---|---|
| 0 Tom picks the position (§2) | – | done: option A |
| 1 **Spike** (built, results in §7.1): greybox deep_01 with one view ring on `?engine=3d`; measure | S | ≥ 50 fps on a mid-range phone in the web build; reload into the 3D engine ≤ 2 s and ≤ 0.6 MB extra at 10 Mbit; held push through the swing behaves as §3 (game-designer review on screenshots) |
| 2 Charge + magnetism chapters with ⊙/⊗ glyphs (2D) | M each | Lorentz circles readable without colour |
| 3 3D kernel + view layer + engine switch | L | deep_01–03 playable, deterministic replays |
| 4 Corkscrew, Deep Bob, intro, music | M | all 4 levels pass solver, web play and review |

**Steps 3 and 4 built (2026-12-18):** `godot/sim3d/sim3d.gd` (`Sim3D`) is the
data-driven 3D kernel: body mode (walk, hop in the lane view, stand on box
tops, boxes that overlap his height are walls, `pit_below`), point mode
(launcher with speed stops, exact rotation about B, helix), view gates.
The four levels are in `godot/levels/deep_0*.json` and in the index as
chapter 7 "Another Direction" (`ch_deep`, right after magnetism), with
intro scenes (`scenes/story_deep.gd`) and their own track (`ch_deep.ogg`).

- View layer: `godot/scenes3d/world_3d.gd` builds the level from Sim3D
  (boxes, goal, rings, field lines, launcher, Bob figure or curled-up ball
  with trail, blob shadows and drop lines under Bob and floating boxes) and
  owns the cameras per view (`lane`, `floor`, `along`, `across`), the 600 ms
  swing, low tall walls from above, the portrait follow camera and a free
  band at the top for the HUD. `scenes3d/level_screen_3d.gd` is the screen
  (briefing, stick, "away" glyph, speed stops, clock star, result card).
- Engine switch: `main.gd play()` sees `dimensions: 3`. Without Node3D (slim
  2D web engine) it reloads `/game/bob?engine=3d&level=<id>` (other keys
  kept); on the 3D engine `_play_from_url()` opens that level. Progress is in
  IndexedDB, shared by both engines. The player stays on the 3D engine
  afterwards (it runs the 2D levels too).
- `prefetch_3d_from` is now `mag_01`: the whole magnetism chapter warms the
  cache.
- Since every level is open from the start (Tom, 2026-12-18) a player can
  reach the 3D chapter straight from the menu, so the menu also starts the
  prefetch once it has been on screen for `EnginePrefetch.MENU_DELAY` (4 s),
  once per session; the switch itself starts it at the latest.
- Switch, smoother (2026-12-18): the 2D page shows a card in the loading
  screen's colours with its first 3D line, then reloads; the 3D page's loader
  shows 3D lines, keeps Bob hopping with compositor (CSS) animations while the
  engine blocks the main thread, and stays until the level has drawn
  `HANDOFF_FRAMES_3D` frames (main.gd calls `bobHere()`; the 12 s timer is
  only a fallback). A direct 3D start no longer builds the menu first.
- Tests: `test_sim3d.gd`, `test_level_screen_3d.gd` (switch URL, chapter
  order, Bob on screen in every view on a landscape and portrait phone, win
  with clock star); the 2D level tests run 3D levels through Sim3D.
  `tools/screenshot.gd` shoots 3D levels too; `tests/web/play_levels.py`
  follows the engine switch (deep_01 won in the browser).
- Still open: "Deep Bob" form, real-phone fps (needs a deploy).

If the spike misses its targets (frame rate or readability on phones),
fall back to "2.5D": keep the 2D engine and fake depth with a second
orthographic view drawn side by side. Decide that after step 1, not now.

## 7.1 Spike results (step 1, 2026-12-17)

Built as a throwaway in `godot/spike3d/` (sim, body figure, 3D view, HUD; 8 tests in
`tests/test_spike3d.gd`), opened with `/game/bob?engine=3d&spike=3d` or
locally `godot --path godot -- --spike3d`. Measured with
`tests/web/spike3d.py` (local router, 10 Mbit/s, 80 ms, 4x CPU, a browser
without GPU; three runs, numbers are ranges).

| Target | Result | Verdict |
|---|---|---|
| Level works in the real 3D web build | won in portrait and landscape, no console errors, no CSP violations | met |
| One idea readable | front view: first push right bumps the wall; flying up through the raised ring swings to the floor view, the lowered wall shows the gap | met (game-designer review on screenshots, 5 MUST fixed) |
| Bob walks (Tom's change, built afterwards) | figure with walk cycle, hop, landing squash; 8 sim tests; won again in both orientations after the change, console clean | met; the feel on a thumb is **not yet tried on a phone** |
| ≥ 50 fps on a mid-range phone | 37–59 fps in a GPU-less browser (software rendering, not a phone number) | **open: needs a real phone** |
| Switch into the 3D engine ≤ 2 s, ≤ 0.6 MB extra | without prefetch 10–12.6 s and 3.6 MB (the whole 3D wasm, 3.53 MB brotli, is a different file); with the 3D engine already cached 5.5–8.2 s and 25 KB, the same as a repeat 2D visit (4.5–6.6 s here) | **missed without prefetch**; with prefetch the switch costs only the reload |
| First visit straight into 3D | 11.7–12.6 s / 3.96 MB vs 2D 8.4–9.6 s / 3.49 MB (+0.47 MB) | for comparison |
| Bob ≥ 24 CSS px | ball version: landscape 59 px front / 47 px floor; portrait 390 px: 28 / 25 px; 360 px: 27 / 22 px. Walking version (height / width): landscape lane view 88 / 44 px, portrait 390 px lane view 45 / 22 px, floor view only 23 / 18 px tall | **portrait floor view misses**: the tilted view foreshortens the standing figure |

Consequences for the real chapter:

- **Prefetch the 3D engine** (bob.js + bob.wasm of `web/3d/`, 3.6 MB) in
  the background during the chapter before (magnetism), after the first
  level is won and only on Wi-Fi-like connections (`navigator.connection`
  if present). The switch is then a normal reload. Alternative to decide
  later: ship everyone the 3D engine (+0.47 MB, about +2 s on the first
  visit) and never reload.
- **Portrait needs a closer camera**: follow Bob with a window of about
  11 units instead of fitting the whole 16-unit world (the standing
  figure is 23 px tall in the portrait floor view).
- The 3D engine still has Godot's 3D physics on (`bob_engine_3d.py`);
  the sim never uses it, so switching it off should shrink the wasm.
- Feel fixes found by the spike and kept in the design: ring raised so the
  wall is met first; walls drawn 1.2 units high in the floor view; world
  box edges as a visible lid; floor friction so depth pushes do not slide
  Bob back and forth; held push keeps only x/z after the swing and ends on
  a > 45° change of direction (keyboard has no dead-zone gap); "away"
  glyph again on a wall bump in the floor view (at most every 3 s).
- Gotcha: a `CanvasLayer` cuts theme inheritance, and the slim web engine
  has no default font, so HUD labels showed boxes until the HUD set
  `UiKit.make_theme()` itself.

## 7.2 Prefetch and portrait camera (built 2026-12-17)

- **Prefetch.** `EnginePrefetch.maybe_start(level.id)` runs when a level
  screen opens. From the level named in `levels/index.json` key
  `prefetch_3d_from` (now `mag_03`, the level before the magnetism chapter
  ends; move the key when the 3D chapter lands) every level starts it once
  per session. It fetches `/game/bob?engine=3d`, reads the versioned
  `bob.wasm` and `bob.js` from its preload links and fetches both with the
  loader's own default request, so the browser has them cached when the
  page switches. No eval (CSP), failures are silent, 2D web build only.
  Checked in Chromium: `mag_01` fetches nothing, `mag_03` fetches the 3D
  page and both engine files. The switch then costs what a repeat visit
  does (spike table: 6.2 s / 25 KB instead of 9.3 s / 3.6 MB).
- **Portrait camera.** On a portrait screen the 3D view shows a window 11
  units wide and follows Bob along x (held inside the world, eased,
  `Sim.follow_focus_x`). Bob's head is about 65 px instead of 22 px on a
  390 px wide phone. Landscape keeps the whole world in view. Real-phone
  fps is still open and waits for a deploy.

## 8. Left out on purpose

Free camera, tilt control, real shadow maps, a 3D version of *every* level
after the 3D chapter, Godot physics, textures (procedural greys only).

## 9. Game-designer review (2026-12-17), folded in

MUST, fixed above: the stick was muted 750 ms while Bob kept falling (now
the sim pauses, held push stays in world space); a straight top view hid
both depth cues (now tilted 20–25°); "up" changes meaning between views
(now shown on the joystick ring); the corkscrew aha was wrong (a helix
seen across B is a wave, not a line) and the level flew itself (now a
5-stop launcher); "Over, Not Around" taught the opposite of its aha and
could win by itself (renamed, flag off-axis). SHOULD, fixed: reuse
`dimensions`, 4 levels instead of 6, remixes simplified, sizes in CSS px
at the far depth, the reload as part of the reward, step 3 sized L.
The reviewer agreed with option A from the player and teaching view.

## 10. After the 3D chapter: mixed levels and the body in 2D (Tom, 2026-12-17)

Tom: not all levels after the introduction of 3D have to be 3D, but from
then on more often, to show facts better by playing them. And from then on
the 2D Bob should be able to use his body, as a further ability, because
he is now aware of the third dimension. This is a proposal for how that
fits the existing rules; the open points are at the end.

**Two ways Bob moves** (a level says which, field `rules.mode`; the player
never switches, so the one-stick rule holds):

| Mode | Where | Stick | Cost |
|---|---|---|---|
| point (today) | chapters 1 to the 3D chapter, field/orbit/wave levels, the corkscrew | push, juice | juice |
| body (new) | 3D levels, and 2D levels from the 3D chapter on that allow it | sideways walks on ground, up hops, no flying | free (juice only for pushes in the air) |

**What the 2D body ability is.** In a 2D level with `rules.mode: "body"`
Bob can stand on ground, walk (3.5 units/s), hop (about 1 unit, as in the
3D lane view) and still push with juice in the air. It is *an additional
ability*, announced by a short story beat ("Bob has legs. Bob knew. Bob
forgot."), shown on his form card, never required in an old level.
Existing levels of chapters 1 to the 3D chapter keep `mode: point`: their
puzzles assume that the floor is a hazard for fuel, and walking would
solve some of them for free (mech_09 to mech_12, field_01).

**Mixing.** A chapter after the 3D chapter lists its levels with
`dimensions` 2 or 3 and `mode` each. Guideline: 3D where depth is the
point (projection, orbits that tilt, flow past an obstacle, three-body
nulls), 2D where a plane is enough; about one level in three at first.
Because 3D levels need the 3D engine, the engine choice follows progress:
a player who has reached the 3D chapter always loads the 3D engine
(+0.47 MB first visit), so mixed chapters never reload between levels.

**Hooks to add now** (invisible): `rules.mode` (default "point") in the
level format and validator; `dimensions` already exists. Nothing else
before the 3D kernel exists.

**Open points for Tom:**
1. ~~Corkscrew: ball or separate charge?~~ **Decided by Tom (2026-12-17):
   Bob curls into a ball** (point mode in 3D, with juice as today). The
   level's `rules.mode` says so; the player never switches. The intro beat
   and the curled-up look (the 2D disc Bob with a 3D shading) are still to
   be designed.
2. ~~Does walking cost juice?~~ **Decided by Tom (2026-12-17): no.**
   Walking in 3D is free. Only air pushes cost juice, as today.
3. ~~Retroactive body mode for old levels?~~ **Decided by Tom
   (2026-12-17):** old 2D levels may later get remix variants that let Bob
   use his body. The originals stay in point mode (`rules.mode` "point",
   unchanged). A remix is a separate level entry that points at the original
   layout, so progress, trophies and solvability tests of the original are
   untouched. Which levels get a remix, and when, is still open.
