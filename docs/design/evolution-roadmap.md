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

## TL;DR — build these two next

| # | Chapter | Why now | Effort | New engine features |
|---|---|---|---|---|
| 5 | **"Bob Sees the Light"** — ray optics, the world gains colour → *Luminous Bob* | The spec's key visual moment (§5 optics rule) after 16 monochrome levels; the biggest "wow" we can deliver without 3D; a fresh verb (aiming a beam) instead of more pushing; rays are cheap 2D math and physically need no waves | M–L (3–4 threads) | none for rays; one canvas_item shader for colour grading (core, already in the slim engine) |
| 6 | **"Bob Wobbles"** — oscillations and waves → *Wave Bob* | Next trunk step of the spec ladder; placed right before wave optics (Prism Bob), where interference pays off; WaveModule is pure GDScript + line drawing | M (2–3 threads) | none (canvas drawing, GDScript) |

The game-designer review recommended light *before* waves (the spec ladder
has Wave Bob first). Light first needs one data change: split the concept
graph edge `waves → optics` into `fields → rays` and `waves + rays →
wave_optics`. If Tom prefers the spec order, both chapters work swapped.

Both keep the first load where it is: data + GDScript + synthesised sfx +
lazily loaded music (~150 KB each, after the first tap). Neither needs an
engine rebuild. Each is **6 levels** (chapters 1–4 have 4; 8–9 would be a
pacing jump). Momentum/collisions ("Bob Isn't Alone") is the best third
pick because it builds the multi-body code that thermodynamics needs later.

## 1. Where Bob is today

| Chapter | Domain | Levels | Bob after it |
|---|---|---|---|
| 1 Life on a Line | 1D motion | mech_01–04 | Moving Bob |
| 2 Up Is a Thing | 2D, gravity | mech_05–08 | Force-aware Bob |
| 3 Bob Keeps a Budget | energy, work | mech_09–12 | Energy-aware Bob |
| 4 Pulled From Everywhere | fields, wells, orbits | field_01–04 | Field-interacting Bob |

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
      Luminous Bob ──► Wave Bob     Social Bob ──► Warm Bob      Spinning Bob
      (ch5, colour)    (ch6)        (momentum)     (thermo)      (rotation, gets a size)
             │            │                          │                 │
             └─────► Prism Bob (wave optics) ◄── Charged Bob (EM)      ▼
                          │                                      Deep Bob (3D, ?engine=3d)
                          ▼                                            │
                     Quantum Bob                                       ▼
                          │                                   Swift Bob (relativity-lite)
                          ▼
                     Theoretical Bob (symmetry, rule editing)
```

| Form | Earned by | Look (ink and moonlight → colour after ch6) | New verb / ability | Voice shift |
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
moves in front of Wave Bob (see TL;DR). Branches can be
reordered freely; the recommended order is in §5.

## 3. Chapter designs

Each chapter: core mechanic, Bob's change, levels with the intended aha,
hidden math ability (§7), difficulty curve, intro beats, sound, engine needs.
Level ids follow the existing pattern (`<domain>_NN`). Levels marked ★ are
the chapter's "signature" level (the one we screenshot).

### Chapter 5 — "Bob Sees the Light" (ray optics) → Luminous Bob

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

### Chapter 6 — "Bob Wobbles" (oscillations and waves) → Wave Bob

**Core mechanic.** Springs, pendulums and ropes that oscillate on their
own. Bob's push is deliberately weak; he wins by *timing*. To keep one
stick unambiguous, Bob rides oscillators in a **cup**: sideways pushes pump
the swing, and only a push ≥ 0.8 along the cup's opening, held 0.15 s,
throws him out.

**Timing rules.** Every timing window ≥ 0.4 s (measured with the near-miss
sweep from the `game-content` skill). Beats come from a sim-driven synth
tick (0 KB, always in phase); music only sets the mood, because web audio
latency (50–200 ms) and lazy loading would break any sync. Deadly zones use
the time-averaged amplitude envelope, never the instantaneous ripple, and
are drawn as a static tint when `prefers-reduced-motion` is on.

**New world objects.** `springs` (anchor, rest length, k), `pendulums`,
`cups` (attach Bob to either), `strings` (1D wave medium drawn as a line),
`sources` (frequency, amplitude, phase).

| Level | Setup | Aha |
|---|---|---|
| wave_01 Boing, Forever | Bob in a cup on a spring under a ledge | The motion repeats on its own. Throw out (push ≥ 0.5 upwards) while the cup is in its top 20 % of travel: a ≥ 0.4 s window with a ~2 s period |
| wave_02 Swing Set | Bob in a pendulum cup, flag high to the side; a tick on each swing | Small pushes in time beat one big push (resonance) |
| wave_03 Same Swing, Any Size ★ | Bob picks how wide to swing his pendulum; a clock pendulum next to it keeps time; a bridge appears for 0.5 s at each clock beat | The period does not depend on the swing size (small angles): Bob sees his arrivals stay in step, then crosses |
| wave_04 Rope Lift | A long string; a source sends pulses; Bob stands on the rope under a ledge 4 units up (25 % of the short side) | A wave moves along; the rope only goes up and down. The pulse lifts Bob straight up onto the ledge |
| wave_05 Two Bumps Meet | Two sources send pulses towards each other over a spike pit; pulses ≥ 2× pit width; the pit kills only above 30 % amplitude | Crest meets trough and the rope goes flat; cross in that moment (window ≥ 0.35 s) |
| wave_06 Quiet Spot | 2D: two circular sources fill the arena; deadly where the averaged amplitude is high; the calm band ≥ 1.5 units wide; the goal is a node, 1.5 units, max_speed 0.5 | Interference: a calm line exists, Bob follows it. Unlocks Wave Bob |

Damping ("pushing off-beat takes energy out") is left out: it mirrors
mech_12. Standing waves on a tuned string go to Prism Bob, without a dial.

- **Hidden math:** functions (sin as "the shape of a wobble"), period and frequency as arithmetic, phase as an angle. One win card shows `x(t) = A·sin(ωt)` as Bob's smug note.
- **Difficulty curve:** 01–02 forgiving, 03 the signature insight, 04–05 one rope each, 06 the 2D finale. Time limits only from 05 on.
- **Intro beats (deadpan):**
  1. "Bob lands on something springy. It springs back. Then it does it again. And again."
  2. "Nothing is pushing. It just… keeps going. Bob finds this deeply suspicious."
  3. "Bob pushes at the right moment and it goes higher. At the wrong moment, it sulks."
  4. "Bob shakes one end of a rope. The shake leaves. The rope stays. Where did it go?"
  5. "Bob decides he would also like to be a wobble. He practises."
- **Sound/music:** the spring/pendulum hum pitch follows its frequency (Sfx synth). Music: a 3/4 waltz loop, marimba-ish, ~100 bpm, mood only.
- **Engine needs:** `WaveModule` (GDScript): spring/pendulum forces, cups as constraints, a 1D string as an analytic sum of travelling pulses, 2D ripples as an analytic sum of radial sines with a precomputed envelope for drawing and hazards. `draw_polyline` with a few hundred points. No rebuild; analytic waves keep the sim deterministic for solution replay.
- **Risks:** timing levels feel like rhythm games on laggy phones (windows ≥ 0.4 s, sim-driven ticks).

### Chapter 7 — "Bob Isn't Alone" (momentum and collisions) → Social Bob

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

### Chapter 8 — "Bob Gets Hot" (thermodynamics) → Warm Bob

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

### Chapter 9 — "Bob Gets a Size" (rotation) → Spinning Bob

**Core mechanic.** Bob stops being a point: he gets a radius, rolls and
spins. Angular momentum: tuck in to spin faster.

| Level | Aha |
|---|---|
| spin_01 Bob Has a Size | Rolling down a ramp is slower than sliding (energy goes into spin) |
| spin_02 Pirouette ★ | Tuck in (new verb) and spin faster; spread out to slow down and land on a narrow flag |
| spin_03 Wheel of Doors | A heavy wheel turns only with force at a lever arm far from the axle (torque) |
| spin_04 Gyro Balance | A spinning top does not fall over; ride it across spikes |
| spin_05 Yo-Yo | A string unwinding converts falling into spinning |
| spin_06 Curve Ball | Spin plus flow (ch4 currents) curves Bob's path |

- Hidden math: radians and angles, cross product as "turning push".
- Engine: rigid-disc dynamics in GDScript; drawing a rotating stripe. No rebuild. Pairs well as the bridge into 3D (gyroscopes).

### Chapter 10 — "Another Direction" (3D) → Deep Bob — needs `?engine=3d`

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
- Engine: the chapter loads `/game/bob?engine=3d` (separate wasm, +0.5 MB brotli over the 2D engine, downloaded only when a player reaches ch10; progress is in IndexedDB and carries over). The transition is a page reload: reuse the Bob loading screen with a chapter-specific line ("Bob is unpacking a third direction…"). Own sim stays (no Godot physics needed). Camera: fixed orbit camera with one-finger drag; no free-look on phones.
- **Risks:** 3D readability on phones (depth cues: shadows, ground grid, Bob's drop line); a second engine to keep building in CI; and the reload is the only moment the game re-downloads ~3.5 MB.

### Later chapters (sketches, 6 levels each)

**Ch11 "Opposites Attract" (EM) → Charged Bob.** Verb: flip charge.
Levels: charged pucks repel; flip to be pulled; field lines between plates
(ch4 callback); a moving charge curves in a magnetic field (circle); speed
selector (only one speed passes); a coil that makes current when Bob falls
through (induction door). Math: sign arithmetic, cross product. Engine:
point charges = wells with sign; magnetic force term in the kernel.
Colour: red/blue charge tint (needs ch6).

**Ch12 "Prism Bob" (wave optics).** Lens on a 5-stop rail (focus), corner
reflector, standing waves on a string at fixed drive (goal = node), double slit with light; thin-film
rainbows (phase shift verb); diffraction grating sorts colours; polarisers
as gates; interference-colour lock. Reuses WaveModule + OpticsModule; the
interference pattern is a shader over the analytic intensity.

**Ch13 "Speed Limit" (relativity-lite) → Swift Bob.** Light speed as a
hard cap you approach but never reach; moving clocks tick slow (a door
timer that is shorter for Bob); Doppler colour (blue ahead/red behind)
identifies which receiver is moving; length contraction lets Bob fit
through a gap only at high speed; "simultaneous" flashes disagree. Math:
ratios, square roots, γ as Bob's "squish factor". Keep it playful and
honest: no twin paradox lectures.

**Ch14 "Probably Bob" (quantum) → Quantum Bob.** Bob spreads out (verb:
spread / look). Tunneling through a thin wall with a probability shown as
glow; double slit with Bob himself; looking collapses him into one place
(use it to stop on a flag); energy levels in a box (only some bounce
heights allowed, ch3 callback); entanglement pair: two ghost Bobs where
looking at one fixes the other. Determinism: randomness from a seeded RNG
so solutions still replay; levels must be winnable with high probability,
not luck (≥ 90 % with the stored seed sweep). Math: probability, complex
phase as colour (ch6/12 hue).

**Ch15 "Bob Rewrites the Rules" (theoretical) → Theoretical Bob.**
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
| 3 | **Ch5 Bob Sees the Light** + OpticsModule + sockets + colour system | M–L | Very high: the signature visual moment | aiming on touch; goal/danger readability |
| 4 | **Ch6 Bob Wobbles** + WaveModule + cups + Wave Bob form | M | High: next trunk step | timing windows on laggy phones |
| 5 | Stars (hidden until a chapter is done) + notebook/concept map | S–M | High retention for low cost | fair par values (use solver) |
| 6 | Ch7 Bob Isn't Alone (multi-body) | M | Medium-high; unlocks thermo | collision determinism |
| 7 | Lab with URL sharing | M | High (replayability, zero server cost) | placing objects on a phone |
| 8 | Ch9 rotation → Ch10 3D (engine=3d) | L | High wow, high cost | 3D readability, second engine in CI, reload |
| 9 | Ch8 thermo | M | Medium | GDScript particle performance on phones |
| 10 | Daily puzzle, remixes, achievements | S each | Medium | generator quality |
| 11 | Ch11 EM, Ch12 wave optics, Ch13 relativity, Ch14 quantum, Ch15 theoretical | M each | Story payoff | scope creep; keep each to 6 levels |
| 12 | **Difficulty tiers**: every level continues for upper school, then university, with more mathematics up to solving equations (plan: [`difficulty-tiers.md`](difficulty-tiers.md)) | M–L | High: Tom's ask, the game grows with the player | one-stick input for number answers; tier 2 timing on phones |

**Guard rails for every item** (from the toolchain's `game-content` and
`web-perf` skills): one new concept per level, a stored solution and a
"doing nothing loses" test, a near-miss sweep for phone tolerance, no first
load regression (size-budget tests), music only after the first tap,
no engine rebuild unless the chapter truly needs it (only ch10 does).

## 6. Game-designer review (folded in)

One review pass by the `game-designer` agent (tombo92/ai-toolchain) on the
first draft found 8 MUST and 9 SHOULD issues; all are applied above:

- No tap and no second button exist (floating stick only): wave_01 wins by
  a timed push, Shine became lamp sockets, Ch5's tuning dial and Snell
  slider were dropped.
- Levels that did not need the player (wave_04 "any size", light_04 corner
  reflector) or taught the wrong idea (surfing a wave) were redesigned or
  moved.
- Movable optics on detents and rails instead of free rotation; 15° beam
  snap; receivers with glyphs; colour only from the prism on.
- 6 levels per chapter instead of 8–9; no time star; stars hidden on the
  first run; timing from sim ticks, not music.
- Verdict: light before waves (adopted, with the spec order as fallback).
