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
