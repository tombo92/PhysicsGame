class_name Abilities
extends RefCounted
## Bob's abilities (docs/design/abilities.md): one per big section of the
## game, fired with the ability button (keyboard E or Shift, gamepad X)
## in levels that allow it (rules.abilities). Each unlocks once Bob knows
## the concept that the last chapter of its section teaches, so it lives
## in the saved progress for free.
##
## All seven section abilities are built; only Bob's 3D body is planned.

const ALL := {
	"brake": {
		"name": "Brake",
		"line": "Stops Bob dead. Costs juice: the faster he was, the more.",
		"uses": -1,
		"unlock": "superposition",
		"section": "Mechanics",
		"cost": "costs juice",
		"film": "whoosh, skrrt, stop.",
	},
	"flip": {
		"name": "Flip charge",
		"line": "Plus becomes minus, minus becomes plus. Only when charged, twice per try.",
		"uses": 2,
		"unlock": "induction",
		"section": "Electricity and magnetism",
		"cost": "2 per try",
		"film": "plus, zap, minus.",
	},
	"alpha": {
		"name": "Alpha kick",
		"line": "Bob spits out an alpha particle and recoils the other way. Three unstable nuclei per try.",
		"uses": 3,
		"unlock": "half_life",
		"section": "Radioactivity",
		"cost": "3 per try",
		"film": "aim, ptoo, zoom.",
	},
	"hum": {
		"name": "Hum",
		"line": "Bob hums a ring at his own beat. Gates and swings nearby join in. Costs a little juice.",
		"uses": -1,
		"unlock": "interference",
		"section": "Oscillations and waves",
		"cost": "costs juice",
		"film": "mmmm, the gate swings open.",
	},
	"glow": {
		"name": "Glow",
		"line": "Bob shines for two seconds and wakes the sleeping lamps around him. Costs juice.",
		"uses": -1,
		"unlock": "dispersion",
		"section": "Light",
		"cost": "costs juice",
		"film": "glow, ding, the lamp wakes.",
	},
	"pebble": {
		"name": "Pebble",
		"line": "Bob throws a pebble where the stick points and recoils the other way. Three per try.",
		"uses": 3,
		"unlock": "glancing_collisions",
		"section": "Momentum",
		"cost": "3 per try",
		"film": "aim, throw, Bob drifts back.",
	},
	"warm": {
		"name": "Warm up",
		"line": "Bob warms the gas zone he is in, like a tiny stove. Costs juice.",
		"uses": -1,
		"unlock": "second_law",
		"section": "Heat",
		"cost": "costs juice",
		"film": "the gas jiggles, the lid rises.",
	},
}


## The rest of the roadmap (docs/design/abilities.md), not built yet: the
## settings card shows them greyed out, without a description, so the
## player knows there is more to come.
const PLANNED := [
	{"id": "body", "section": "3D"},
]

## Which module a replay ability needs to be any use (for_play prefers it).
const NEEDS_MODULE := {
	"flip": "em", "alpha": "nuclear", "hum": "wave", "glow": "optics", "pebble": "momentum", "warm": "thermo",
}


## Short line for the briefing box: needed here or only a shortcut.
static func brief_line(level: LevelData) -> String:
	var own := level.line("ability", "")
	if own != "":
		return own
	return "Needed here." if level.ability_needed else "Optional: a shortcut, maybe a star."


## The abilities that became new between two sets of known physics (the
## unlock moment on the result card).
static func newly_unlocked(before: PackedStringArray, after: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var had := unlocked(before)
	for id in unlocked(after):
		if not had.has(id):
			out.append(id)
	return out


static func is_known(id: String) -> bool:
	return ALL.has(id)


## The abilities a player may use in a level: allowed there and unlocked.
static func usable(level: LevelData, physics_known: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in level.abilities:
		if ALL.has(id) and physics_known.has(str(ALL[id].unlock)):
			out.append(id)
	return out


## Every ability unlocked so far (for the menu's form card, say).
static func unlocked(physics_known: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in ALL:
		if physics_known.has(str(ALL[id].unlock)):
			out.append(id)
	return out


## The abilities for one try. A level Bob has already won is a playground:
## besides its own, he may bring along what he has unlocked since (the
## trophies live there). One button, so one ability: the level's own,
## else the one made for one of its modules (Flip charge where there is
## charge, Glow where there is light, ...), else Brake.
static func for_play(level: LevelData, physics_known: PackedStringArray, replay: bool) -> PackedStringArray:
	var own := usable(level, physics_known)
	if not own.is_empty() or not replay:
		return own
	var have := unlocked(physics_known)
	for id: String in NEEDS_MODULE:
		if have.has(id) and level.modules.has(NEEDS_MODULE[id]):
			return PackedStringArray([id])
	if have.has("brake"):
		return PackedStringArray(["brake"])
	return own
