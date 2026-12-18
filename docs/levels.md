# Level format

Levels are JSON files in `godot/levels/`, played in the order listed in
`godot/levels/index.json`. Units are metres, seconds, kilograms; y points
up. Rectangles are `[x, y, width, height]` with `(x, y)` the bottom-left
corner.

```jsonc
{
  // Spec §11 metadata
  "id": "mech_02",                       // unique
  "domain": "mechanics",
  "title": "Brakes Are Just Backwards Pushes",
  "objectives": ["stop Bob inside the green zone"],
  "concepts": ["velocity", "acceleration"],
  "math_unlock": ["direction"],          // added to progress on a win
  "physics_unlock": ["acceleration"],    // drives Bob's evolution

  // Engine
  "dimensions": 1,                       // 1 = x axis only, 2 = plane
  "modules": ["mechanics"],              // rule stack; mechanics is always the base
  "story": {
    "intro": ["line", "line"],           // Bob's opening lines, one bubble each
    "hint": "shown after two failed tries",
    "win": "shown on the win card",
    "fail_hazard": "optional, on touching spikes",
    "fail_time": "optional, on running out of time"
  },
  "rules": {
    "push_force": 4,                     // newtons at full push
    "fuel": 0.6,                         // seconds of full push; -1 or absent = unlimited
    "par_time": 10                       // clock star under this (old name time_limit); never a fail.
                                         // A challenge: max(1.4x solution, solution + 3 s), or 1.2x a
                                         // tester's best time (Tom, 2026-12-18)
  },
  "world": {
    "bounds": [0, -1, 30, 2],            // solid edges
    "bounds_restitution": 0.5,
    "gravity": [0, -3],                  // N/kg, everywhere
    "bob": { "position": [3, 0], "velocity": [0, 0], "mass": 1 },
    "walls":       [{ "rect": [11, 0, 1, 5], "restitution": 0.3 }],
    // A thin hazard on the world's edge points away from it; a thin one
    // standing free points towards the side Bob starts on.
    "hazards":     [{ "rect": [10, 13, 8, 1] }],
    "force_zones": [{ "rect": [10, 0, 4, 16], "field": [0, 4.5], "label": "updraft" }],
    // Radial pull towards a point, strength / r² (N/kg), capped inside `core`.
    // deadly: touching the core counts as a hazard. Walls with
    // restitution >= 0.9 are drawn (and sound) as springy bounce pads.
    "wells":       [{ "center": [14, 8], "strength": 40, "core": 1.4, "deadly": true, "label": "tiny moon" }],
    "goal": { "rect": [20, -1, 3, 2], "max_speed": 0.6 },  // max_speed optional: "stop here"

    // Oscillations: needs "domain": "wave" and "modules": ["mechanics", "wave"].
    // Bob starts in cup `bob.cup` (index; bob.position should match the cup).
    // Sideways pushes pump or brake the cup; a push that is mostly up
    // (y >= 0.45, a diagonal counts) held 0.15 s hops Bob out with `launch`
    // m/s upwards (unless "hop": false). The spring is linear; the pendulum
    // is a real one (sin theta): small swings keep the period, wide ones lag
    // a little, and pumped hard it loops over the top with Bob holding on.
    "cups": [
      { "type": "spring", "anchor": [10, 3], "base": [1, 3], "axis": [1, 0],
        "amplitude": 4.5, "period": 4, "phase": -90, "launch": 8, "damping": 0 },
      { "type": "pendulum", "pivot": [9, 10], "length": 4, "angle": 0,
        "angular_velocity": 15, "launch": 2 }        // degrees, degrees/s; g = |gravity|
    ],
    "clocks": [{ "pivot": [3.5, 10], "length": 4, "amplitude": 8, "phase": 0 }],  // tick only
    "gates":  [{ "rect": [13.6, 3, 0.6, 11], "period": 5.13, "open_at": 0.9, "open_for": 1.0 }],

    // Waves (chapter 6). A rope Bob stands on: height = y + travelling pulses
    // (Gaussian, emitted every `every` s from one end) + an optional standing
    // wave with a node at `node`. It only ever lifts Bob, never carries him.
    "ropes": [{ "x0": 1, "x1": 16, "y": 2,
      "pulses": [{ "from": "left", "amplitude": 4.6, "width": 3, "speed": 2.2, "every": 7, "first": 0.5 }],
      "standing": { "amplitude": 1.3, "wavelength": 6, "period": 3.2, "phase": 0, "node": 2 } }],
    // A pond with two coherent sources; deadly where the time-averaged
    // intensity cos^2(pi * path difference / wavelength) is above deadly_above.
    "ponds": [{ "rect": [0, 0, 24, 14], "sources": [[10, 1], [14, 1]], "wavelength": 2.6,
      "deadly_above": 0.6, "speed": 2.0 }],

    // Light (chapter 7): needs "domain": "optics" and "modules": ["mechanics", "optics"].
    // "dark" (0..1) dims everything but Bob, lamps, awake receivers, the goal and beams.
    "dark": 0.6,
    // A lamp. Rolling into it seats Bob (bob.socket starts him there) and lights it.
    // The stick aims (15° steps, only into the half circle around "facing"),
    // pulling back against "facing" for 0.3 s hops him out with "launch" m/s.
    // The beam stays where it was aimed. "white": true shines all colours.
    "sockets": [{ "position": [4, 1.15], "facing": [0, 1], "aim": 90, "launch": 3, "white": false }],
    // Two-sided flat mirror; with a pedestal, each bump turns it one detent
    // (`step` degrees, clockwise when bumped from the left) over `steps` detents.
    "mirrors": [{ "center": [16.6, 4], "length": 2.2, "angle": 95.5, "step": 7.5, "steps": 6,
      "detent": 0, "pedestal": [16, 1, 1.2, 1.6] }],
    // Glass polygon (any winding): refraction and total internal reflection.
    // dispersion > 0 splits white light into red/green/blue (n - d, n, n + d).
    "glass": [{ "points": [[8, 4], [12, 4], [10, 7.46]], "n": 1.5, "dispersion": 0.12, "label": "prism" }],
    // Sleeping lamps; "colour" "" = any light, else red/green/blue (white light holds all).
    // Glyph (circle, triangle, square) is drawn too, for colour-blind players.
    "receivers": [{ "position": [19, 8.15], "radius": 0.55, "colour": "red", "glyph": "triangle" }],
    // Open (doors) or solid (bridges) while every receiver in `needs` is awake.
    "doors": [{ "rect": [20, 1, 0.6, 5], "needs": [0] }],
    "bridges": [{ "rect": [8, 1.6, 6, 0.4], "needs": [0] }],

    // Chapter 8 (module "momentum"). Round bodies Bob can hit; collisions
    // conserve momentum. restitution 1 = elastic (default); sticky pucks
    // catch Bob and move on with him as one body. face: Rob's sleepy face.
    // A puck of mass >= 2.5 is drawn as a rock. Pucks ignore spikes.
    "pucks": [{ "position": [11, 6.5], "velocity": [0, 0], "mass": 4, "radius": 0.9,
      "restitution": 1, "sticky": false, "label": "rock", "face": false }],
    // Pressure plates latch down when a puck (not Bob) of at least `mass`
    // slides over them. In a momentum level `doors.needs` lists plates.
    "plates": [{ "rect": [13, 5.3, 2.4, 2.4], "mass": 3, "label": "heavy" }]
    // bob.pebbles / bob.pebble_mass: Bob throws pebbles instead of pushing
    // (set rules.fuel to the pebble count; push_force is unused).

    // Chapter 9 (module "thermo"). Gas zones with a temperature 0..1; hot gas
    // pushes Bob up by lift * T N/kg; leak pulls T towards ambient.
    "zones": [{ "rect": [0, 1, 8, 12], "temp": 0.1, "lift": 9, "leak": 0.04, "ambient": 0.1, "label": "gas" }],
    // Heat flows from hot to cold on its own: rate * (Ta - Tb) per second.
    "flows": [{ "a": 0, "b": 1, "rate": 0.35 }],
    // Stoves Bob sits in: right heats, left cools, pull down hops out.
    // "piston": ride on that piston's lid. bob.heater: start seated.
    "heaters": [{ "position": [3.5, 1.15], "zone": 0, "launch": 3, "piston": -1 }],
    // A lid at rect when T = 0, `rise` metres higher at T = 1 (solid).
    "pistons": [{ "zone": 0, "rect": [4, 0.5, 4, 0.5], "rise": 6.5 }],
    // Solid until its zone reaches `melt`, then gone for good.
    "ice": [{ "rect": [15.5, 1, 1, 6], "zone": 2, "melt": 0.5 }],
    // A tiny heat engine: a toothed carriage (solid) the piston pushes up.
    // Heating from `cold` to `hot` lifts it one `notch`, the pawl holds it
    // while the gas cools, cooling to `cold` arms the next stroke.
    "ratchets": [{ "piston": 0, "rect": [5.2, 1, 3.8, 1.4], "notch": 1, "notches": 3, "cold": 0.25, "hot": 0.75 }],

    // Chapter 9, part 2 (module "gas"): real particles (ideal gas, seeded).
    // Bob stays outside the box; colour 0 is blue, 1 red.
    "gas": { "rect": [3, 1, 14, 5], "seed": 5, "fill": [{ "rect": [3, 1, 6.85, 5], "n": 70, "colour": 0, "speed": [1.4, 2.2] }] },
    // Inner walls: "fixed", "lift" (gone once its handle is touched) or "gate".
    "gas_walls": [{ "rect": [9.85, 1, 0.3, 5], "kind": "lift" }],
    "handles": [{ "position": [4.2, 6.4], "wall": 0 }],
    // Eyes average what they see (0.6 s) with a little hysteresis:
    // want "pure" (>= 95 % of colour), "mixed" (>= 35 % each), "hot"
    // (mean speed^2 >= level x the start mean).
    "eyes": [{ "rect": [3, 1, 2.2, 5], "want": "pure", "colour": 0 }],
    "gas_doors": [{ "rect": [9, 6, 0.4, 3.6], "needs": [0] }],
    // Bob sits on a gate (bob.seated starts him there): sideways opens it
    // for `cost` juice per second. With "sort" he is Maxwell's demon:
    // right lets fast ones pass left to right, left lets slow ones go left.
    "seat": { "position": [12, 6.15], "gate": 0, "cost": 0.4, "launch": 3, "sort": true },

    // ── Electricity and magnetism (modules: ["mechanics", "em"]) ──
    // bob.charge: -1, 0 or +1 at the start.
    // A charged ball: pushes like charges away, pulls opposite ones in,
    // charge / r^2 (capped inside `core`). Solid.
    "charges": [{ "position": [17, 11], "charge": 900, "core": 0.8, "label": "+" }],
    // Two plates with an even field between them (force per unit charge).
    "capacitors": [{ "rect": [6, 0.8, 12, 9], "field": [0, -6] }],
    // Wool (-1), glass (+1), ground (0): set Bob's charge while he is inside.
    "chargers": [{ "rect": [3, 5, 1.5, 0.6], "charge": -1, "label": "wool" }],
    // Magnetic field out of the screen (b > 0, dots) or into it (b < 0,
    // crosses): turns a moving charge, q v x B. Never changes his speed.
    "magnets": [{ "rect": [12, 0, 10.5, 13], "b": -1 }],
    // A wire loop: lights up for good when a charged Bob goes through at
    // >= 1 m/s; doors list the loops they need.
    "coils": [{ "rect": [3, 1, 1.4, 3], "label": "loop" }],
    "doors": [{ "rect": [16, 1, 0.6, 6], "needs": [0] }],

    // ── Radioactivity (modules: ["mechanics", "nuclear"]) ──
    // A lump of unstable nuclei: N(t) = nuclei * 0.5^(t / half_life); solid
    // until N / nuclei drops below `gone_below`.
    "lumps": [{ "rect": [5, 4.6, 8, 0.4], "nuclei": 64, "half_life": 4, "gone_below": 0.5, "label": "bridge" }],
    // A ray of alpha, beta or gamma, a hazard up to the first sheet that
    // stops it: paper stops alpha, aluminium alpha and beta, lead all three.
    "sources": [{ "position": [12, 4.15], "direction": [0, -1], "kind": "alpha", "length": 4.3 }],
    "sheets": [{ "rect": [10.5, 3.4, 3, 0.3], "material": "paper" }]
  },

  // Abilities (docs/design/abilities.md): "rules": {"abilities": ["brake"]}
  // lets the ability button fire it, once the player has unlocked it. A
  // solution step can fire it: { "ability": true, "push": [0, 0], "duration": 0.1 }.
  // "ability_needed": true says the level cannot be won without it (the
  // briefing says so; tests/test_abilities.gd checks no plan without it
  // wins). "ability_cue": [x, y, w, h] is where the button pulses and Bob
  // says story.ability_cue the first time. story.ability overrides the
  // briefing box's second line. Alpha kick and Pebble go where the stick
  // last pointed (session.aim), so aim, then press.

  // Proof the level can be won; replayed by tests/test_levels.gd
  "solution": [
    { "push": [1, 0], "duration": 0.75 },
    { "push": [0, 0], "duration": 5.3 },
    { "push": [-1, 0], "duration": 0.75 }
  ]
}
```

## Adding a level

1. Write the JSON and add its file name to `levels/index.json`, and add
   its id to a chapter's `levels` in `data/chapters.json` (a new topic
   gets a new chapter with an animated intro; see
   [architecture.md](architecture.md#story-chapters-2-6)).
2. Find a solution: by hand with `tools/try_solution.gd`, for swings with
   `tools/pump_policy.gd` (pump in time, then hop; or `brake`), let
   `tools/autopilot.gd` fly through waypoints and print one, or let
   `tools/search_solution.gd` try random short push plans (best when Bob
   mostly coasts: launches, bounces, orbits). Then check how forgiving
   the level is by replaying a few near-miss variants of the solution
   (`tools/sweep_timing.gd` shifts one segment and prints the winning
   window): at least 0.4 s is about right for a phone. For light levels,
   `tools/aim_sweep.gd` prints which aims wake which receivers at every
   mirror notch: aiming straight at the target should not work where the
   lesson is a bounce or a bend (tests/test_optics.gd checks it).
3. Run the tests. They check the level is valid, winnable with its
   solution, and not won by doing nothing.
4. Keep the spec's key constraint (§13): the level should only introduce a
   concept Bob needs right now to reach the goal.

## Particle keys (chapter "Smash!", module `em`)

Run by `SmashLayer` (`godot/sim/modules/smash_layer.gd`, full list in its
header) inside EMModule, so the magnets bend every charged track.

- `launcher` {position, direction, speeds, angles, stop}: Bob starts held;
  stick left/right picks a stop, holding down 0.3 s fires. With `angles`
  (degrees) the stops are directions at `speeds[0]`.
- `vertices` [{position, radius, charge, split}]: a neutral Bob passing the
  tip of a V decays into `charge` plus a partner of the other sign.
- `converters` [{rect, charge, split}]: lead; light (neutral Bob) becomes a
  pair.
- `antis` [{position, velocity, meet: flash|pair, angle, kick}]: anti-Bob.
  Meeting him ends Bob: two flashes back to back along `angle`, or a + and a
  - that share the incoming momentum (plus/minus `kick` straight up).
- `catchers` [{rect, label}]: gates lit by products. With catchers the level
  is won when all are lit (Bob waits in the goal, or is gone); lost (reason
  `missed`, story key `fail_time`) when every product is gone too early.

## 3D levels (`dimensions: 3`, chapter "Another Direction")

3D levels run on `Sim3D` (`godot/sim3d/sim3d.gd`, the full key list is in
its header) and only on the 3D web engine; the game switches engines by
itself (docs/design/3d-entry.md, steps 3 and 4). Boxes are
`[x, y, z, w, h, d]`, vectors have three numbers, y is up and "away" is -z.

- `rules.mode`: `"body"` (Bob walks for free, hops in the lane view) or
  `"point"` (curled into a charged ball in a launcher: left/right pick a
  speed stop, holding down fires). `rules.par_time` as in 2D.
- `world`: `bounds`, `boxes` [{box}], `bob` {position}, `goal` {box},
  `views` [{name: lane|floor|along|across, lane_z}], `gates` [{center,
  radius, axis, to_view}], `fields` [{box, b}], `pit_below`, `launcher`.
- `solution`: [{stick: [x, y], duration}] (stick, not push).
- Screenshots: `tools/screenshot.gd` works the same; browser:
  `tests/web/play_levels.py deep_01` follows the reload onto the 3D engine.

## Rotation keys (module `rotation`)

- `bob.radius`: Bob's size (default 0.45). `bob.seat`: `"tower:i"` or `"peg:wheel:peg"` to start seated.
- `grips` `[{rect}]`: rough floor, Bob rolls (push gives 2/3 of the speed; ice does not turn him).
- `towers` `[{position, r0, r_min, r_max, omega0, launch}]`: pedestal. Up spreads, down tucks (angular momentum is kept), holding sideways 0.3 s lets go along the stripe.
- `wheels` `[{center, radius, inertia, friction, pegs: [[radius, angle]], turns, door, rise, start_angle}]`: torque = peg radius times push; turns only if it beats `friction`. One-way (clockwise), stops after `turns`.
- Seats cost no juice. Use `par_time`; solution replays must tolerate a 0.4 s window.

## Relativity keys (chapter "Speed Limit", module `relativity`)

Light is slow (`world.light_speed`, default 8 m/s). Pushes change Bob's
proper velocity, so his speed creeps towards c. Bob carries his own clock
(tau); the par star counts tau (`LevelSession.par_clock`). Levels run on a
line (`dimensions: 1`) but set `rules.form: 2` so Bob shows his squish.

- `speed_doors` `{rect, need}`: solid unless Bob moves at `need` c or more.
- `clock_doors` `{rect, open_for, clock}`: open until `open_for` s on
  `"bob"` (his clock) or `"world"`.
- `carried_ice` `{melt}`: melts after `melt` s of Bob's time; story key
  `fail_melted`.
- `barns` `{from, to}`: flash gate; Bob (rest length 2 x `bob.radius`) fits
  only if his contracted length is under `to - from`.
- `colour_doors` `{rect, lamp, sees, need}`: open while the lamp at x =
  `lamp` looks `"blue"` / `"red"` at beta >= `need`.
- `friend` `{velocity}`: the goal drifts (catch the friend).
- `now_doors` `{rect, flashes, at, need}`: two lamps flash at world time
  `at`; the door opens if Bob moves right at `need` c or more then.
- `spacetime: true`: the x-t picture above the track.
- Any `fail_<reason>` story key overrides the generic fail line.
