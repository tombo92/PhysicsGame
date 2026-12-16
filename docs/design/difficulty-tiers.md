# Difficulty Tiers — Primary School, Upper School, University

> Status: plan, 2026-12-16. Tom's ask after playing: the basic concepts are
> broken down very quickly. Every level gets a continuation with a clearly
> higher difficulty and more mathematics, up to solving equations. The
> levels as they are today are the base for primary school pupils; after
> all levels are done there is an upgrade for upper-school pupils, then
> one for university students. Gameplay stays first. Only planned here;
> nothing is built yet. Builds on [`master-spec.md`](master-spec.md) and
> [`evolution-roadmap.md`](evolution-roadmap.md).
> Reviewed by the `game-designer` agent (tombo92/ai-toolchain); its
> findings are folded in.

## Was it already planned?

Only in part. The roadmap has **Hard Remixes** (§4.4: half fuel, a moving
goal or an extra hazard for 3 levels per chapter) and hidden stars. Those
make levels harder with the same idea. They do not add new mathematics or
a second and third audience. This document adds that as **tiers**.

## The three tiers

| Tier | Audience | Bob's title | What the player does | Math shows up as |
|---|---|---|---|---|
| 1 Explorer | primary school (8–10) | Bob | feel it: push, steer, fall, bounce | nothing written; arrows, trail, juice bar |
| 2 Scholar | upper school (14–18) | Bob, B.Sc. pending | predict, then commit: plan a push from numbers on screen | numbers and units on objects, simple equations to solve (s = v·t, F = m·a, E = ½mv² + mgh) |
| 3 Professor | university (19+) | Prof. Bob | design a motion: pick parameters, read graphs, beat limits | functions and graphs, vectors and components, integrals as areas, differential equations as rules |

Tier 1 is the game as it ships. Tier 2 unlocks when every tier 1 level of
every released chapter is solved; as a teaser, finishing a chapter in
tier 1 already opens the tier 2 continuation of that chapter's first level. Tier 3 unlocks when every tier 2 level is
solved. Unlocking plays a short "graduation" beat (Bob gets a hat that
stays: mortarboard for tier 2, a terrible beard for tier 3) and the menu
switches to the new tier. Every tier stays replayable from the menu.

## How a level continues

Each level has one continuation per tier: **the same room, the same
concept, a harder question.** The player recognises the place, so the new
difficulty reads as "now do it properly", not as a new level to learn.

- **Same input.** The one-stick rule holds in every tier: no keypad, no
  sliders during play. Numbers are chosen through the world, never typed.
- **Tier 2 tools (predict and commit):**
  - *Readouts*: the v/a chips, distances on the ruler, the juice in
    seconds and the clock become exact and are needed to plan.
  - *One-shot pushes*: Bob gets a single push of fixed length; the stick
    shows the planned speed as a number before release.
  - *Number gates*: Bob must cross a gate at a given speed (±10 %) or
    with a given amount of juice left.
  - *Equation doors*: two or three goal flags carry values (e.g. "t = 4 s",
    "t = 6 s", "t = 9 s"). Only the right one is the goal, the others are
    soft hazards. Solving the equation tells you where to go. The equation
    and its values stay in Bob's speech bubble during play (e.g.
    "s = v·t, v = 2 m/s, s = 12 m"), not only on the briefing card. This is
    "solving equations" without a keyboard.
- **Tier 3 tools (design and read):**
  - *Graphs on the HUD*: x(t), v(t) or E(t) plotted live; goals are shapes
    in the graph ("make v(t) a triangle", "keep E constant"). The graph
    needs at least 25 % of the short side: in portrait it replaces the
    v/a chips, or tier 3 asks for landscape.
  - *Parameter detents*: a visible setup phase before the run: a dial in
    the world with at most 5 detents (mass, spring constant, field
    strength), turned with the stick and confirmed with a "Go" button, then
    the run plays out. The stick never silently changes meaning mid-run.
    One parameter per level.
  - *Integrals as areas*: juice is the area under the push curve; par
    values are areas.
  - *Differential equations as rules*: the briefing shows the rule
    (`dv/dt = −k·v`, `d²x/dt² = −ω²x`); the level is solvable only by
    using what it implies (terminal speed, period).
- **Briefing card per tier** (built in PhysicsGame PR for Tom's feedback,
  2026-12-16): tier 2 and 3 add one line with the equation or graph goal.
  Bob's voice stays deadpan; the joke gets a footnote instead of a pun.

## Continuations for today's levels (sketch)

| Level | Tier 2 (upper school) | Tier 3 (university) |
|---|---|---|
| mech_01 Bob exists | Reach the flag in exactly 5 s ± 0.3 s: s = v·t | Make x(t) match a drawn line, then a parabola |
| mech_02 Brakes | Stop on a 0.5 m mark; brake distance s = v²/2a | Minimum-time stop: bang-bang control, read off v(t) |
| mech_03 Push juice | Equation door: how far does 0.6 s of push carry Bob? | Juice = ∫|F| dt: reach the flag under a par area |
| mech_04 Tilted space | Cross a gate at 3 m/s along a diagonal: vector components | Hit a target with a constant-acceleration path, choose the push angle on detents |
| mech_05 Discovers up | Hover at a given height for 3 s: F = m·g | Climb with the least juice: optimal thrust profile |
| mech_06 Gravity bully | Equation door: which ledge does a 1 s push reach? | Projectile with drag: read range from a graph |
| mech_07 Spikes | Corners at a speed limit: centripetal a = v²/r | Shortest-time path through the slalom (brachistochrone teaser) |
| mech_08 Updraft | Net force with the draft: where does Bob float still? | Field strength varies with height: find the stable point on F(y) |
| mech_09 Heavy Bob | Same push, double mass: predict the speed | Variable mass (Bob sheds juice): rocket equation lite |
| mech_10 Launched | Choose launch speed for a given range | Range vs. angle graph; pick the angle on detents |
| mech_11 Trampoline | Pad with e = 0.8: how many bounces to clear the wall? | Energy diagram E(t): keep the lost energy under a budget |
| mech_12 Pump | Pump to a given amplitude in a given number of swings | Resonance: pump at the natural frequency read from x(t) |
| field_01 Currents | Cross a current: v_total = v_Bob + v_flow, aim upstream by the right angle | Vector field with curl: reach the flag on the path where the flow does the most work for Bob (read ∮ F·ds off the arrows) |
| field_02 Heavy thing | Escape speed from the well, equation door | Potential plot V(r); pick the orbit energy |
| field_03 Orbit | Circular orbit at a given radius: v = √(GM/r) | Kepler: hit an elliptical transfer to a second ring |
| field_04 Tug | Superposition: find the zero-force point between two wells | Lagrange point stability from the potential map |

New chapters (waves, light, ...) are designed with all three tiers from
the start, so their tier 1 level is not over-explained either.

## Data and code (when it is built)

- **Level JSON:** a `tiers` block per level: `{"2": {patch}, "3": {patch}}`.
  A patch changes rules, world objects and story lines, plus a new
  `objective` and a stored `solution`, like Hard Remixes. One file per
  level keeps the room and its continuations together.
- **Progress:** completion keyed by `id@tier` (`mech_01@2`); old saves
  count as tier 1. The current tier lives in `progress.json`.
- **Tests:** every tier patch has a stored solution that wins, "doing
  nothing" loses, and a near-miss sweep keeps tier 2 timing playable on
  phones (tier 3 may be tighter, but never below a few tenths of a second).
- **Concept graph:** math nodes per tier (`arithmetic` → `algebra` →
  `functions` → `calculus` → `ode`), unlocked by tier levels; Bob's
  notebook (roadmap §4.2) shows them.
- **Load size:** tiers are JSON and GDScript only: a few KB per chapter in
  the pack, no new assets, no engine change.

## Order of work

1. One chapter end to end (chapter 1, tier 2 only) to test the "predict and
   commit" tools with real players. Size: S–M.
2. Tier 2 for chapters 2–4, graduation beat, tier switch in the menu. M.
3. Tier 3 tools (HUD graphs, detent dial) with chapter 1. M.
4. Tier 3 for the rest; new chapters get all three tiers. M–L.

## Open questions for Tom

- Should a younger player be able to switch to a higher tier early (e.g.
  a teacher setting), or only by finishing the lower tier?
- Language: the game is in English today. Schools would want German too;
  a translation table is cheap now and expensive later.
