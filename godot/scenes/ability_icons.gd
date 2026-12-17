class_name AbilityIcons
extends RefCounted
## Vector icons for Bob's abilities: the ability button, the settings card
## and the title screen. `s` is the icon's half size, `w` the stroke.


static func draw(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color, w: float) -> void:
	match id:
		"brake":
			# Bob with skid lines behind him: a stop (two bars would read as pause).
			ci.draw_circle(c + Vector2(s * 0.35, 0), s * 0.6, col)
			for k in 3:
				var y := (k - 1) * s * 0.45
				ci.draw_line(c + Vector2(-s * 1.1, y), c + Vector2(-s * 0.4, y), col, w * 0.6)
		"flip":
			# Plus and minus swapping round a circle.
			ci.draw_arc(c, s, PI * 0.1, PI * 0.9, 12, col, w, true)
			ci.draw_arc(c, s, PI * 1.1, PI * 1.9, 12, col, w, true)
			ci.draw_line(c + Vector2(-s * 0.45, 0), c + Vector2(s * 0.45, 0), col, w)
			ci.draw_line(c + Vector2(0, -s * 0.45), c + Vector2(0, s * 0.45), col, w)
		"alpha":
			# Bob spitting a little two-and-two lump backwards.
			ci.draw_circle(c + Vector2(s * 0.4, 0), s * 0.55, col)
			for q in [Vector2(-0.75, -0.18), Vector2(-0.45, -0.18), Vector2(-0.75, 0.18), Vector2(-0.45, 0.18)]:
				ci.draw_circle(c + q * s, s * 0.17, col)
		"hum":
			ci.draw_circle(c, s * 0.3, col)
			for k in 2:
				ci.draw_arc(c, s * (0.6 + k * 0.4), 0, TAU, 24, col, w * 0.55, true)
		"glow":
			ci.draw_circle(c, s * 0.45, col)
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				ci.draw_line(c + d * s * 0.7, c + d * s * 1.05, col, w * 0.55, true)
		"pebble":
			ci.draw_circle(c + Vector2(-s * 0.35, s * 0.1), s * 0.55, col)
			ci.draw_circle(c + Vector2(s * 0.75, -s * 0.45), s * 0.22, col)
			ci.draw_line(c + Vector2(s * 0.2, -s * 0.2), c + Vector2(s * 0.5, -s * 0.35), col, w * 0.5, true)
		"warm":
			ci.draw_circle(c + Vector2(0, s * 0.35), s * 0.5, col)
			for k in 3:
				var x := (k - 1) * s * 0.4
				ci.draw_polyline(PackedVector2Array([c + Vector2(x, -s * 0.3), c + Vector2(x + s * 0.12, -s * 0.6),
						c + Vector2(x - s * 0.08, -s * 0.85), c + Vector2(x + s * 0.05, -s * 1.1)]), col, w * 0.45, true)
		"body":
			# Bob on edge and Bob flat: a thin and a wide ellipse.
			_ellipse(ci, c + Vector2(-s * 0.5, 0), Vector2(s * 0.18, s * 0.75), col, w * 0.55)
			_ellipse(ci, c + Vector2(s * 0.45, 0), Vector2(s * 0.6, s * 0.6), col, w * 0.55)
		_:
			ci.draw_arc(c, s * 0.7, 0, TAU, 20, col, w * 0.6, true)


static func _ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for k in 25:
		var a := k * TAU / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_polyline(pts, col, w, true)
