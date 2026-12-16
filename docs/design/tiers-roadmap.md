# Bob Goes Deeper — Tiered Difficulty and Math Depth

> Status: proposal, 2026-12-16. Plan only, nothing is built. Companion to
> [`master-spec.md`](master-spec.md) (§ numbers refer to it) and
> [`evolution-roadmap.md`](evolution-roadmap.md) (chapter numbers refer to
> it; Tom's chosen order is oscillations = ch5, waves = ch6, light = ch7).
> Concept and review passes by the `game-designer` agent from
> tombo92/ai-toolchain; its findings are folded in (§10).

## TL;DR

- **Three tiers, same worlds.** Every chapter gets three *floors*:
  tier 1 **"Bob Wonders"** (today's levels, Grundschule, intuition, no
  numbers), tier 2 **"Bob Counts"** (Oberstufe/secondary school: numbers on
  world objects, formulas, solving equations), tier 3 **"Bob Proves"**
  (university: functions, calculus, differential equations, vector fields,
  Fourier, linear algebra, probability).
- **Unlock as Tom asked:** tier 2 opens when *all* of tier 1 is done, tier 3
  when all of tier 2 is done. Inside a tier, floors stay ordered by chapter.
  A grown-up can pick a starting tier in the menu (teachers, students,
  adults on the web), behind a small grown-up gate.
- **Tiers are layers on Bob, not new forms.** Tier 2 gives Bob glasses and a
  pencil, tier 3 a chalk outline; formulas appear as chalk on the backdrop.
  The evolution forms (Moving Bob … Theoretical Bob) stay the story axis.
- **Math stays a hidden ability (§2), just less hidden.** Nobody types a
  number. Values are *chosen with the world*: dial stations, bump detents,
  balance beams, prediction markers, curve rails. Tier 1 keeps zero numbers.
- **Build now (small, before more content):** a `tier` field in levels,
  per-chapter tier lists in `chapters.json`, an unlock rule that lives in
  the progress model instead of the menu's linear index, a versioned
  progress save with `start_tier`, honest tier-1 math tags with a save
  migration, and an empty accessory layer on Bob. Details in §8.
  Everything else waits.

## 1. Why tiers

Tom's playtest: the concepts are broken down very quickly. One level per
concept is right for an 8-year-old's first contact, but it stops at the aha.
The spec's math axis (§4: intuition → arithmetic → algebra → functions →
calculus → differential equations → linear algebra → probability) never
gets past the first two steps in a 4–6 level chapter. Tiers give each
concept room to grow from "Bob feels it" to "Bob can compute it" to "Bob can
prove why", on the world the player already knows, so the big picture
(the "Gemälde": one Bob, one universe, physics as world rules) stays one
picture instead of three games.

## 2. Options considered

| | Variant | Why it is fun | Problem |
|---|---|---|---|
| A | **Global re-run**: finish everything, then all chapters open again harder | "The trampoline always had a 0.8 written on it" — the world was always this deep | A 15-year-old plays ~80 primary-school levels first |
| B | **Separate lines** ("Bob's School", "Bob's University") with new worlds | Everything is new | Doubles art and story, cuts the link between intuition and formula, three games instead of one |
| C | **Depth floors per chapter**: floor N+1 of a chapter opens when floor N of that chapter is done | Go deeper exactly where curious; formula sits on top of its intuition | An 8-year-old sees algebra after ch1 |

**Chosen: C's structure with A's key.** Floors live per chapter (same
world, same objects, same music), but the *key* to a tier is global, as Tom
asked: tier 2 opens after all of tier 1 that exists at that moment. After
that the player walks the tier-2 floors chapter by chapter. Because new
tier-1 chapters keep shipping, the rule is explicit (§8.3): floor (chapter c,
tier t) is open when t ≤ the unlocked tier, floor (c−1, t) is done or does
not exist, and floor (c, t−1) is done or t ≤ the player's start tier. Same
for tier 3; a Kid who finishes tier 2 reaches tier 3 the same way.

New chapters ship tier 1 first; their tier-2/3 floors follow later. A
tier-2 player who meets a chapter without a tier-2 floor yet simply sees
"Bob is still reading this one" and skips to the next.

## 3. Player journey

**Profiles.** "Who's playing?" with three big buttons in the menu (taps are
fine in menus; gameplay stays one-stick): **Kid** (default, starts tier 1),
**Teen** (starts at tier 2), **Grown-up** (any tier open). Teen and
Grown-up sit behind a grown-up gate: pick the result of a two-digit
multiplication from 4 buttons, then hold for 2 s. Changeable in Settings.

- Skipped tier-1 levels count as *seen, not done*: they give no notebook
  page and no star, and can still be played.
- The Kid profile never shows tier-3 content, not even a locked "???".
  Tier 2 appears as a single silhouette floor when about two tier-1
  chapters remain, so the promise is close enough to matter (not ~80
  levels away).

**The upgrade moment** (≈ 6 s, skippable after 1 s), after the last tier-1
win: the world blurs by 4 px, Bob squints ("Bob suspects the world has
small print."), a pair of glasses falls in, Bob bumps into them, they snap
on (120 ms squash), the blur clears, and numbers fade onto objects that were
always there (300 ms ease-out, staggered 80 ms). The first tier-2 floor of
ch1 loads in the same spot. Tier 3 works the same with a chalk stick: the
dark void becomes a dark blackboard (fits "ink and moonlight").

**Tier names in Bob's voice** (menu kicker "Chapter 3 · Floor 2"):

| Tier | Name | Audience | Bob's line |
|---|---|---|---|
| 1 | Bob Wonders | Grundschule (~8–10) | "Bob doesn't know why. Bob does it anyway." |
| 2 | Bob Counts | Secondary / Oberstufe (~13–18) | "Bob has found numbers. They were on everything." |
| 3 | Bob Proves | University | "Bob would like to see the derivation." |

## 4. How math appears with one stick

Rule: **nobody types, nothing is free.** Every value is a choice among
solver-verified detents, made by moving Bob through the world. All patterns
reuse the socket rule from ch6 (light): Bob sits in a socket, the stick does
something else, a full push (≥ 0.95, held 0.4 s) pops him out.

| Pattern | How it works (numbers) | Tier | Math it carries |
|---|---|---|---|
| **Dial station** | Bob in a socket; stick angle picks a detent on a ring. 8 detents default, max 10, on a 300° arc: a 60° *exit gap* at the bottom holds no detent, and only a full push (≥ 0.95, 0.4 s) into the gap pops Bob out and commits. Picking needs stick 0.5–0.85, 6° hysteresis; above 0.85 the value freezes. Ring radius 28 % of the short side, centred on the socket, labels ≥ 44 px apart. Thumb up = value locked | 2, 3 | pick a value: time, height, angle, n, k |
| **Coarse + fine dials** | two stations (×10 and ×1) when > 10 values are needed | 3 only | place value, precision |
| **Bump detents** | lever/slider moves 1 stop per bump ≥ 1.5 u/s, 5–9 stops (roadmap rule) | 1–3 | angles, lengths, ratios |
| **Balance beam** | seesaw with weights "3", "5" and "?"; Bob pushes numbered crates (1–9) onto a pan until it levels (±2°). The crate then drops into a launcher hopper and sets it | 2 | solving linear equations (3x + 5 = 20) |
| **Prediction marker** | a puck on a rail that moves one stop per bump (≥ 1.5 u/s), at most 9 stops, stops ≥ 44 px apart on a 360 px-wide phone (so the rail spans most of the screen width); Bob places it, then rolls into the launch cup to start the run. A right prediction opens a bonus door, a wrong one costs nothing but a funny line | 2, 3 | functions as prediction (§7 "system prediction") |
| **Curve rail** | spline track with 3–4 handles, each on a 7-stop bump slider (stops ≥ 44 px apart); glowing data points along it, each hit when the rail passes within its glow (≥ 22 px radius on screen). Bob fits the rail, then rides it. Variant: the rail's slope is Bob's speed | 3 | fitting, derivatives |
| **Graph terrain** | Bob's own v(t) or E(t) is drawn live as a platform or tank; area under it fills a gate, slope zero marks the landing spot | 3 | integrals, extrema |
| **Probe pins** | up to 3 pins hang on pegs; one bump (≥ 1.5 u/s) knocks a pin loose where Bob is, and it shows the local arrow, divergence ring or curl swirl | 3 | vector fields, gradient, div/curl |

**Visibility per tier.**
- Tier 1: no numbers during play. A formula may appear on the win card as
  Bob's smug joke (as today). That is all.
- Tier 2: integers on objects first, one decimal from ch4 on; text ≥ 16 px
  with a 2 px outline (numbers ride on moving objects).
  The relevant law appears in chalk *after* the win ("so that's why"), and
  before it only in the hint ladder.
- Tier 3: curves, fields and matrices are world geometry Bob rides or
  shapes. The formula is the level.

## 5. Chapter continuations

T2 = tier 2 "Bob Counts", T3 = tier 3 "Bob Proves". 4 levels per floor
(tier 1 keeps 4–6). Example levels are seeds, not final designs.

| Ch | Tier 2: concept, example, math | Tier 3: concept, example, math |
|---|---|---|
| 1 Line | d = v·t. *Two Trains, One Bob*: Bobs at 3 and 5 u/s close a 24 u gap, the dial sets the meeting time. Solve 3t + 5t = 24 | x(t), v(t) as graph terrain. *Fill the Tank*: the area under v(t) must equal 24. Derivative as slope, integral as area |
| 2 Up | g = 3 on a sign. *Drop Clock*: dial sets the drop height so Bob lands when the door opens at t = 2. h = ½gt², square roots | parametric trajectories, the 45° optimum and the safety envelope, drag shown as Euler steps. ODE stepping |
| 3 Energy | energy ledger bars with numbers, mgh = ½mv²; restitution 0.8 written on the trampoline. *Fourth Bounce*: land on a ledge after n bounces. h·0.8ⁿ, powers | spring F = −kx. *Ramp of Work*: area under F(x) is the energy. ∫F dx, minima of potentials (derivative = 0) |
| 4 Fields | inverse square. *Quiet Point*: wells of 4 and 1, marker goes to the null at a 2:1 distance. Orbit speed dial v = √(GM/r). Ratios, roots | contour maps and gradients, Hohmann transfer with two timed pushes. Vector fields, Kepler ellipses |
| 5–6 Oscillations, Waves | T, f, v = fλ. *Pendulum Length*: rope-length dial makes T match the bridge clock. T = 2π√(L/g) | harmonic oscillator ODE, damping, resonance curve. *Build the Wave*: 3 harmonic amplitude dials match a target shape. Fourier series |
| 6 Light | angles on mirrors, then Snell with a glass-n dial (1.0–2.0, 6 stops; tier 2 only, amends the roadmap's "bend ratio is never a control", which stays true for tier 1), critical-angle lock. sin, inverse sin | Fermat's least time on a curve rail, lens equation, 2×2 ray matrices. Minimisation, matrices |
| 7 Momentum | m·v ledger. *Sticky Speed*: solve for the pair's speed; rocket pebble count. Linear equations | 2D elastic collisions in components, centre-of-mass frame, rocket equation ln(m₀/m₁). Vectors, logarithms |
| 8 Thermo | averages. *Mix to 40°*: dial sets the hot-water amount. Weighted mean, pV ∝ T | histogram matching (Maxwell–Boltzmann), entropy = log(count), Carnot efficiency. Probability, diffusion equation |
| 9 Rotation | lever balance F·r on a beam, solve for r; Iω conserved | moment of inertia as a sum, then an integral; precession. Cross product |
| 10 3D | (x, y, z) readouts, 3D Pythagoras, shadow projection | rotation matrices, dot/cross, principal axes. Eigenvectors |
| 11 EM | Coulomb ratios. *Circle Gate*: B dial sets r = mv/(qB) to hit a slot | Gauss flux (count lines through a loop), induction, LC oscillator ODE |
| 12 Wave optics | path difference = mλ, grating d·sinθ = mλ, Malus cos² | phasors added head to tail, diffraction as a Fourier transform, Jones matrices. Complex numbers |
| 13 Relativity | γ table on a sign. *Short Door*: pick a speed so Bob's clock fits a 3 s door. Square roots | worldline rail on a spacetime diagram, Lorentz transform as hyperbolic rotation, velocity addition |
| 14 Quantum | probabilities as fractions, expected value, box levels ∝ n². *Allowed Heights* dial | ψ amplitudes, \|ψ\|², tunneling e^(−κd), box eigenstates. Complex linear algebra |
| 15 Theoretical | dimensional analysis: unit-matching dials; "which level is not shift-invariant?" | least action: a curve rail picks the path that minimises S; Noether; phase-space portraits. Variational calculus |

Side chapters (fluids, solid state) get tier 2/3 only once their tier 1
exists.

## 6. Difficulty, tuning, assessment and hints

**Tolerances per tier.**

| | Tier 1 | Tier 2 | Tier 3 |
|---|---|---|---|
| Goal size (share of short side) | ≥ 9 % | ≥ 7 % | ≥ 7 % (harder through tolerance, never smaller targets than Bob) |
| Physical outcome tolerance | near-miss sweep, generous | ±10 % | ±5 % |
| Fuel par (× solver best) | 1.25 | 1.15 | 1.1 |
| Fuel per level | as now | ≤ 40 % of tier 1 ("think, then execute") | same |
| Time limit | as now | execution phase only | never on dial levels |

- **Thinking is free:** no clock runs while Bob sits in a socket, at a dial
  or places a marker.
- **One exact detent:** numbers are designed so the answer is a detent, and
  one detent off fails visibly. Each stored solution carries a `seed` (one
  per given-variant, 4–8 per level) and names its detent, so the
  solution-replay tests keep working.

**Against dial brute force.**
- *Seeded givens:* each attempt draws its numbers from 4–8 solver-verified
  variants (gap 24, 32 or 40 …), so a memorised detent does not carry over.
- *Chalk budget:* each commit costs 1 chalk, 3 per attempt; when it runs
  out the level restarts with new numbers. Guessing simply loses time.

**Stuck or guessing?** (local only, no telemetry)
- *Guessing:* ≥ 3 commits each < 5 s after the last dial change, or commits
  that sweep neighbouring detents → Bob insists on a prediction marker
  first ("Bob would like to guess properly this time.").
- *Stuck:* > 25 s idle at a station, or the same wrong value twice → hint
  ladder:
  1. after 2 fails: a nudge in Bob's voice naming what matters ("The gap
     shrinks from both ends.");
  2. after 3 fails: **Show the math**, as a picture first: two arrows (3
     and 5 steps per tick) closing a 24-step gap, drawn in chalk on the
     world. The written equation appears only *after* the win, as Bob's
     note (master-spec §2: never a worksheet);
  3. after 4 fails: hint ghost. Tier 1 replays the stored solution
     (roadmap prio 2); tier 2 solves *this* attempt's numbers, then re-rolls
     them so the player still solves one alone; tier 3 shows the method on
     the board, not the value.

**Stars at tiers 2 and 3:** ✓ win, ✓ first-try commit, ✓ prediction within
one snap stop. No speed star (same reason as tier 1).

## 7. Content volume

| Item | Count | Effort (threads, roadmap scale) |
|---|---|---|
| Tier 1, ch1–15 | ~84 levels (16 exist) | as in the evolution roadmap |
| Tier 2, ch1–15 | 60 levels (4 per chapter) | ~S–M per chapter |
| Tier 3, ch1–15 | 60 levels | ~M per chapter (new rail/graph objects) |
| New world objects | dial station, balance beam, prediction marker (T2); curve rail, graph terrain, probe pins, chalk board (T3) | T2 set M, T3 set M–L |
| Upgrade moments, profiles, gate | 2 transitions + menu | S |

Size on the wire stays tiny: levels are JSON (~2–4 KB each, ~25 KB brotli
for all 120 tier-2/3 levels), glasses and chalk are overlays drawn in code,
formulas are text in the existing font. No new music: a floor reuses its
chapter's track (optionally a filtered variant from `compose.py`).

## 8. Build into the structure now (the key part)

These hooks cost little today and avoid rework later. None of them shows
anything new to players yet.

1. **Level data: `"tier": 1`** (optional, default 1) in level JSON and
   `LevelData`, validated to 1–3. Tier-2/3 levels get their own files and
   ids (`mech_t2_01`), never a patch on the tier-1 file, so stored
   solutions and tests stay one per level. Solutions may carry an optional
   `seed` (for seeded givens later); unused today.
2. **`chapters.json` floors:** keep `"levels"` as tier 1 and add an optional
   `"tiers": {"2": [ids], "3": [ids]}` per chapter. `ChapterCatalog` gets
   `levels_for(chapter_id, tier)` and `tier_of(level_id)`; `validate()`
   checks that every listed id exists, is listed once, and that the list it
   is in agrees with the level's own `tier`.
3. **Unlock rule out of the menu.** Today `main_menu.gd:_is_unlocked(i)` is
   linear over one flat level list. Move it into `ProgressModel`
   (`is_unlocked(level_id, catalog)`): a level is open if it is the first of
   its (chapter, tier) floor and that floor is open, or the level before it
   on the same floor is done. Floor (c, t) is open when t ≤ the unlocked
   tier (derived: 1, plus 1 for each tier whose existing floors are all
   done, but at least `start_tier`), floor (c−1, t) is done or missing, and
   floor (c, t−1) is done or t ≤ `start_tier`. The menu's `_is_unlocked`
   and `_next_level` (the big Play button) both call it. Same behaviour for
   today's levels, one tested function instead of menu index math.
4. **Versioned progress save:** add `"schema": 2` and `"start_tier": 1` to
   `user://progress.json` (IndexedDB on the web). The unlocked tier is
   derived from `completed`, never stored, so there is one source of truth;
   `profile` waits until profiles ship (start_tier is what they set).
   `from_dict` already ignores unknown keys and defaults missing ones, so
   old saves load unchanged; a test with a schema-1 save keeps it that way.
5. **Honest math tags:** tier-1 `math_unlock` tags claim more than tier 1
   teaches (`mech_12` "calculus", `field_04` "linear_algebra", `mech_10`
   "functions"). Rename them to intuition tags (e.g. `feel_rates`,
   `feel_vectors`) and give the math nodes in `concept_graph.json` a
   `"tier"`, so tier 2/3 can unlock the real ones and Bob's notebook does
   not tell a child they learned calculus. `from_dict` maps schema-1 tags
   in `math_known` to the new names (tested).
6. **Accessory layer on Bob:** `bob_forms.gd` gets one accessory slot
   (none / glasses / chalk) that holiday costumes and tiers share. No
   reserved space in the level select: that would waste phone height
   today; the floor badge is added when tier 2 ships.

Deliberately *not* now: dial stations, seeded givens, chalk budget,
profiles and gate, transitions, any tier-2 level. They need playtesting with
real tier-2 content and would be guesses today.

**Timing:** another thread built ch5 (oscillations) and ch6 (waves); ch7 (light) is next and
touches level data, `chapters.json` and possibly the menu. The hooks are a
small, separate PR right after those chapters merge (or rebased onto them),
so neither thread fights over the same files.

## 9. Phased plan

| Phase | Content | Effort | Gate |
|---|---|---|---|
| 0 | Hooks from §8 | S | tests: old saves load, unlock behaviour unchanged |
| 1 | Tier 2 for ch1–4 (16 levels) + dial station, balance beam, prediction marker, seeded givens, glasses upgrade moment, profiles + gate | M–L | playtest with one Grundschul- and one Oberstufen-age player |
| 2 | Tier 2 for ch5–7; tier 3 for ch1–4 (curve rail, graph terrain, probe pins, chalk upgrade) | M–L | game-designer review on phone screenshots |
| 3 | Rolling: each new chapter ships tier 1, its tier 2/3 floors follow within the next two chapters | per chapter | same guard rails as the roadmap |

Guard rails from the roadmap still apply to every level: one new idea per
level, stored solution, "doing nothing loses" test, near-miss sweep, no
first-load regression.

## 10. Game-designer passes

- **Concept pass:** proposed the three variants, the C-with-A's-key hybrid,
  glasses/chalk layers instead of new forms, the one-stick patterns with
  numbers, the per-chapter table, tolerances, anti-brute-force and the hint
  ladder. Two findings on today's code: unlocking is linear in the menu, and
  tier-1 math tags overclaim (both in §8).
- **Deliberately left out:** typing numbers or free sliders, more than 10 detents per dial, timed quizzes,
  grades, curriculum mapping and teacher dashboards (need a server and
  accounts), any tier-3 teaser for kids, a symbolic algebra engine, new art
  per tier, tier-3 3D content outside ch10. The roadmap's "Hard Remix"
  (§4.4) merges into the first level of each tier-2 floor, so there is no
  third difficulty axis for tier 2/3 players. Tier 1 keeps one remix per
  chapter, so kids still get variety over ~84 levels.
- **Review pass** (4 MUST, 6 SHOULD, all applied): an exit gap on the dial
  so popping out cannot change the answer; marker and rail stops ≥ 44 px
  instead of world units (≈ 12 px per unit on a portrait phone); tier-3
  goals stay ≥ 7 %; an explicit floor-unlock rule that survives new tier-1
  chapters and skipping; pins via pegs; amendments to the roadmap (glass-n
  dial at tier 2) and to the spec (hints as pictures, equations only after
  the win); no stored `tier_unlocked`; tag migration; tier field and list
  checked for agreement; no reserved menu space.
