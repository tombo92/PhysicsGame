# Bob's Evolution and the Next Chapters — Design Roadmap

> Status: proposal, 2026-12-16. Builds on [`master-spec.md`](master-spec.md)
> (§ numbers refer to it) and the four chapters that ship today. Nothing here
> is built yet; it is the menu Tom picks the next chapters from.
> Reviewed by the `game-designer` agent from tombo92/ai-toolchain (concept and
> review pass); its findings are folded in and listed at the end.
> Tiered difficulty (tier 2 "Bob Counts", tier 3 "Bob Proves") on top of
> every chapter: [`tiers-roadmap.md`](tiers-roadmap.md). It amends two rules
> here for tier 2/3 only: the glass "bend ratio" may become a dial, and the
> "Hard Remix" (§4.4) becomes part of the tier-2 floors (tier 1 keeps one
> remix per chapter).

## TL;DR — what comes next

**Update 2026-12-17 (Tom):** electricity, magnetism and radioactivity come
directly after chapter 4. Built: ch5 "Opposites Attract" (charge, em_01-04,
→ Charged Bob), ch6 "Round and Round" (magnetism and induction, mag_01-04,
mag_04 uses the new flip-charge ability), ch7 "Falling Apart"
(radioactivity, rad_01-02). The chapters below move back by three (the
oscillations chapter is now ch8, heat ch12); their ids (ch5_osc, ...) stay
so saves and music files keep working. A 3D chapter after magnetism is
planned in `3d-entry.md`. Bob's abilities: `abilities.md`.

Tom decided (2026-12-16) to follow the spec ladder, oscillations before
waves:

| # | Chapter | Status | Effort | New engine features |
|---|---|---|---|---|
| 5 | **"Bob Wobbles"** — oscillations: spring, resonance, damping, isochronism | built (4 levels) | M | none (GDScript `wave` module, canvas drawing) |
| 6 | **"Making Waves"** — pulses, superposition, standing waves, 2D interference → *Wave Bob* | built (4 levels) | M | none |
| 7 | **"Bob Sees the Light"** — ray optics, the world gains colour → *Luminous Bob* | built (6 levels) | M–L | one canvas_item shader (core) |

The game-designer review had preferred light first, for the colour payoff;
the spec order wins, and light now follows waves directly, which also puts
wave optics (Prism Bob) right after both. None of the three needs an engine
rebuild or adds to the first load (data + GDScript + synthesised sfx +
lazily loaded music, ~120–160 KB per chapter after the first tap).

## 1. Where Bob is today

| Chapter | Domain | Levels | Bob after it |
|---|---|---|---|
| 1 Life on a Line | 1D motion | mech_01–04 | Moving Bob |
| 2 Up Is a Thing | 2D, gravity | mech_05–08 | Force-aware Bob |
| 3 Bob Keeps a Budget | energy, work | mech_09–12 | Energy-aware Bob |
| 4 Pulled From Everywhere | fields, wells, orbits | field_01–04 | Field-interacting Bob |
| 5 Bob Wobbles | oscillations | osc_01–04 | (unchanged) |
| 6 Making Waves | waves | wave_01–04 | Wave Bob |

The one control is the push joystick with a fuel budget. Every new chapter
below keeps that control and adds **at most one new verb**, so a phone
player never learns a second control scheme mid-game.

## 2. The evolution tree

The spec's ladder (§6) is a line. Playing it as a line would make every
chapter wait for the previous one, so the tree has a trunk (the spec ladder,
required) and side branches (optional chapters that give Bob a new look and
a new verb). A form is earned when its chapter's concepts are unlocked, as
today (`concept_graph.json` → `evolution[].requires`).

```
Point → Moving → Force-aware → Energy-aware → Field-interacting
                                                   │
             ┌──────────────────────┬──────────────┼───────────────────┐
             ▼                      ▼              ▼                   ▼
  (ch5 oscillations)
      Wave Bob ──► Luminous Bob     Social Bob ──► Warm Bob      Spinning Bob
      (ch6)        (ch7, colour)    (momentum)     (thermo)      (rotation, gets a size)
             │            │                          │                 │
             └─────► Prism Bob (wave optics) ◄── Charged Bob (EM)      ▼
                          │                                      Deep Bob (3D, ?engine=3d)
                          ▼                                            │
                     Quantum Bob                                       ▼
                          │                                   Swift Bob (relativity-lite)
                          ▼
                     Theoretical Bob (symmetry, rule editing)
```

| Form | Earned by | Look (ink and moonlight → colour after ch7) | New verb / ability | Voice shift |
|---|---|---|---|---|
| Luminous Bob | `light`, `reflection` | Bob's warm glow becomes a real light source: he casts rays; first colour (amber only, then the full spectrum from the prism) | **Shine**: in a lamp socket the stick aims a beam instead of pushing | discovers adjectives for colours, overuses them |
| Wave Bob | `waves` | a faint ring around Bob that ripples when he pushes; after 2 s standing still he idles with a gentle wobble (cosmetic, no new verb) | none new: timing pushes with oscillations is the skill | starts counting in rhythm: "one, two, wob-ble" |
| Prism Bob | `interference` | a thin rainbow rim that shifts hue with phase | **Phase shift**: socket beams pass through phase plates Bob bumps on detents | "Bob has opinions about teal now." |
| Social Bob | `momentum` | other Bobs-like pucks exist; Bob gets a tiny cape trail that shows momentum length | **Shed mass**: spend fuel as thrown pellets (rocket, Newton 3) | first time Bob says "we" |
| Warm Bob | `temperature`, `entropy` | jitters with heat; a soft orange aura scales with temperature | **Warm / cool** the area around him | grumpy when cold, chatty when warm |
| Charged Bob | `charge`, `magnetism` | a + or − glyph in his eye highlight; red/blue tint | **Flip charge** (one button) | puns on attraction, immediately regrets them |
| Spinning Bob | `angular_momentum` | Bob gains a *radius* (he was a point!) and a visible spin stripe | **Spin up / tuck in** (pirouette effect) | "Bob has a size now. He is not handling it well." |
| Deep Bob | `third_dimension` | shading, a real shadow on a floor | full 3D push | callback to ch2: "There is another direction. Of course there is." |
| Swift Bob | `light_speed` | Doppler tint: blue in front, red behind (needs colour) | **Boost** close to c, time runs slow for him | speaks in slightly stretched text |
| Quantum Bob | `superposition`, `tunneling` | a glow cloud with 2–3 faint ghost Bobs | **Spread out / look** (collapse) | "Bob is probably fine." |
| Theoretical Bob | `symmetry`, `invariants` | drawn as a blueprint outline | **Edit a rule** (gravity sign, mirror axis, frame) | calm, smug, finally in charge |

**One-stick rule.** There is no tap and no second button. Every verb above
maps onto the stick through the world: a socket or station Bob sits in
changes what the stick does (aim, heat, flip charge, edit a rule), or the
verb *is* the push (throwing pebbles, tucking in by pushing towards the
axle). A chapter that cannot do that needs a UI decision first.

The trunk (Wave → Quantum → Theoretical) matches the spec; Luminous Bob
follows Wave Bob, as in the spec (see TL;DR). Branches can be
reordered freely; the recommended order is in §5.

## 3. Chapter designs

Each chapter: core mechanic, Bob's change, levels with the intended aha,
hidden math ability (§7), difficulty curve, intro beats, sound, engine needs.
Level ids follow the existing pattern (`<domain>_NN`). Levels marked ★ are
the chapter's "signature" level (the one we screenshot).

### Chapter 5 — "Bob Wobbles" (oscillations) → built

Tom's decision (2026-12-16): follow the spec ladder, and oscillations come
before waves, so the old combined chapter is split in two chapters of 4
levels each, like chapters 1–4. Built in `godot/levels/osc_*` with the
`wave` module (`godot/sim/modules/wave_module.gd`).

**Core mechanic.** Bob rides **cups**: a cup on a spring or a pendulum. One
stick, two meanings that never mix: the sideways part of a push pumps or
brakes the cup, and a mostly-up push (y ≥ 0.45) held 0.15 s hops Bob out.
The spring is linear; the pendulum is a real one (sin θ, Tom asked for loops): small
swings keep the period, wide ones lag a little, and it can loop over the
top. Runs are deterministic, so solutions replay exactly. Clocks are small
pendulums that only tick; gates are walls that open once per period.
The clock ticks low and Bob's own cup ticks high whenever they pass the
middle, so the beat is heard, not only seen (sim-driven, 0 KB).

| Level | Setup | Aha | Window (measured) |
|---|---|---|---|
| osc_01 Boing, Forever | Spring cup, flag above one end of the trip, floor spikes | The motion repeats; wait for the cup to come under the flag, hop | ≥ 0.6 s, several per 4 s period |
| osc_02 Swing Set | Pendulum cup at rest, weak push (1.2 N), flag high to the side | Small pushes in time build a big swing: resonance | hop window 0.6 s; pump timing ±0.25 s |
| osc_03 Calm Down | Spring cup swinging 5 m next to spikes, flag in the middle, must stop there | Pushing against the motion takes energy out: damping | continuous (no timing), 30 s limit |
| osc_04 Same Beat | Pendulum + clock pendulum of the same length; gate opens on the clock's beat; flag behind it | A wide swing takes as long as a tiny one: Bob's ticks stay on the clock's beat | hop window 0.4 s, every 5.1 s |

- Hidden math: repetition, rhythm, opposites, periodic functions (win cards mention the period T).
- Intro beats: springy, repeat (position over time as a curve with T marked), pump (grow, then calm), tick (big and small swing, same beat), wobble.
- Music: a 3/4 waltz, 108 bpm, G major, 40 s, 119 KB, lazy as before.
- Bob's form stays Field-interacting; Wave Bob comes with chapter 6.

### Chapter 6 — "Making Waves" (waves) → Wave Bob — built

Built in `godot/levels/wave_*` on the same `wave` module. A rope's height is
an analytic sum of travelling Gaussian pulses and an optional standing
wave; it supports Bob from below and only lifts him (no sideways carry,
which is the point of the first level). Pulses are slow and wide enough
(acceleration below g) that Bob rides them instead of being thrown. Ponds
hold two coherent sources; the hazard is the time-averaged intensity
cos²(π·Δr/λ), so calm lines hold still while the drawn ripples move.

| Level | Setup | Aha | Tolerance (measured) |
|---|---|---|---|
| wave_01 Rope Lift | Pulses from the left end every 7 s; ledge next to the rope's end | The bump travels, the rope only goes up and down; ride it up, push onto the ledge | 1.1 s per pulse |
| wave_02 Two Bumps Meet | Pulses from both ends meet at x = 14 under a flag that one bump cannot reach | Heights add up where they meet (superposition) | stand within 1.7 m; fuel 8 |
| wave_03 Still Points | Standing wave, spikes above the bellies, goal at a node (stop there) | Nodes never move; hop node to node when the next belly is low (a matched drift also works) | ≥ 0.5 s start window per hop |
| wave_04 Quiet Spot | 2D pond with two buoys; rough water (time average > 0.6) kills | Interference: a calm line runs down to the flag. Unlocks Wave Bob | ±5° on a straight shot, steering allowed |

- Music: a rolling 6/8 track, 92 bpm, E minor, 145 KB, lazy.
- Intro beats: flick, meet, stand, ripples, wavebob.

### Chapter 7 — "Bob Sees the Light" (ray optics) → Luminous Bob — built

**As built** (`godot/levels/light_*`, `OpticsModule`): the plan below held,
with these changes. Leaving a lamp is *pulling back* against the way the
lamp faces (held 0.3 s), and aiming is limited to the half circle it faces,
so aiming and leaving never overlap on the one stick (a full push held
0.4 s, as planned, would have thrown Bob out while aiming). light_05 is a
bent light pipe (a periscope-style 45° face) instead of a pool, and
light_06 has three colour receivers (no yellow mix yet). One music track
for the chapter (D lydian, 76 bpm, 125 KB); the colour clouds arrive with
the prism win. Every stored aim also wins 6° off, and the straight aim at
the target fails in 02–06 (tests/test_optics.gd).


**Core mechanic.** The world is dark ink. Bob finds **lamp sockets**: while
he sits in one, the joystick aims a beam instead of pushing him (no drift,
no fuel), and the beam stays locked when the thumb lifts. A full push
(≥ 0.95) held for 0.4 s pops him out. One stick, no second button. He routes
the beam with mirrors, glass and a prism to wake "sleeping" receivers;
lit receivers open doors or become platforms.

**Colour timing.** Levels 01–05 use one hue only: Bob's amber beam. The
prism in the finale releases the full spectrum, and from then on the
backdrop and menu keep a little colour (§5 visual evolution rule). Goal mint
and danger red stay reserved; receivers carry **glyph shapes** as well as
colour (colour-blind players), and no receiver is pure red (≥ 15° hue
offset).

**Aiming on a phone.** Beam directions snap to 15° (24 directions); every
stored solution uses those angles. Receivers ≥ 1.5 units wide (≈ 9 % of the
16-unit short side), so ±4° still hits at 20 units. Beam paths ≤ 20 units so
levels read in portrait. Movable optics are on detents, never free: mirrors
turn in 7.5° steps when Bob bumps them (beam moves 15°), a lens slides on a
rail with 5 stops.

**New world objects.** `sockets`, `mirrors` (fixed or detent), `glass`
(polygon + bend ratio), `prism`, `receivers` (glyph, optional hue),
`shadows` (opaque blocks).

| Level | Setup | Aha |
|---|---|---|
| light_01 Lights On | Pitch dark; Bob's glow reveals a socket; a 4-unit spike pit separates Bob from the receiver/door | Light crosses what Bob cannot, in a straight line. Aim and it goes there |
| light_02 Bounce Off | Receiver hidden behind a wall; one fixed mirror | Angle in equals angle out |
| light_03 Turn the Mirror | Bob bumps a detent mirror (7.5° steps) between two sockets | Bob changes the geometry, not the light |
| light_04 Bent Straw | A glass block between socket and receiver | Light bends entering glass; aim "wrong" to hit right |
| light_05 Into the Pool | The beam must leave water but stays trapped beyond a critical angle; a glass light pipe carries it round a corner | Total internal reflection: past a critical angle the surface is a mirror |
| light_06 Rainbow Key ★ | A prism splits white light (dispersion exaggerated to ≥ 8° red–blue); three glyph receivers need three colours. Last receiver: two beams add to yellow | White is all colours, glass bends them by different amounts, light adds up. **The world gains colour here.** Unlocks Luminous Bob |

Lens (focus) and corner reflectors move to Prism Bob (wave optics), where
there is room for them.

- **Hidden math:** geometry and angles (reflection), "bend ratio" (Snell) shown only as Bob's note on the win card, never as a control.
- **Difficulty curve:** 01–03 one surface each, 04–05 one medium each, 06 combines. Time limits off for 01–03 (waiting and aiming should be calm).
- **Fail lines:** a miss is a laugh, not a dead screen: ≥ 4 rotating lines per chapter ("Bob lit the ceiling. The ceiling is thrilled.").
- **Intro beats:**
  1. "Bob has been glowing this whole time. Nobody mentioned it."
  2. "He points the glow somewhere. It goes there, in a perfectly straight line. Show-off."
  3. "It hits something shiny and comes back at a different angle. The same angle, actually. Bob checks twice."
  4. "Inside glass, light gets lazy and bends. Bob relates."
  5. "Then a triangle of glass splits his light into… colours? Bob did not know he contained colours."
- **Sound/music:** each lit receiver plays a pitched chime (a chord builds over the level, Sfx synth, 0 KB). Music: track A is monochrome (a single sine pad) for levels 01–05; track B, with the full arrangement, starts after the prism. Both from `compose.py`, ~150 KB each, lazy.
- **Engine needs:** `OpticsModule` (GDScript): ray casting against segments and polygons, reflection/refraction, ≤ 16 bounces per beam per frame. Colour: a `world_colour` value in progress, a `canvas_item` shader on the backdrop blending from the ink palette to the coloured one (core Godot, no rebuild), and a saturation knob in `Palette`. Sockets are a new input mode in `LevelSession`, not a new control.
- **Risks:** aiming precision on phones (snap + detents above); colour must not weaken goal/danger readability.

### Chapter 8 — "Bob Isn't Alone" (momentum and collisions) → Social Bob → built

Built in `godot/levels/mom_01`–`mom_06` with `MomentumModule` (top-down
air table, no gravity, except mom_01 on a line). mom_07 Rendezvous is left
for later: an orbit meeting needs a second steerable Bob. Plates under
pucks open doors, so every level ends with Bob reaching the flag himself.

**Core mechanic.** Other bodies (pucks, rocks, a sleepy "Rob") that Bob can
hit. Momentum transfers; Bob can also throw mass to push himself (rocket).

| Level | Aha |
|---|---|
| mom_01 Newton's Billiards | Bob hits a resting puck of equal mass head-on: Bob stops, the puck goes. Momentum moves over |
| mom_02 Heavy Neighbour | A heavy rock barely moves; Bob bounces back. Mass matters in collisions |
| mom_03 Cradle | Five pucks in a row; hitting one end launches the other end into the flag |
| mom_04 No Fuel, Just Pebbles ★ | Fuel = pebbles; throwing one backwards pushes Bob forwards (rocket, Newton 3) |
| mom_05 Sticky | Bob sticks to a moving platform-puck; the pair moves slower together (inelastic) |
| mom_06 Bank Shot | Glancing collisions split momentum into two directions; aim to send the puck around a corner |
| mom_07 Rendezvous | Two Bobs in orbit need to meet (callback to ch4) |

- Hidden math: vectors adding (linear algebra seed), conservation as "nothing gets lost".
- Bob: first "friend" (Rob, a grey puck that never speaks). Voice: "we".
- Sound: pool-ball clacks with pitch by mass; music: a lazy jazz-trio loop.
- Engine: multi-particle collisions in `SimKernel` (circle–circle, impulse), deterministic. GDScript fine up to ~50 bodies. Builds the base for thermo.

### Chapter 9 — "Bob Gets Hot" (thermodynamics) → Warm Bob → first part built

Built: thermo_01 Jitterbugs (hot gas lifts Bob), thermo_02 Pressure Lift
(piston), thermo_03 It Spreads (heat flow melts far ice), thermo_04 Just
Right (cool to a temperature window) with `ThermoModule`: one temperature
per zone, analytic, no particle simulation (the particles are only drawn).
Part 2 built 2026-12-18: thermo_05 Can't Unmix (GasModule, two real gases
mix and never sort back), thermo_06 Tiny Engine (ThermoModule ratchet: heat,
cool, one notch per cycle) and thermo_07 Maxwell's Bob (sorting gate: Bob
lets fast ones right and slow ones left, juice pays for every second).

**Core mechanic.** Temperature is jiggle: crowds of tiny particles. Bob
heats or cools an area (new verb) to open valves, stir mixtures, run a tiny
engine.

| Level | Aha |
|---|---|
| thermo_01 Jitterbugs | Hot particles move fast, cold ones crawl; Bob gets jostled through a hot zone |
| thermo_02 Pressure Door | More hot particles push a piston harder: heat a box to lift the flag platform |
| thermo_03 It Spreads | Heat flows from hot to cold on its own (diffusion); wait or block it |
| thermo_04 Can't Unmix ★ | Bob mixes red and blue (colour from ch6!) easily; unmixing never happens by waiting. Entropy |
| thermo_05 Tiny Engine | Heat, expand, cool, contract: a cycle that lifts Bob step by step |
| thermo_06 Maxwell's Bob | Bob runs a gate sorting fast from slow; it works but Bob gets exhausted (cost of information, gently) |

- Hidden math: averages and distributions (probability seed), ratios.
- Sound: crackle density follows temperature; music: low drone that warms up (filter opens) with temperature.
- Engine: 100–300 particles with a spatial hash in GDScript, or an analytic diffusion grid drawn as a texture. **Risk:** GDScript on low-end phones; budget 200 particles at 60 Hz and measure on the web build first. The slim engine has no `noise` module; heat shimmer comes from a small shader or own value noise.

### Chapter 10 — "Bob Gets a Size" (rotation) → Spinning Bob

**Core mechanic.** Bob stops being a point: he gets a radius, rolls and
spins. Angular momentum: tuck in to spin faster.

| Level | Aha |
|---|---|
| spin_01 Bob Has a Size | Rolling down a ramp is slower than sliding (energy goes into spin) |
| spin_02 Pirouette ★ | Tuck in (new verb) and spin faster; spread out to slow down and land on a narrow flag |
| spin_03 Wheel of Doors | A heavy wheel turns only with force at a lever arm far from the axle (torque) |
| _built 2026-12-17:_ spin_01-03 (RotationModule, chapter `ch_rotation`, Spinning Bob). spin_01 is a flat runway, ice then grip, then a pit: the engine has no slopes, so the ramp became "grip is slower than ice". | |
| spin_04 Gyro Balance | A spinning top does not fall over; ride it across spikes |
| spin_05 Yo-Yo | A string unwinding converts falling into spinning |
| spin_06 Curve Ball | Spin plus flow (ch4 currents) curves Bob's path |

- Hidden math: radians and angles, cross product as "turning push".
- Engine: rigid-disc dynamics in GDScript; drawing a rotating stripe. No rebuild. Pairs well as the bridge into 3D (gyroscopes).

### Chapter 11 — "Another Direction" (3D) → Deep Bob — needs `?engine=3d`

> Superseded in detail by [`3d-entry.md`](3d-entry.md) (2026-12-17): position,
> one-stick camera control, 4 levels and the build steps.

**Core mechanic.** Same push, a third axis. Short, orbit-heavy chapter that
reuses ch4 ideas in 3D (inclined orbits, a well you can pass *over*).

| Level | Aha |
|---|---|
| deep_01 Over, Not Around | A wall that was impassable in 2D: in 3D you go over it |
| deep_02 Tilted Orbit | Orbits live in a plane, but the plane can tilt |
| deep_03 Shadows Lie | Bob's 2D shadow on the floor shows a path that looks blocked; in 3D it is clear (projection) |
| deep_04 Corkscrew ★ | Flow field + gravity make a helix to the flag |
| deep_05 Three Moons | Superposition in 3D: find the null point in space |
| deep_06 Gyroscope | Spin from ch9 keeps an axis fixed in space |

- Hidden math: vectors in 3D, projections (linear algebra).
- Engine: the chapter loads `/game/bob?engine=3d` (separate wasm, +0.5 MB brotli over the 2D engine, downloaded only when a player reaches ch11; progress is in IndexedDB and carries over). The transition is a page reload: reuse the Bob loading screen with a chapter-specific line ("Bob is unpacking a third direction…"). Own sim stays (no Godot physics needed). Camera: fixed orbit camera with one-finger drag; no free-look on phones.
- **Risks:** 3D readability on phones (depth cues: shadows, ground grid, Bob's drop line); a second engine to keep building in CI; and the reload is the only moment the game re-downloads ~3.5 MB.

### Later chapters (sketches, 6 levels each)

**Ch12 "Opposites Attract" (EM) → Charged Bob.** Verb: flip charge.
Levels: charged pucks repel; flip to be pulled; field lines between plates
(ch4 callback); a moving charge curves in a magnetic field (circle); speed
selector (only one speed passes); a coil that makes current when Bob falls
through (induction door). Math: sign arithmetic, cross product. Engine:
point charges = wells with sign; magnetic force term in the kernel.
Colour: red/blue charge tint (needs ch6).

**Ch13 "Prism Bob" (wave optics).** Lens on a 5-stop rail (focus), corner
reflector, standing waves on a string at fixed drive (goal = node), double slit with light; thin-film
rainbows (phase shift verb); diffraction grating sorts colours; polarisers
as gates; interference-colour lock. Reuses WaveModule + OpticsModule; the
interference pattern is a shader over the analytic intensity.

**Ch14 "Speed Limit" (relativity-lite) → Swift Bob.** Light speed as a
hard cap you approach but never reach; moving clocks tick slow (a door
timer that is shorter for Bob); Doppler colour (blue ahead/red behind)
identifies which receiver is moving; length contraction lets Bob fit
through a gap only at high speed; "simultaneous" flashes disagree. Math:
ratios, square roots, γ as Bob's "squish factor". Keep it playful and
honest: no twin paradox lectures.

> **Built 2026-12-18** as chapter 16 `ch_speed` (after rotation), levels
> rel_01-07 (module `relativity`, docs/levels.md "Relativity keys"): Speed
> Limit, Slow Clocks, Carry the Ice, Squished, Doppler, Spacetime, Not at
> the Same Time. Form Swift Bob. Doppler became a colour door (the lamp must
> look blue) instead of "find the moving lamp"; the muon lump, wall-vs-Bob
> timer and "Younger Bob" trophy are still open.

> **Update 2026-12-18 (Tom): time dilation is a core mechanic, not one level.**
> From "Speed Limit" on Bob carries his own clock next to the world clock
> (HUD), with a small in-game light speed (c = 8 m/s) so the effect is big.
> The par star then counts Bob's own time (fast runs are rewarded twice), and
> puzzles use things that age with Bob: ice that melts on his clock, a
> half-life lump that only reaches the detector when fast (muons), a carried
> timer vs a wall timer. Replays in later chapters show both clocks; trophy
> "Younger Bob". Design sheet: project files bob-next-chapters/.

> **Update 2026-12-17 (Tom): relativity and 4D come back later.** The speed
> limit idea above is not a one-off chapter: from "Speed Limit" on, relativity
> is picked up again in later levels (clock-tick doors, Doppler colour,
> "which frame is still?" in ch16, fast particles in the particle chapter).
> The big step is a **spacetime view** (4D = x, y, z and time): a Minkowski
> diagram where Bob's path is a line, light is the 45 degree line he can never
> cross, and "now" is a slice. Plan: ch14 introduces it in 1+1 dimensions (a
> time axis next to the 1D track, like the ch1 line), a later chapter goes 2+1
> (with the 3D engine's camera: time as the vertical axis, Bob's world line a
> helix or a straight ray). Levels: meet a friend on the light cone; the door
> that is open "at the same time" for one observer only; a twin who takes the
> shorter path through time. Hidden math: vectors with 4 components, the
> invariant interval, hyperbolas.

**Ch12b "Smash!" (particle physics) -> Smasher Bob.** Tom (2026-12-17): particle
physics before or after radioactivity. **Recommended: right after it** (after
rad_03): radioactivity gives the decay and the conservation of charge, and
the magnet chapter gives the curvature, so a bubble chamber is the natural
next step. Core mechanic: Bob watches tracks in a bubble chamber (a ch6
magnet field over a dark box): the curl direction tells the charge, the
radius tells momentum over charge. Levels (6): track_01 Which Way It Curls
(sign of charge, read two tracks), track_02 Heavy and Light (same push, bigger
radius = more momentum), track_03 Missing Track (a neutral particle leaves no
line: find where it must have gone from the V where it decays), track_04
Pair Production (a photon becomes a + and a - curling apart), track_05
Annihilation (+ meets -, two flashes go out back to back: momentum), track_06
Collider (two beams, what comes out must add up: conservation as a puzzle).
Verb: place a detector plate / choose the field strength. Reuses
EMModule (magnetic circle, exact rotation) and NuclearModule (decay), plus
a new TrackView drawing fading curved trails; no new physics engine. Hidden
math: radius = m v / (q B) as a ratio, adding vectors that sum to zero.

> **Built 2026-12-18** as chapter 9 `ch_smash` (after radioactivity), levels
> `track_01`–`track_06` as in the design sheet (project files
> `bob-next-chapters/smash-teilchenphysik.png`). Verb as drawn on the sheet,
> not "detector plate": a launcher with stops (speeds or angles; left/right
> picks, holding down fires), plus the flip ability in track_01 and a timed
> push in track_05. Physics in `sim/modules/smash_layer.gd` (run by EMModule:
> launcher, vertices, converters, antis, catchers), view `scenes/smash_view.gd`
> (bubble tracks), intro `scenes/story_smash.gd`, track `ch_smash.ogg`.
> `tests/test_smash.gd`: exactly one winning stop per launcher level, charge
> and momentum conserved, flashes back to back. "Smasher Bob" form still open.
Ability candidate: "Annihilate" (Bob meets his antiparticle and flashes).

**Ch15 "Probably Bob" (quantum) → Quantum Bob.** Bob spreads out (verb:
spread / look). Tunneling through a thin wall with a probability shown as
glow; double slit with Bob himself; looking collapses him into one place
(use it to stop on a flag); energy levels in a box (only some bounce
heights allowed, ch3 callback); entanglement pair: two ghost Bobs where
looking at one fixes the other. Determinism: randomness from a seeded RNG
so solutions still replay; levels must be winnable with high probability,
not luck (≥ 90 % with the stored seed sweep). Math: probability, complex
phase as colour (ch6/12 hue).

**Ch16 "Bob Rewrites the Rules" (theoretical) → Theoretical Bob.**
Verb: edit one rule per level (flip gravity, mirror the world, change
frame). Noether: a level that is the same when shifted conserves momentum,
Bob proves it by finding the one level that is not; frame shifting turns a
moving maze into a still one; symmetry key: rotate the world so a
forbidden path becomes allowed. This is also where the **Lab** (§4) gets
its last tools.

**Solid state and fluids** fit as optional side chapters (fluids: buoyancy,
pressure, vortices on the existing flow fields; solid state: lattices as
level geometry, band gaps as forbidden heights). Lower priority than the
above because they reuse less of what already exists.

## 4. Meta-progression

All of it works without a server: progress, stars and unlocks live in
`user://progress.json` (IndexedDB on the web). That keeps the Pi out of the
hot path (see the scalability note in the project thread).

1. **Stars (mastery).** Three per level: ✓ win, ⛽ fuel under a par, ✨ a
   level-specific style goal (e.g. "no wall touches"). No time star: it
   punishes levels where waiting is the solution (orbits, pendulums) and
   laggy phones. Fuel par = 1.25 × the solver's best, kept only if ≥ 30 % of
   near-miss variants still earn it. Stars stay hidden until a chapter is
   finished once, so first-time players move on instead of grinding. No
   star is ever required to progress.
2. **Bob's notebook (collectibles).** One hidden "curiosity" per level
   (a floating doodle off the main path). Opening it shows a one-line fact
   in Bob's voice and fills a page of the notebook. The notebook doubles
   as the concept map: `concept_graph.json` rendered as Bob's scribbles,
   nodes lighting up as they are unlocked. This is where the hidden math
   becomes visible, without being school content.
3. **Achievements (small, funny).** "Moon of Shame" (orbit 10 times without
   winning), "Pacifist" (win mech_07 touching nothing), "Perpetual Motion
   Denied" (pump 50 bounces), "It's Not a Bug" (find a bounce shortcut we
   left in on purpose). ~3 per chapter, local only.
4. **Challenge remixes.** After a chapter, a "Hard Remix" of 3 of its
   levels: half fuel, a moving goal, or a hazard added. Data-only: a
   `remix` block in the level JSON patches the world.
5. **Lab (sandbox).** Unlocked after ch4: an empty arena with the objects
   Bob has met (walls, pads, wells, flows; later mirrors, springs). Place,
   play, share as a **URL hash** (level JSON, deflated, base64url, typically
   < 1 KB) so sharing needs no server and no account. A shared level opens
   in "try this" mode.
6. **Daily puzzle.** A level generated from the date as seed (same for
   everyone), checked solvable by the same random-search solver before it
   is shown (generate a few candidates in the browser, show the first that
   solves within a budget, e.g. 300 ms). Streak count stored locally. A
   global leaderboard would need a server and is deliberately left out.
7. **Ghost replays.** The sim is deterministic, so a run is just its input
   trace (a few hundred bytes). Show your best run as a ghost Bob, and let
   the stored `solution` play as a "watch Bob figure it out" hint after
   three fails. The hint ghost is cheap (S) and rescues stuck players in
   every chapter, including 1–4, so it is priority 2 on the roadmap.

## 5. Roadmap (prioritised)

Effort in Claude threads (one thread ≈ the size of the ch3+ch4 thread:
8 levels + intros + music + tests ≈ "M"). S < 1 thread, M ≈ 2–3, L ≥ 4.

| Prio | Item | Effort | Value | Main risk |
|---|---|---|---|---|
| 1 | Apply open game-designer feedback on ch1–4 (mech_07 before mech_06, fewer spikes in mech_08, show the energy budget in mech_09/10, no time limit in mech_01/02, field_01 without hazard) | S | High: first impression | none |
| 2 | "Watch Bob figure it out" hint ghost after 3 fails (replays the stored solution) | S | High: nobody gets stuck | none, data exists |
| 3 | **Ch5 Bob Wobbles** (oscillations) + wave module + cups — done | M | High: next trunk step | timing windows on laggy phones |
| 4 | **Ch6 Making Waves** + Wave Bob form — done; next **Ch7 Bob Sees the Light** + OpticsModule + sockets + colour | M + M–L | Very high | rope support feel; aiming on touch |
| 5 | Stars (hidden until a chapter is done) + notebook/concept map | S–M | High retention for low cost | fair par values (use solver) |
| 6 | Ch8 Bob Isn't Alone (multi-body) — done | M | Medium-high; unlocks thermo | collision determinism |
| 7 | Lab with URL sharing | M | High (replayability, zero server cost) | placing objects on a phone |
| 8 | Ch10 rotation → Ch11 3D (engine=3d) | L | High wow, high cost | 3D readability, second engine in CI, reload |
| 9 | Ch9 thermo — first 4 levels done (entropy/engine/Maxwell open) | M | Medium | GDScript particle performance on phones |
| 10 | Daily puzzle, remixes, achievements | S each | Medium | generator quality |
| 11 | Ch12 EM, Ch13 wave optics, Ch14 relativity, Ch15 quantum, Ch16 theoretical | M each | Story payoff | scope creep; keep each to 6 levels |

**Guard rails for every item** (from the toolchain's `game-content` and
`web-perf` skills): one new concept per level, a stored solution and a
"doing nothing loses" test, a near-miss sweep for phone tolerance, no first
load regression (size-budget tests), music only after the first tap,
no engine rebuild unless the chapter truly needs it (only ch11, 3D, does).

## 6. Game-designer review (folded in)

One review pass by the `game-designer` agent (tombo92/ai-toolchain) on the
first draft found 8 MUST and 9 SHOULD issues; all are applied above:

- No tap and no second button exist (floating stick only): wave_01 wins by
  a timed push, Shine became lamp sockets, the old waves chapter's tuning dial and the Snell
  slider were dropped.
- Levels that did not need the player (wave_04 "any size", light_04 corner
  reflector) or taught the wrong idea (surfing a wave) were redesigned or
  moved.
- Movable optics on detents and rails instead of free rotation; 15° beam
  snap; receivers with glyphs; colour only from the prism on.
- 6 levels per chapter instead of 8–9; no time star; stars hidden on the
  first run; timing from sim ticks, not music.
- Verdict: light before waves. Tom chose the spec order instead (oscillations, waves, light), and oscillations became their own chapter.
