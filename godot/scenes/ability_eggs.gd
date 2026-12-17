class_name AbilityEggs
extends RefCounted
## The title screen's ability eggs (EasterEggs.ABILITY_EGGS): Bob shows off
## one ability, or the one that is coming. draw() paints the props and
## returns Bob's pose {p, look, stretch, mood}; EasterEggs draws Bob.

const MINUS := Color("8fc3ff")
const PLUS := Color("ffb37a")


static func draw(c: CanvasItem, p: Vector2, r: float, k: float, egg: String) -> Dictionary:
	var pose := {"p": p, "look": Vector2.ZERO, "stretch": Vector2.ZERO, "mood": "normal"}
	var dur: float = EasterEggs.DURATION.get(egg, 2.0)
	var u := clampf(k / dur, 0.0, 1.0)
	match egg:
		"skid":
			# Zooms in from the left, skids to a stop, dust behind.
			var s := clampf(k / 0.7, 0.0, 1.0)
			pose.p = p + Vector2(-r * 6.0 * (1.0 - s) * (1.0 - s), 0)
			pose.stretch = Vector2(1, 0) * 0.2 * (1.0 - s)
			pose.mood = "wow" if s < 1.0 else "happy"
			pose.look = Vector2(1, 0)
			for i in 6:
				var a := clampf((k - 0.25 - i * 0.07) / 0.9, 0.0, 1.0)
				if a > 0.0 and a < 1.0:
					var q: Vector2 = pose.p + Vector2(-r * (0.8 + i * 0.5), r * 0.8 - a * r * 0.6)
					c.draw_circle(q, r * 0.18 * (1.0 + a), Color(Palette.TEXT_DIM, 0.6 * (1.0 - a)))
		"flip":
			# A charge badge above Bob turns over: plus, minus, plus.
			var turn := cos(u * TAU)
			var col := PLUS if fmod(u * 2.0 + 0.25, 2.0) < 1.0 else MINUS
			var b := p + Vector2(0, -r * 2.4)
			var w := r * 0.55 * absf(turn)
			c.draw_circle(b, r * 0.75, Color(col, 0.25))
			c.draw_line(b - Vector2(w, 0), b + Vector2(w, 0), col, 4.5)
			if col == PLUS:
				c.draw_line(b - Vector2(0, r * 0.55), b + Vector2(0, r * 0.55), col, 4.5 * absf(turn))
			pose.look = Vector2(0, -1)
			pose.mood = "wow" if absf(turn) < 0.3 else "normal"
		"alpha":
			# Spits a little two-plus-two lump left, recoils right.
			var out := clampf((k - 0.4) / 0.5, 0.0, 1.0)
			var back := clampf((k - 1.0) / 0.7, 0.0, 1.0)
			pose.p = p + Vector2(r * 0.9 * out * (1.0 - back), 0)
			var lump := p + Vector2(-r * (1.0 + 5.0 * out), 0)
			if out > 0.0 and out < 1.0:
				for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					c.draw_circle(lump + q * r * 0.13, r * 0.14, PLUS if q.x * q.y > 0 else Palette.TEXT_DIM)
			pose.mood = "wow" if out > 0.0 and back < 1.0 else "blink"
			pose.look = Vector2(-1, 0)
		"hum":
			for i in 3:
				var a := fmod(u * 3.0 + i / 3.0, 1.0)
				c.draw_arc(p, r * (1.2 + a * 2.5), 0, TAU, 40, Color(Palette.ACCENT, 0.5 * (1.0 - a)), 2.0, true)
			pose.mood = "blink"
			pose.stretch = Vector2(0, 1) * 0.05 * sin(k * 30.0)
		"glow":
			var g := sin(PI * u)
			UiKit.draw_glow(c, p, r * (5.0 + 5.0 * g), Color(Palette.ACCENT, 0.35 * g))
			for i in 12:
				var d := Vector2.from_angle(i * TAU / 12.0 + k)
				c.draw_line(p + d * r * 1.3, p + d * r * (1.3 + 1.2 * g), Color(Palette.ACCENT, 0.7 * g), 2.0, true)
			pose.mood = "happy"
		"pebble":
			# Up it goes, and down, onto his head.
			var t := k - 0.3
			var h := r * 3.2
			var y := h * (1.0 - pow(t / 0.9 - 1.0, 2.0)) if t > 0.0 else 0.0
			var hit := t > 1.8
			if t > 0.0 and not hit:
				c.draw_circle(p + Vector2(0, -r * 1.1 - maxf(y, 0.0)), r * 0.22, Color("9aa3b5"))
			pose.look = Vector2(0, -1)
			pose.mood = "dead" if hit else "wow"
			if hit:
				pose.stretch = Vector2(1, 0) * 0.15
		"warm":
			for i in 3:
				var a := fmod(u * 2.0 + i / 3.0, 1.0)
				var x := (i - 1) * r * 0.6 + sin(a * 8.0 + i) * r * 0.15
				c.draw_circle(p + Vector2(x, -r * (1.2 + a * 2.2)), r * (0.12 + a * 0.2), Color(1, 1, 1, 0.3 * (1.0 - a)))
			UiKit.draw_glow(c, p, r * 4.0, Color(Color("ff8a4c"), 0.25 * sin(PI * u)))
			pose.mood = "sleep"
	return pose
