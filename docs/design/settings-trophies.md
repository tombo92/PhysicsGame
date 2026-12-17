# Settings card, trophies, ability eggs, arcade leaderboard

Status: built on `integration/next` (2026-12-17). Asked by Tom (2026-12-17):

> In jedem Level muss das Einstellungsmenü erreichbar sein: Sound und Musik
> on/off, Infos zu aktuellen Fähigkeiten + ausgegrautes Icon was noch erlebt
> werden kann (ohne Beschreibung) + aktuelles Wissenslevel, die anderen
> ausgegraut. Mehr seltene Easter-Egg-Animationen von Bob im Startbildschirm,
> passend zur jeweiligen Fähigkeit. Alte Level mit fortgeschrittenen
> Fähigkeiten: spezielle Effekte als Überraschung, als Trophäen sammelbar,
> manche sehr schwer, manche sehr leicht. Bob im Arcade-Leaderboard.

## Settings card (`scenes/settings_panel.gd`)

- Gear button in every level's top bar (between "?" and the stats) and in
  the title screen's corner bar. The level pauses behind it like behind the
  briefing card; tap outside, the X or Escape closes it.
- Sections: sound and vibration on/off, music on/off; Bob's abilities
  (unlocked: icon, name, one line; built but locked: grey icon and "???";
  the rest of the roadmap: a row of grey icons, no words); knowledge level
  (tier 1 "Bob Wonders" lit, "Bob Counts" and "Bob Proves" greyed, see
  tiers-roadmap.md); trophies with count and arcade points.

## Replays are playgrounds

A level Bob has already won gives him what he has unlocked since
(`Abilities.for_play`): the level's own ability, else Flip charge in charge
levels, else Brake. One button stays one ability. First tries are untouched,
so every stored solution and solvability test still holds.

## Trophies (`game/trophies.gd`, `game/trophy_watcher.gd`, `scenes/trophy_fx.gd`)

17 trophies, 4 tiers (bronze 50, silver 150, gold 400, platinum 1000 points).
Surprise moments are drawn every time, not only the first time.

| Trophy | Tier | When | Surprise |
|---|---|---|---|
| Bob Did a Thing | bronze | first win | |
| Deja Vu | bronze | win a level again | |
| Power Nap | bronze | 15 s without touching anything | Bob dozes, zzz |
| Skid Mark | bronze | first brake | dust puff |
| Ouch Times Ten | bronze | 10 hazard losses | |
| Did You See That? (secret) | bronze | a title-screen egg plays | |
| Don't Look Down | silver | brake in mid-air 2 m above the start | cartoon "!" and a look at the drop |
| Parallel Parking | silver | brake and win within 1 s | "P" sign |
| Contrarian | silver | flip charge inside a magnet | the curl turns |
| Penny Pincher | silver | win with > 50 % juice | |
| In a Hurry | silver | win in < 2 s | |
| Loop-de-Loop-de-Loop | gold | 3 pendulum loops in one try | |
| Last Drop | gold | win with < 2 % juice | |
| Photo Finish (secret) | gold | win with < 0.3 s on the clock | |
| Hot Streak | gold | 5 wins in a row, no fail or restart | |
| Unstoppable | platinum | 25 wins in a row | |
| Bob the Great | platinum | every other trophy | |

Every trophy gets a toast with confetti and a chime. Saved in the progress
file (`trophies`, `stats`: streak, hazard_losses).

## Ability eggs on the title screen (`scenes/ability_eggs.gd`)

One per ability, in the egg pool once Bob knows the concept that ends its
section, even before the ability is built (a teaser): skid (brake), flip,
alpha, hum, glow, pebble, warm. Same rarity as before (3 % per visit, one per
session). Force one with `?egg=<name>`.

## Arcade leaderboard (Homeserver)

- `ArcadeScore.submit()` sends `{game: "bob", score}` to `/api/scores` with
  `navigator.sendBeacon` after each win and each new trophy (web only; no
  eval, so the CSP holds; guests get a silent 401).
- Score = 100 per level won + trophy points; it only grows.
- Homeserver: "Bob" tab on /leaderboard; `PROGRESS_GAMES = ("bob",)` makes
  the global board, the per-game total and the profile use Bob's best score
  instead of summing every submission.

## Not built / later

- More surprise moments per future ability (hum, glow, pebble, warm, body)
  when those abilities exist.
- 3D engine prefetch before the 3D chapter: owned by the 3D thread
  (3d-entry.md §7.1); one call in `LevelScreen._on_won`.
