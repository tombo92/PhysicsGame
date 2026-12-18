class_name EasterEggs
extends RefCounted
## Rare little jokes. The title screen may play one (sneeze, apple,
## ghost) after the player has idled there for a few seconds: 3 % per
## visit, at most one per session, never before the first level is won.
## Date eggs, every Bob in costume (everywhere he is drawn) plus a line on
## the title screen: Santa hat 1-26 December, bunny ears Good Friday to
## Easter Monday, hearts on Valentine's Day, a witch hat on Halloween,
## and a line on Pi Day. Input always wins: a tap ends an egg at once.
## The web loading screen has its own (tools/web_shell.html).
##
## Testing: /game/bob?egg=<name> (web, any key of LINES except the dates) or
## `godot --path godot -- egg=apple` forces one.

const MENU_EGGS := ["sneeze", "apple", "ghost"]
## One egg per ability (docs/design/abilities.md), in the pool once Bob
## knows the concept that ends its section, even before the ability is
## built: a teaser of what is coming.
const ABILITY_EGGS := {
	"skid": "superposition", "flip": "induction", "alpha": "half_life", "hum": "interference",
	"glow": "dispersion", "pebble": "glancing_collisions", "warm": "second_law",
}
const CHANCE := 0.03
const LINES := {
	"sneeze": "Bob sneezed. Bob moved backwards. Newton is not surprised.",
	"apple": "An apple fell on Bob. Bob discovered gravity. Again.",
	"ghost": "Bob is here. Bob is also there. Bob refuses to elaborate.",
	"pi": "It is Pi Day. Bob is not round. Bob celebrates anyway.",
	"easter": "Bob was asked to hide eggs. Bob is a point. Nobody will ever find them.",
	"valentine": "Bob has feelings. They are vectors. They point at you.",
	"halloween": "Bob is a witch tonight. Gravity has been informed.",
	"skid": "Bob tried the brake indoors. The carpet has questions.",
	"flip": "Bob flipped his charge. He is now a different kind of positive.",
	"alpha": "Bob spat out an alpha particle. Bob apologises. The paper does not.",
	"hum": "Bob is humming at his own frequency. The furniture joins in.",
	"glow": "Bob glows. Not from radiation. Probably.",
	"pebble": "Bob threw a pebble straight up. Momentum came back for him.",
	"warm": "Bob is warming up. Entropy sends its regards.",
}
const DURATION := {"sneeze": 1.6, "apple": 2.2, "ghost": 1.8, "pi": 0.0, "skid": 2.0, "flip": 1.8,
		"alpha": 1.8, "hum": 2.2, "glow": 2.0, "pebble": 2.2, "warm": 2.4}
## How long an egg's line stays on the "Current form" card.
const LINE_SECONDS := 3.5

static var used := false
static var _forced = null


## The egg asked for in the URL (?egg=...) or on the command line (egg=...).
static func forced() -> String:
	if _forced == null:
		_forced = ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("egg="):
				_forced = a.substr(4)
		if OS.has_feature("web"):
			var loc = JavaScriptBridge.get_interface("location")
			if loc != null:
				var m := RegEx.create_from_string("[?&]egg=([a-z]+)").search(str(loc.search))
				if m != null:
					_forced = m.get_string(1)
	return _forced


## Today's costume: "hat", "easter", "valentine", "halloween" or "".
static func costume(date: Dictionary = Time.get_date_dict_from_system()) -> String:
	var f := forced()
	if f in ["hat", "easter", "valentine", "halloween"]:
		return f
	var m := int(date.month)
	var d := int(date.day)
	if m == 12 and d <= 26:
		return "hat"
	if m == 2 and d == 14:
		return "valentine"
	if m == 10 and d == 31:
		return "halloween"
	var e := easter_sunday(int(date.get("year", 2000)))
	var off := _day_number(int(date.get("year", 2000)), m, d) - _day_number(int(date.get("year", 2000)), e.month, e.day)
	if off >= -2 and off <= 1:  # Good Friday to Easter Monday
		return "easter"
	return ""


## The title screen's line for today, or "".
static func date_line(date: Dictionary = Time.get_date_dict_from_system()) -> String:
	if pi_day(date):
		return LINES.pi
	var c := costume(date)
	return LINES.get(c, "")


## Easter Sunday (Gregorian, anonymous algorithm): {month, day}.
static func easter_sunday(y: int) -> Dictionary:
	var a := y % 19
	var b := y / 100
	var c := y % 100
	var h := (19 * a + b - b / 4 - (8 * b + 13) / 25 + 15) % 30
	var l := (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
	var m := (a + 11 * h + 19 * l) / 433
	var month := (h + l - 7 * m + 90) / 25
	return {"month": month, "day": (h + l - 7 * m + 33 * month + 19) % 32}


static func _day_number(y: int, m: int, d: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d}) / 86400)


static func pi_day(date: Dictionary = Time.get_date_dict_from_system()) -> bool:
	return (int(date.month) == 3 and int(date.day) == 14) or forced() == "pi"


## The eggs the title screen may play for a player who knows `known`.
static func menu_pool(known := PackedStringArray()) -> Array:
	var pool := MENU_EGGS.duplicate()
	for egg: String in ABILITY_EGGS:
		if known.has(str(ABILITY_EGGS[egg])):
			pool.append(egg)
	return pool


## Which egg the title screen plays now, or "". `roll` is a random 0..1,
## `veteran` whether the player has won a level yet, `known` what Bob knows
## (ability eggs join the pool).
static func pick_menu_egg(roll: float, pick: float, veteran: bool, known := PackedStringArray()) -> String:
	var f := forced()
	if f in MENU_EGGS or ABILITY_EGGS.has(f):
		return "" if used else f
	if used or not veteran or roll >= CHANCE:
		return ""
	var pool := menu_pool(known)
	return pool[clampi(int(pick * pool.size()), 0, pool.size() - 1)]


## Draw the title screen's Bob during an egg; `k` is seconds into it,
## `form` his body stage (UiKit.FORM_*), the same as on the title screen.
static func draw_menu_egg(c: CanvasItem, p: Vector2, r: float, k: float, egg: String,
		form := UiKit.FORM_DISC) -> void:
	var look := Vector2.ZERO
	var stretch := Vector2.ZERO
	var mood := "normal"
	match egg:
		"sneeze":
			if k < 0.5:  # breathe in...
				stretch = Vector2(0, -1) * 0.15 * (k / 0.5)
				mood = "blink"
			else:  # ...achoo, and the recoil (Newton's third law)
				var out := clampf((k - 0.58) / 0.4, 0.0, 1.0)
				var back := clampf((k - 0.98) / 0.62, 0.0, 1.0)
				p.x -= r * 1.35 * (1.0 - pow(1.0 - out, 3.0)) * (1.0 - back * back * (3.0 - 2.0 * back))
				mood = "wow"
				var puff := clampf((k - 0.5) / 0.6, 0.0, 1.0)
				for i in 5:
					var a := -0.5 + i * 0.25
					var q := p + Vector2(r * 1.1, 0) + Vector2.from_angle(a) * r * 1.6 * puff
					c.draw_circle(q, 3.0 * (1.0 - puff) + 1.0, Color(Palette.TEXT_DIM, 0.8 * (1.0 - puff)))
		"apple":
			var head := p.y - r
			var ar := r * 0.35
			var hit := 0.6
			var ap: Vector2
			if k < hit:
				var s := k / hit
				ap = Vector2(p.x, head - ar - r * 3.5 * (1.0 - s * s))
			else:
				var s := k - hit
				ap = Vector2(p.x + r * 2.2 * s, head - ar - r * (1.6 * s - 2.0 * s * s) * 1.5)
				ap.y = minf(ap.y, p.y + r - ar)
				if s < 0.15:
					stretch = Vector2(1, 0) * 0.25
				mood = "dead" if s < 0.35 else "wow"
				look = Vector2(0, -1)
			_apple(c, ap, ar)
		"ghost":
			var bell := sin(PI * clampf(k / DURATION.ghost, 0.0, 1.0))
			BobForms.ghost_bob(c, p + Vector2(r * 2.0 * bell, -r * 0.2 * bell), r, 0.45 * bell)
			look = Vector2(1, 0)
		_:
			if ABILITY_EGGS.has(egg):
				var pose := AbilityEggs.draw(c, p, r, k, egg)
				p = pose.p
				look = pose.look
				stretch = pose.stretch
				mood = pose.mood
	UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.14))
	UiKit.draw_bob(c, p, r, look, stretch, mood, 1.2, form)


static func _apple(c: CanvasItem, p: Vector2, r: float) -> void:
	c.draw_line(p - Vector2(0, r * 0.8), p - Vector2(-r * 0.2, r * 1.4), Color("7a5a3a"), 2.0, true)
	c.draw_circle(p + Vector2(r * 0.3, -r * 1.1), r * 0.3, Palette.GOAL)
	c.draw_circle(p, r, Color("e5484d"))
	c.draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.5))
