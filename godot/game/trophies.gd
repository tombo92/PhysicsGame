class_name Trophies
extends RefCounted
## Bob's trophies (docs/design/settings-trophies.md): little surprises for
## playing differently, mostly in levels Bob has already won, where he may
## use every ability he has unlocked. Some come by themselves, a few take
## real skill. Secret ones show "???" until won.
##
## The catalogue is data; TrophyWatcher decides when one is won, and
## ProgressModel keeps them.

## Arcade points per tier (Arcade leaderboard, see score()).
const POINTS := {"bronze": 50, "silver": 150, "gold": 400, "platinum": 1000}
const TIER_COLOR := {"bronze": Color("d39a62"), "silver": Color("c9d3e0"), "gold": Color("ffd166"),
		"platinum": Color("9ee8ff")}
## Points per level won, for the arcade score.
const LEVEL_POINTS := 100

const ALL := {
	"first_win": {"name": "Bob Did a Thing", "line": "Win your first level.", "tier": "bronze"},
	"deja_vu": {"name": "Deja Vu", "line": "Win a level you have already won.", "tier": "bronze"},
	"nap": {"name": "Power Nap", "line": "Leave Bob alone in a level for 15 seconds.", "tier": "bronze"},
	"skid": {"name": "Skid Mark", "line": "Use the brake for the first time.", "tier": "bronze"},
	"ouch": {"name": "Ouch Times Ten", "line": "Run into something sharp 10 times.", "tier": "bronze"},
	"egg": {"name": "Did You See That?", "line": "Catch Bob doing something odd on the title screen.",
			"tier": "bronze", "secret": true},
	"look_down": {"name": "Don't Look Down", "line": "Brake in mid-air, high above where Bob started.",
			"tier": "silver"},
	"parked": {"name": "Parallel Parking", "line": "Brake and come to rest right on the flag.", "tier": "silver"},
	"contrarian": {"name": "Contrarian", "line": "Flip your charge inside a magnet and curl the other way.",
			"tier": "silver"},
	"frugal": {"name": "Penny Pincher", "line": "Win with more than half of the juice left.", "tier": "silver"},
	"hurry": {"name": "In a Hurry", "line": "Win a level in under 2 seconds.", "tier": "silver"},
	"loops": {"name": "Loop-de-Loop-de-Loop", "line": "Swing all the way round 3 times in one try.",
			"tier": "gold"},
	"last_drop": {"name": "Last Drop", "line": "Win with less than 2 % of the juice left.", "tier": "gold"},
	"photo_finish": {"name": "Photo Finish", "line": "Earn a clock star with less than 0.3 s to spare.",
			"tier": "gold", "secret": true},
	"streak5": {"name": "Hot Streak", "line": "Win 5 levels in a row without failing or restarting.",
			"tier": "gold"},
	"streak25": {"name": "Unstoppable", "line": "Win 25 levels in a row without failing or restarting.",
			"tier": "platinum"},
	"all": {"name": "Bob the Great", "line": "Collect every other trophy.", "tier": "platinum"},
}


static func is_secret(id: String) -> bool:
	return bool(ALL[id].get("secret", false))


static func tier_of(id: String) -> String:
	return str(ALL[id].tier)


## The arcade score: levels won plus trophy points. Only grows, so the
## leaderboard's "best" is simply the latest.
static func score(model: ProgressModel) -> int:
	var s := model.completed.size() * LEVEL_POINTS
	for id in model.trophies:
		if ALL.has(id):
			s += int(POINTS[tier_of(id)])
	return s


## Award a trophy and, once every other one is there, the last one.
## Returns the ids that are new.
static func award(model: ProgressModel, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not ALL.has(id) or not model.award(id):
		return out
	out.append(id)
	for other: String in ALL:
		if other != "all" and not model.has_trophy(other):
			return out
	if model.award("all"):
		out.append("all")
	return out
