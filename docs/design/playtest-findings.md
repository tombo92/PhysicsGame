# Playtest findings, all levels (2026-12-17)

Tom (2026-12-17): play every existing level exhaustively, note findings,
then fix as many as possible in one go.

Scope: the 54 levels in `godot/levels/index.json` on `integration/next`
(mech, field, em, mag, rad, osc, wave, light, mom, thermo, spin). spin_* and
thermo_05-07 are being built in other threads: findings only, no edits.

## How they were played

| Check | Tool | What it shows |
|---|---|---|
| Numbers for every level | `tools/playtest_report.gd` (new) | stored solution, doing nothing, near misses (±0.1/0.2 s, ±8/15°), timing window per segment, single straight pushes, 300 random plans, hazard gap |
| Aim tolerance | same idea, 1° steps | how exact a one-shot push must be |
| "By feel" | small policies with a human reaction lag of 0.15-0.35 s | e.g. pumping with a late thumb |
| Duration grid | every segment x {0.8, 1, 1.25} | how many sloppy replays still win |
| Look | `tools/screenshot.gd` at 844x390 and 390x844, briefing card and mid-solution | layout, overlaps, labels |
| Web build | `tests/web/play_levels.py` in Chromium (slim engine, real CSP) | errors in the browser build |

## Findings

Status: **fixed** (in this PR), **open** (needs Tom), **note** (no action).

### Bugs and tooling

| # | Where | Finding | Status |
|---|---|---|---|
| B1 | tests | A GDScript compile error (gas_view.gd, "cannot infer type") broke world_view.gd and with it every level, yet the suite printed 176/176 passed. Fixed upstream in the rotation commit, but nothing would catch the next one. | fixed: `test_scripts.gd` compiles every script |
| B2 | HUD | The new clock bar (par time) sits on top of the world in tall levels: it hides the aluminium sheet in rad_02, the door label in rad_03, the flag in mom_04/mom_05, the spike row in spin_02. | fixed: WorldView reserves a band for the clock |
| B3 | HUD | The "gravity" hint only avoids the goal. It is drawn under walls, glass and beams (light_04, light_06, thermo_01). | fixed: picks the first free corner |
| B4 | portrait | Long level titles are cut ("Gravity Is Bullying ...", "Brakes Are Just Ba..."). | fixed: title shrinks to fit |

### Difficulty and solvability

| # | Level | Finding | Status |
|---|---|---|---|
| D1 | mech_12 Pump It Up (live, level 12) | Only near-perfect timing wins: pumping with a thumb that is 0.15 s late runs out of juice (6 s). | fixed: juice 8 s, wins with 0.35 s lag; test pumps with a late thumb |
| D2 | mom_06 Bank Shot | The aim must be right to 1° and every try takes 21 s. The stored solution only wins because Rob misses the plate, bounces off the corner and hits it on the way back. | fixed: Bob starts closer, Rob is bigger (radius 0.8), bigger plate, Rob hits it directly; aim window 8-14° (6°), 6-12 s; test: ±2° wins |
| D3 | rad_03 Count the Halvings | No real decision: both doors open (bottom after 3 s, top after 6 s), the wrong lane also wins. The star (par 10 s) is the only reward and even the stored solution needs 8.75 s. | open (design, see below); par left at 10 s |
| D4 | mag_04 S-Bend | Par 15 s against a 10.1 s solution looked tight, but the level runs on rails (wait, flip, coast): 5 s of slack is enough. | note |
| D5 | all | 22 of 51 levels have no par time (no clock bar, no star): mech_01/04/05, osc_01/02/04, wave_01/03/04, light_01-06, mom_02/06, thermo_01-04. Tom: time is only a bonus. | fixed: every level but mech_01 (the very first stays calm) has a generous par: 2x solution + 5 s, rounded up to 5 s. Test: par >= 1.4x solution. **2026-12-18 (Tom's phone test): far too generous.** Now Tom's time x 1.2 where he gave one (mech_02 10, 04 10, 05 8, 06 8, 07 18, 08 14, 09 12), else max(1.4x solution, solution + 3 s), 3D + 5 s; test 1.1x <= par <= 2x + 2 s |
| D6 | mech_03 Push Juice | After a 0.6 s push Bob crawls 20 s to the flag on level 3. | fixed: track 60 -> 40 m, flag at 33 m, ~13 s |
| D7 | field_02 Something Heavy (live) | One-shot push must be within -1..+4° and ±0.2 s; there is 0.6 s juice left to correct, and 11 % of random plans win. Hard for level 14 but fair. | note |
| D8 | em_01, mom_01 | Almost any push wins (em_01 134/176 straight pushes, mom_01 135/176). Fine as "watch what happens" openers. | note |
| D9 | wave_03 Still Points, em_03, mag_03 | Tight windows on the stored plan, but the player can correct on the way (unlimited or spare juice). No change. | note |

### Look and layout

| # | Where | Finding | Status |
|---|---|---|---|
| L1 | portrait | The world uses a fifth of the screen; 1D levels are a thin line. The "turn sideways" tip is shown. | note (known) |
| L2 | wave_04 | Bob starts above the drawn pond frame. Intended (he flies in), reads like a bug at first glance. | note |

### Web build

24 levels played in Chromium with the slim engine and the real CSP:
mech_01 to field_01 in order, then one or two per later chapter (field_04,
em_03, mag_04, rad_02, osc_02, wave_04, light_06, mom_04, mom_06,
thermo_02, spin_02). No console errors, no CSP violations. A level takes
about 2.5 minutes in the cloud browser, so the rest were not replayed there.

### Sound

Not judged by ear here (no audio in the cloud container); `test_audio.gd`
covers loading, mute and loop.

## Open for Tom

- D3 rad_03: make the choice matter. Options: (a) the star is the reward
  and the par sits between the two lanes (needs a shorter run after the
  door); (b) the wrong door takes much longer (top door half-life 2 s ->
  12 s) so the wrong lane is a long wait; (c) leave as a "read the numbers"
  demo.

## Other threads (report only)

- spin_01-03 pars (6/10/14 s at the time of writing) are tight against
  their solutions; the clock bar turns orange (last 5 s) almost at once.
  The new par test leaves spin_* out until that thread has tuned them.
- spin_02: the spike frame touches the clock bar (fixed by B2).
