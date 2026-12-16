class_name EasterEggs
extends RefCounted
## Rare little jokes. The title screen may play one (sneeze, apple,
## ghost) after the player has idled there for a few seconds: 3 % per
## visit, at most one per session, never before the first level is won.
## Date eggs: a Santa hat on Bob from 1 to 26 December (everywhere he is
## drawn), a line on Pi Day. Input always wins: a tap ends an egg at once.
## The web loading screen has its own (tools/web_shell.html).
##
## Testing: /game/bob?egg=hat|sneeze|apple|ghost|pi (web) or
## `godot --path godot -- egg=apple` forces one.

const MENU_EGGS := ["sneeze", "apple", "ghost"]
const CHANCE := 0.03
const LINES := {
	"sneeze": "Bob sneezed. Bob moved backwards. Newton is not surprised.",
	"apple": "An apple fell on Bob. Bob discovered gravity. Again.",
	"ghost": "Bob is here. Bob is also there. Bob refuses to elaborate.",
	"pi": "It is Pi Day. Bob is not round. Bob celebrates anyway.",
}
const DURATION := {"sneeze": 1.6, "apple": 2.2, "ghost": 1.8, "pi": 0.0}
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


static func santa_season(date: Dictionary = Time.get_date_dict_from_system()) -> bool:
	return (int(date.month) == 12 and int(date.day) <= 26) or forced() == "hat"


static func pi_day(date: Dictionary = Time.get_date_dict_from_system()) -> bool:
	return (int(date.month) == 3 and int(date.day) == 14) or forced() == "pi"


## Which egg the title screen plays now, or "". `roll` is a random 0..1,
## `veteran` whether the player has won a level yet.
static func pick_menu_egg(roll: float, pick: float, veteran: bool) -> String:
	var f := forced()
	if f in MENU_EGGS:
		return "" if used else f
	if used or not veteran or roll >= CHANCE:
		return ""
	return MENU_EGGS[clampi(int(pick * MENU_EGGS.size()), 0, MENU_EGGS.size() - 1)]


## Draw the title screen's Bob during an egg; `k` is seconds into it.
static func draw_menu_egg(c: CanvasItem, p: Vector2, r: float, k: float, egg: String) -> void:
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
	UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.14))
	UiKit.draw_bob(c, p, r, look, stretch, mood, 1.2)


static func _apple(c: CanvasItem, p: Vector2, r: float) -> void:
	c.draw_line(p - Vector2(0, r * 0.8), p - Vector2(-r * 0.2, r * 1.4), Color("7a5a3a"), 2.0, true)
	c.draw_circle(p + Vector2(r * 0.3, -r * 1.1), r * 0.3, Palette.GOAL)
	c.draw_circle(p, r, Color("e5484d"))
	c.draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.5))


## A Santa hat on Bob (December). Called by UiKit.draw_bob.
static func draw_hat(ci: CanvasItem, p: Vector2, r: float) -> void:
	ci.draw_set_transform(p, -0.12, Vector2.ONE)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.62, -r * 0.6), Vector2(r * 0.62, -r * 0.6),
		Vector2(r * 0.55, -r * 1.05), Vector2(r * 0.95, -r * 1.35), Vector2(r * 0.15, -r * 1.3)]), Color("d93a4a"))
	ci.draw_rect(Rect2(-r * 0.72, -r * 0.76, r * 1.44, r * 0.3), Palette.BOB)
	ci.draw_circle(Vector2(r * 0.97, -r * 1.37), r * 0.18, Palette.BOB)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
