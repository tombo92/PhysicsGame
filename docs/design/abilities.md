# Bob's abilities (one per big section)

Status: accepted (Tom, 2026-12-17): the list as below, fired by its own button.
All seven built 2026-12-18 (see "Built 2026-12-18").

Tom's wish: after every big section Bob earns an ability he can use in later
levels, where the level allows it. More strategy, links between the fields,
room for discoveries.

## Rules for all abilities

- **Trigger: an ability button** (Tom's choice). The stick still steers;
  a round button in the opposite bottom corner fires the active ability
  (keyboard: Space). It only appears in levels that allow an ability. If
  Bob has more than one ability, the level names the one that is active
  (`rules.abilities`, first entry), so there is never a menu.
- **Costs are physics, not mana.** Each ability pays with something the game
  already has: juice, pebbles, charge, heat. Nothing is free.
- **Levels opt in.** `rules.abilities: ["brake"]` allows an ability; levels
  without the key allow none. A level may allow an ability *and* still be
  solvable without it (then the tests check both), or need it (then the
  test checks that the stored solution uses it and that no plan without it
  wins).
- **Unlocks by section.** The ability unlocks when the last chapter of its
  section is won (saved with the rest of the progress). Replaying an older
  level with a new ability is allowed if that level opts in; that is where
  old levels get interesting again.
- **Briefing and UI.** The briefing card shows the allowed ability with its
  icon and one line ("Tap: brake. Costs juice."). A small icon next to the
  juice bar flashes when it fires.

## The list

| Section (chapters) | Ability | Button does | Cost | Makes older levels new | Discoveries / combos |
|---|---|---|---|---|---|
| Mechanics (1-4) | **Brake** | Kills Bob's speed in one go | Juice = speed lost / push force | Orbit and tug levels: stop at the exact point instead of steering a circle | Stopping inside a field shows that the field keeps pulling (force without motion) |
| Electricity and magnetism (5-6) | **Flip charge** | + becomes -, - becomes +; neutral stays neutral | Nothing, but only when charged | Charge levels: one wool pad is enough, flip in flight | Flip inside the magnet: the circle turns the other way (S-curves); flip at the top of the trampoline |
| Radioactivity (7) | **Alpha kick** | Bob spits out an alpha particle backwards and recoils forwards | 1 of 3 "unstable nuclei" per level | Gravity levels: a jump without juice | Preview of chapter 11 (recoil = momentum); the alpha is stopped by paper like the rays |
| Oscillations and waves (8-9) | **Hum** | Bob sends out a ring at his own frequency | Juice | Cups and gates react to it: pump a swing without touching it | Resonance from a distance; two hums interfere |
| Light (10) | **Glow** | Bob lights up for 2 s: wakes receivers, lights dark rooms | Juice | Darkness levels, light receivers as switches | Glow through the prism splits Bob's own light |
| Momentum (11) | **Pebble** | Throws one pebble in the stick direction (recoil) | 1 of 3 pebbles | Every gravity level: a tiny rocket | Pebbles press plates and knock pucks |
| Heat (12) | **Warm up** | Bob heats the gas zone he is in | Juice | Gas and ice levels without a stove | Heats a lid from inside; melts the way |
| 3D (after magnetism, planned) | **Body** (name open) | 2D Bob turns his body: stands on edge / lies flat, so he is thin or wide in the hidden third direction (squeeze through slits, catch more wind/light, block a ray sideways) | Nothing, toggle | 2D levels after the 3D entry, without making them 3D | Tom (2026-12-17): not every later level is 3D, only more often; but from then on 2D Bob knows the 3rd dimension and can use his body |

## Built 2026-12-18: all seven, and made hard to miss

Tom (2026-12-18): "the abilities could be advertised and used more; they
get lost". The audit found: the brake unlocked silently in the middle of
chapter 4, the button was grey and nameless, the briefing showed it as the
fifth small chip, and only 3 of 58 later levels allowed one. Now:

- **Unlock card** (scenes/ability_card.gd) after the level that ends the
  section: medal, name, line, Bob showing it off (the title-screen egg),
  "Try it now" goes on to the level made for it. Unlocks
  (Abilities.ALL.unlock): brake superposition (field_04), flip induction
  (mag_03), alpha half_life (rad_03), hum interference (wave_04), glow
  dispersion (light_06), pebble glancing_collisions (mom_06), warm
  second_law (thermo_07).
- **Button** (scenes/ability_button.gd): gold, bigger, name and key above,
  glows while firing would help (AbilityPower.ready), pulses in the level's
  `ability_cue` rect while Bob says `story.ability_cue` once.
- **Briefing**: a gold box with icon, how to fire, "needed" or "optional".
- **Aha levels** right after each unlock, each needs its ability:
  field_05 Parking Spot (brake in orbit), rad_04 Spit and Recoil (alpha, no
  juice), wave_05 Hum Along (a gate that opens for a hum), light_07 Glow Worm
  (Bob is the lamp), mom_07 Pebble Post (a pebble presses the plate),
  thermo_08 Pocket Stove (warm the gas under the lid). Flip: mag_04 S-Bend.
- **More levels allow one** on the first try: brake em_01, em_04, mag_02;
  alpha wave_01, wave_03; pebble thermo_01, thermo_03. Replays bring the
  ability that fits the level's modules (Abilities.for_play), and won
  level cards show a gold medal with it ("Replay with ...").
- Effects live in game/ability_power.gd (alpha +4 m/s along the aim;
  pebble 0.15 kg at 6 m/s, Bob recoils and gets lighter; hum opens gates
  within 6 m for 2.5 s and kicks cups along their swing, 0.4 s juice; glow
  2 s, wakes amber-friendly receivers within 3 m, 0.5 s juice; warm +0.3
  temperature over 0.6 s, 0.5 s juice), the look in scenes/ability_fx.gd.

## Built first

1. Infrastructure: `rules.abilities` in level JSON (schema test), unlock per
   section in the progress model, saved; the ability button (and Space);
   briefing line and icon.
2. **Brake** (mechanics, already earned in chapter 4) and **Flip charge**
   (earned at the end of chapter 6), used in chapters 5-7 where they make the
   level more strategic without trivialising it.
