class_name TrophyWatcher
extends RefCounted
## Watches one level being played and decides when a trophy is won
## (Trophies). Also reports "moments": little surprise effects the level
## screen draws even when the trophy is long won (Bob dozing off, Bob
## looking down after braking in mid-air, ...).
##
## Pure logic: the level screen feeds it events, the tests can too.

const NAP_SECONDS := 15.0
const LOOK_DOWN_HEIGHT := 2.0
const PARK_WINDOW := 1.0
const HURRY_SECONDS := 2.0
const FRUGAL := 0.5
const LAST_DROP := 0.02
const PHOTO_FINISH := 0.3

var model: ProgressModel
var session: LevelSession
## Bob has won this level before (replays allow every ability).
var replay := false
## Effects to draw, oldest first: "zzz", "look_down", "park", "swirl", "skid".
var moments := PackedStringArray()

var _napped := false
var _loops := 0
var _brake_at := -10.0


func _init(p_model: ProgressModel, p_session: LevelSession, p_replay := false) -> void:
	model = p_model
	session = p_session
	replay = p_replay


## A new try of the same level.
func restart() -> void:
	if session.state == LevelSession.State.PLAYING and session.has_pushed:
		model.stats["streak"] = 0
	_napped = false
	_loops = 0
	_brake_at = -10.0


## Every frame while playing. Returns new trophy ids.
func tick() -> PackedStringArray:
	if not _napped and not session.has_pushed and session.state == LevelSession.State.PLAYING \
			and session.elapsed >= NAP_SECONDS:
		_napped = true
		moments.append("zzz")
		return Trophies.award(model, "nap")
	return PackedStringArray()


## After the ability fired (it did something).
func ability_used(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	match id:
		"brake":
			_brake_at = session.elapsed
			moments.append("skid")
			out.append_array(Trophies.award(model, "skid"))
			var g := session.kernel.world.gravity
			if g.length() > 0.1 and session.bob.position.y - session.level.bob_start.y > LOOK_DOWN_HEIGHT:
				moments.append("look_down")
				out.append_array(Trophies.award(model, "look_down"))
		"flip":
			var charge := session.em()
			if charge != null and absf(charge.b_field(session.bob.position)) > 0.0:
				moments.append("swirl")
				out.append_array(Trophies.award(model, "contrarian"))
	return out


## Bob swung all the way round (pendulum loop).
func looped() -> PackedStringArray:
	_loops += 1
	return Trophies.award(model, "loops") if _loops >= 3 else PackedStringArray()


## The level was won. Call before GameProgress records the win.
func won() -> PackedStringArray:
	var out := PackedStringArray()
	var add := func(id: String): out.append_array(Trophies.award(model, id))
	add.call("first_win")
	if model.is_completed(session.level.id):
		add.call("deja_vu")
	if session.elapsed - _brake_at <= PARK_WINDOW:
		moments.append("park")
		add.call("parked")
	if session.elapsed < HURRY_SECONDS:
		add.call("hurry")
	if session.level.has_limited_fuel() and not session.throws_pebbles() and session.has_pushed:
		var left := session.fuel_fraction()
		if left > FRUGAL:
			add.call("frugal")
		if left < LAST_DROP:
			add.call("last_drop")
	if session.level.time_limit > 0.0 and session.level.time_limit - session.elapsed < PHOTO_FINISH:
		add.call("photo_finish")
	var streak := model.bump("streak")
	if streak >= 5:
		add.call("streak5")
	if streak >= 25:
		add.call("streak25")
	return out


## The level was lost.
func lost() -> PackedStringArray:
	model.stats["streak"] = 0
	if session.fail_reason == "hazard" and model.bump("hazard_losses") >= 10:
		return Trophies.award(model, "ouch")
	return PackedStringArray()
