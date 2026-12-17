class_name Abilities
extends RefCounted
## Bob's abilities (docs/design/abilities.md): one per big section of the
## game, fired with the ability button (keyboard E or Shift, gamepad X)
## in levels that allow it (rules.abilities). Each unlocks once Bob knows
## the concept that the last chapter of its section teaches, so it lives
## in the saved progress for free.
##
## Only the abilities listed here are built; the design doc has the rest.

const ALL := {
	"brake": {
		"name": "Brake",
		"line": "Stops Bob dead. Costs juice: the faster he was, the more.",
		"chip": "Ability: Brake (costs juice)",
		"uses": -1,
		"unlock": "fields",
		"section": "Mechanics",
	},
	"flip": {
		"name": "Flip charge",
		"line": "Plus becomes minus, minus becomes plus. Only when charged, twice per try.",
		"chip": "Ability: Flip charge (2 per try)",
		"uses": 2,
		"unlock": "induction",
		"section": "Electricity and magnetism",
	},
}


## The rest of the roadmap (docs/design/abilities.md), not built yet: the
## settings card shows them greyed out, without a description, so the
## player knows there is more to come.
const PLANNED := [
	{"id": "alpha", "section": "Radioactivity"},
	{"id": "hum", "section": "Oscillations and waves"},
	{"id": "glow", "section": "Light"},
	{"id": "pebble", "section": "Momentum"},
	{"id": "warm", "section": "Heat"},
	{"id": "body", "section": "3D"},
]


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
## else Flip charge where there is charge, else Brake.
static func for_play(level: LevelData, physics_known: PackedStringArray, replay: bool) -> PackedStringArray:
	var own := usable(level, physics_known)
	if not own.is_empty() or not replay:
		return own
	var have := unlocked(physics_known)
	if have.has("flip") and level.modules.has("em"):
		return PackedStringArray(["flip"])
	if have.has("brake"):
		return PackedStringArray(["brake"])
	return own
