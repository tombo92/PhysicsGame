class_name StoryEM
extends RefCounted
## Intro scenes for chapters 5-7 (charge, magnetism, radioactivity), drawn
## on a StoryIntro's stage. Kept apart from story_intro.gd, like
## StoryLight. Bob's radius is 0.55 u.

const SCENES := ["rub", "cling", "push", "plates", "drain",
	"dots", "curl", "circle", "loop",
	"lump", "halve", "rays", "clock"]


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	var g := o._stage
	match scene:
		"rub":
			var x := c.x + u * (-3.0 + fposmod(t * 1.2, 6.0))
			g.draw_rect(Rect2(Vector2(c.x - u * 1.2, c.y + u * 0.55), Vector2(u * 2.4, u * 0.35)), Color(EMView.WOOL, 0.5))
			var on := x > c.x - u * 1.2
			o._bob(Vector2(x, c.y), u, Vector2(1, 0), "wow" if on and x < c.x + u * 1.5 else "normal")
			if on:
				_badge(g, Vector2(x, c.y - u * 1.0), u, -1.0)
		"cling":
			var k := clampf(t / 2.5, 0.0, 1.0)
			var ball := c + Vector2(u * 2.5, -u * 1.5)
			_ball(g, ball, u, 1.0)
			var p := c + Vector2(-u * 2.5, u * 1.0)
			p = p.lerp(ball - Vector2(u * 0.9, -u * 0.6), k * k)
			o._bob(p, u, (ball - p).normalized(), "happy" if k >= 1.0 else "normal")
			_badge(g, p + Vector2(0, -u * 1.0), u, -1.0)
		"push":
			var gap := u * (1.4 + 1.6 * clampf(t / 1.5, 0.0, 1.0))
			_ball(g, c + Vector2(-gap, 0), u, 1.0)
			_ball(g, c + Vector2(gap, 0), u, 1.0)
			UiKit.draw_arrow(g, c + Vector2(-gap - u * 0.6, 0), c + Vector2(-gap - u * 1.4, 0), Color(EMView.PLUS, 0.8), 3.0)
			UiKit.draw_arrow(g, c + Vector2(gap + u * 0.6, 0), c + Vector2(gap + u * 1.4, 0), Color(EMView.PLUS, 0.8), 3.0)
			o._bob(c + Vector2(0, u * 1.6), u, Vector2(0, -1), "wow")
		"plates":
			var top := c.y - u * 1.8
			var bot := c.y + u * 1.8
			g.draw_rect(Rect2(Vector2(c.x - u * 3.0, top - 6.0), Vector2(u * 6.0, 6.0)), EMView.PLUS)
			g.draw_rect(Rect2(Vector2(c.x - u * 3.0, bot), Vector2(u * 6.0, 6.0)), EMView.MINUS)
			for i in 5:
				var x := c.x + u * (-2.4 + 1.2 * i)
				var y := top + fposmod(t * u + i * u * 0.5, bot - top)
				UiKit.draw_arrow(g, Vector2(x, y - 6.0), Vector2(x, y + 6.0), Color(Palette.FIELD, 0.5), 2.0)
			var p := c + Vector2(u * sin(t * 0.6) * 2.0, 0)
			o._bob(p, u, Vector2(1, 0), "happy")
			_badge(g, p + Vector2(0, -u * 1.0), u, -1.0)
		"drain":
			g.draw_rect(Rect2(Vector2(c.x - u * 1.5, c.y + u * 0.55), Vector2(u * 3.0, u * 0.3)), EMView.GROUND)
			var k := clampf(t / 2.0, 0.0, 1.0)
			for i in 4:
				var y := c.y + u * (0.9 + 0.35 * i)
				g.draw_line(Vector2(c.x - u * (1.0 - 0.25 * i), y), Vector2(c.x + u * (1.0 - 0.25 * i), y),
					Color(EMView.GROUND, 0.8), 2.0)
			o._bob(c, u, Vector2(0, 0.4), "sleep" if k >= 1.0 else "normal")
			if k < 1.0:
				_badge(g, c + Vector2(0, -u * 1.0), u * (1.0 - k * 0.6), 1.0)
		"dots", "curl", "circle":
			_dots(g, c, u, t)
			var r := u * (1.6 if scene != "circle" else 1.2 + 0.8 * (0.5 + 0.5 * sin(t * 0.5)))
			var a := t * (0.0 if scene == "dots" else -1.6)
			var p := c + Vector2.from_angle(a) * r if scene != "dots" else c
			o._bob(p, u * 0.8, Vector2.from_angle(a - PI * 0.5), "normal" if scene == "dots" else "wow")
			if scene != "dots":
				var inward := (c - p).normalized()
				UiKit.draw_arrow(g, p + inward * u * 0.6, p + inward * u * 1.3, Color(EMView.MAGNET, 0.9), 3.0)
		"loop":
			var x := c.x + u * (-3.5 + fposmod(t * 2.5, 7.0))
			var lit := absf(x - c.x) < u * 0.8
			var col := Color(EMView.WIRE, 1.0 if lit else 0.5)
			var pts := PackedVector2Array()
			for i in 25:
				pts.append(c + Vector2(cos(TAU * i / 24.0) * u * 0.5, sin(TAU * i / 24.0) * u * 1.4))
			g.draw_polyline(pts, col, 3.0, true)
			if lit:
				UiKit.draw_glow(g, c, u * 2.0, Color(EMView.WIRE, 0.35))
			o._bob(Vector2(x, c.y), u * 0.8, Vector2(1, 0), "wow" if lit else "normal")
			_badge(g, Vector2(x, c.y - u * 0.9), u * 0.8, 1.0)
		"lump", "halve", "clock":
			var n := 64
			var left := n
			if scene != "lump":
				left = int(ceil(n * pow(0.5, fposmod(t, 6.0) / 1.5)))
			else:
				left = n - int(fposmod(t * 2.0, 3.0))
			for k in n:
				var rank := posmod(k * 37 + 11, n)
				var p := c + Vector2((k % 8 - 3.5) * u * 0.42, (k / 8 - 3.5) * u * 0.42 - u * 0.5)
				if rank < left:
					g.draw_circle(p + Vector2(sin(t * 9.0 + k), cos(t * 7.0 + k)) * 1.0, 3.5, Color(NuclearView.NUCLEUS, 0.85))
				else:
					g.draw_circle(p, 2.0, Color(Palette.TEXT_FAINT, 0.4))
			o._bob(c + Vector2(u * 3.2, u * 1.0), u, Vector2(-1, -0.4), "wow" if scene == "halve" else "normal")
			if scene != "lump":
				var font := UiKit.font(700)
				g.draw_string(font, c + Vector2(-u * 1.5, u * 2.6), "%d left" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
					NuclearView.NUCLEUS)
		"rays":
			var kinds := ["alpha", "beta", "gamma"]
			var mats := ["paper", "aluminium", "lead"]
			for i in 3:
				var y := c.y + u * (i - 1) * 1.3
				var a := Vector2(c.x - u * 3.5, y)
				var stop := c.x + u * (-1.0 + 1.3 * i)
				var col: Color = NuclearView.RAY[kinds[i]]
				var d := fposmod(t * u * 3.0, u * 0.6)
				while a.x + d < stop:
					g.draw_circle(Vector2(a.x + d, y), 3.0, col)
					d += u * 0.6
				g.draw_rect(Rect2(Vector2(stop, y - u * 0.45), Vector2(u * 0.18, u * 0.9)), NuclearView.MATERIAL[mats[i]])
			o._bob(c + Vector2(u * 3.4, 0), u, Vector2(-1, 0), "normal")


static func _ball(g: CanvasItem, p: Vector2, u: float, q: float) -> void:
	var col := EMView.sign_colour(q)
	UiKit.draw_glow(g, p, u * 1.4, Color(col, 0.3))
	g.draw_circle(p, u * 0.5, Palette.PANEL_HI)
	g.draw_arc(p, u * 0.5, 0, TAU, 28, col, 3.0, true)
	EMView._sign(g, p, u * 0.25, q, col)


static func _badge(g: CanvasItem, p: Vector2, u: float, q: float) -> void:
	var col := EMView.sign_colour(q)
	g.draw_circle(p, u * 0.25, Color(Palette.PANEL, 0.95))
	g.draw_arc(p, u * 0.25, 0, TAU, 20, col, 2.0, true)
	EMView._sign(g, p, u * 0.13, q, col)


static func _dots(g: CanvasItem, c: Vector2, u: float, t: float) -> void:
	for i in range(-4, 5):
		for j in range(-2, 3):
			var p := c + Vector2(i, j) * u * 0.9
			var a := 0.25 + 0.15 * sin(t * 2.0 + i + j)
			g.draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), Color(EMView.MAGNET, a), 2.0, true)
			g.draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), Color(EMView.MAGNET, a), 2.0, true)
