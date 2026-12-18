class_name ArcadeScore
extends RefCounted
## Bob on the Homeserver arcade leaderboard: after a win or a new trophy the
## web build sends the player's score (Trophies.score: levels won plus
## trophy points) to /api/scores as game "bob". Logged-in players get a
## leaderboard entry; guests get a 401 nobody sees. A beacon, because it
## needs no JavaScript eval (CSP), never blocks the game and keeps failed
## requests out of the console.

const GAME := "bob"
const URL := "/api/scores"

static var _sent := -1


static func submit(score: int) -> bool:
	# Admin runs (?dev=1, every level open) stay off the leaderboard.
	if not OS.has_feature("web") or score <= _sent or score <= 0 or LevelCatalog.dev_mode():
		return false
	var nav = JavaScriptBridge.get_interface("navigator")
	if nav == null:
		return false
	_sent = score
	nav.sendBeacon(URL, JSON.stringify({"game": GAME, "score": score}))
	return true
