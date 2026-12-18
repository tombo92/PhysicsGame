class_name BobForms
extends RefCounted
## The title screen's Bob looks like the form he has reached
## (data/concept_graph.json "evolution"), so the picture and the
## "Current form" card say the same thing. Each form gets one small idea:
##   point_bob              sits there. No arrows, no plans.
##   moving_bob             drifts, with his velocity arrow
##   force_aware_bob        velocity and acceleration orbit him (smug)
##   energy_aware_bob       bounces; a little budget bar trades height for speed
##   field_interacting_bob  field lines lean in on him from all sides
##   charged_bob            wears his plus; a little minus circles in, pulled closer
##   wave_bob               wobbles and sends out rings
##   luminous_bob           is a light source: slow rays in every colour
##   social_bob             Rob drifts round him; they bump, and swap who moves
##   warm_bob               a warm aura that breathes; he jiggles, gas buzzes round
##   swift_bob              zips to and fro, flatter when fast, speed streaks
##   quantum_bob            is also, faintly, somewhere else
##   theoretical_bob        sits on a symmetry axis with his mirror image
## At t = 0 every form has Bob at the centre (the web loading screen
## hands over there).

const IDS := ["point_bob", "moving_bob", "force_aware_bob", "energy_aware_bob",
	"field_interacting_bob", "charged_bob", "wave_bob", "luminous_bob", "social_bob", "warm_bob",
	"spinning_bob", "swift_bob", "quantum_bob",
	"theoretical_bob"]


## The forms that still live on a line are drawn as the fat dot he starts as.
const DOT_FORMS := ["point_bob", "moving_bob"]


static func draw_hero(c: CanvasItem, center: Vector2, r: float, t: float, form: String) -> void:
	var p := center
	var look := Vector2(sin(t * 0.7), cos(t * 0.9) * 0.4)
	var mood := "blink" if fmod(t, 3.4) < 0.12 else "normal"
	var stretch := Vector2.ZERO
	match form:
		"point_bob":
			p.y += sin(t * 1.2) * 3.0
			look = Vector2.ZERO
			UiKit.draw_glow(c, p, r * 3.5, Color(Palette.BOB_GLOW, 0.1))
		"moving_bob":
			var x := sin(t * 0.8) * r * 1.4
			var v := cos(t * 0.8)
			p += Vector2(x, sin(t * 2.0) * 4.0)
			look = Vector2(signf(v), 0.0)
			UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.12))
			# He lives on a line: the point sits on it, like in the 1D levels.
			c.draw_line(Vector2(center.x - r * 2.4, p.y), Vector2(center.x + r * 2.4, p.y),
					Color(Palette.TEXT_FAINT, 0.5), 2.0, true)
			if absf(v) > 0.2:
				var dir := Vector2(signf(v), 0.0)
				var gap := r * UiKit.POINT_SIZE + 8.0
				UiKit.draw_arrow(c, p + dir * gap, p + dir * (gap + r * absf(v) * 1.3), Palette.VELOCITY, 3.0)
		"energy_aware_bob":
			# A bounce: height is a parabola in each 0.9 s hop, speed its slope.
			var ph := fmod(t, 0.9) / 0.9
			var h := 4.0 * ph * (1.0 - ph)
			p.y -= h * r * 1.3
			var land := 1.0 - clampf(minf(ph, 1.0 - ph) / 0.08, 0.0, 1.0)
			stretch = Vector2(1, 0) * 0.18 * land
			look = Vector2(0.6, 0)
			UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.12))
			c.draw_line(center + Vector2(-r * 1.6, r + 2), center + Vector2(r * 1.6, r + 2),
					Color(Palette.TEXT_FAINT, 0.6), 2.0, true)
			_budget_bar(c, center + Vector2(r * 2.6, r), r, h)
		"field_interacting_bob":
			p.y += sin(t * 2.0) * 5.0
			for i in 8:
				var dir := Vector2.from_angle(TAU * i / 8.0 + t * 0.15)
				var pull := 0.5 + 0.5 * sin(t * 2.2 + i * 0.8)
				UiKit.draw_arrow(c, p + dir * r * 2.9, p + dir * r * (1.55 + 0.25 * (1.0 - pull)),
					Color(Palette.FIELD, 0.3 + 0.35 * pull), 2.5)
			UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.12))
		"charged_bob":
			var orbit := r * (2.6 + 0.6 * sin(t * 0.9))
			var m := p + Vector2.from_angle(t * 1.4) * orbit
			UiKit.draw_glow(c, p, r * 4.0, Color(EMView.PLUS, 0.14))
			UiKit.draw_glow(c, m, r * 1.2, Color(EMView.MINUS, 0.3))
			c.draw_circle(m, r * 0.35, Palette.PANEL_HI)
			c.draw_arc(m, r * 0.35, 0, TAU, 20, EMView.MINUS, 2.0, true)
			EMView._sign(c, m, r * 0.18, -1.0, EMView.MINUS)
			UiKit.draw_arrow(c, m + (p - m).normalized() * r * 0.5, m + (p - m).normalized() * r * 1.1,
				Color(EMView.MINUS, 0.7), 2.0)
			var badge := p + Vector2(0, -r * 1.9)
			c.draw_circle(badge, r * 0.4, Color(Palette.PANEL, 0.95))
			c.draw_arc(badge, r * 0.4, 0, TAU, 20, EMView.PLUS, 2.0, true)
			EMView._sign(c, badge, r * 0.22, 1.0, EMView.PLUS)
			look = (m - p).normalized()
		"wave_bob":
			for i in 3:
				var k := fmod(t * 0.5 + i / 3.0, 1.0)
				c.draw_arc(p, r * (1.2 + k * 2.6), 0.0, TAU, 48, Color(Palette.BOB_GLOW, 0.35 * (1.0 - k)), 2.0, true)
			stretch = Vector2.from_angle(t * 3.0) * 0.12
			UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.12))
		"luminous_bob":
			p.y += sin(t * 1.6) * 4.0
			UiKit.draw_glow(c, p, r * 6.0, Color(Palette.BOB_GLOW, 0.2))
			var n := Palette.SPECTRUM.size()
			for i in 10:
				var a := TAU * i / 10.0 + t * 0.25
				var dir := Vector2.from_angle(a)
				var len := r * (2.2 + 0.5 * sin(t * 2.0 + i))
				var col: Color = Palette.SPECTRUM[i % n]
				c.draw_line(p + dir * r * 1.3, p + dir * len, Color(col, 0.55), 3.0, true)
			look = Vector2(cos(t * 0.5), 0.2)
		"social_bob":
			# Rob slides in and taps Bob: Rob stops, Bob goes. Bob comes back
			# and taps Rob: Bob stops, Rob goes. The arrow is whoever has it.
			var u := fmod(t, 4.0) / 4.0
			var home := r * 1.75
			var rob_x := home
			var bob_x := 0.0
			var dir := 0.0
			if u < 0.25:
				rob_x = lerpf(home + r * 2.0, home, u / 0.25)
				dir = -1.0
			elif u < 0.5:
				bob_x = -r * 1.4 * sin(PI * 0.5 * (u - 0.25) / 0.25)
				dir = -1.0
			elif u < 0.75:
				bob_x = -r * 1.4 * cos(PI * 0.5 * (u - 0.5) / 0.25)
				dir = 1.0
			else:
				rob_x = lerpf(home, home + r * 2.0, (u - 0.75) / 0.25)
				dir = 1.0
			var rob := center + Vector2(rob_x, 0)
			p.x += bob_x
			MomentumView.draw_puck(c, rob, r * 0.75, 1.0, {"face": true}, t)
			var mover := rob if u < 0.25 or u >= 0.75 else p
			var gap := r * (0.85 if mover == rob else 1.1)
			UiKit.draw_arrow(c, mover + Vector2(dir * gap, -r * 1.2), mover + Vector2(dir * (gap + r), -r * 1.2),
				Color(Palette.VELOCITY, 0.8), 3.0)
			UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.12))
			look = (rob - p).normalized()
			if u > 0.25 and u < 0.5:
				mood = "happy"
		"swift_bob":
			# Zips across and back; flatter while fast, with his clock slow.
			var sp := cos(t * 1.3)
			p.x += sin(t * 1.3) * r * 3.0
			stretch = Vector2(0, -0.35 * absf(sp))
			look = Vector2(signf(sp), 0)
			for k in 3:
				var y := p.y + (k - 1) * r * 0.4
				var tail := -signf(sp) * r * (1.4 + 1.2 * absf(sp))
				c.draw_line(Vector2(p.x - signf(sp) * r * 1.1, y), Vector2(p.x + tail, y),
					Color(Palette.VELOCITY, 0.5 * absf(sp)), 3.0, true)
		"spinning_bob":
			var spin := t * 3.0
			UiKit.draw_glow(c, p, r * 4.0, Color(Palette.BOB_GLOW, 0.14))
			for k in 3:
				var a := spin - k * 0.5
				c.draw_arc(p, r * 1.5, a, a + 0.4, 8, Color(Palette.BOB_GLOW, 0.7 - 0.2 * k), 3.0, true)
			var d := Vector2.from_angle(spin)
			c.draw_line(p - d * r * 0.9, p + d * r * 0.9, Color(Palette.BOB_GLOW, 0.8), maxf(2.0, r * 0.16))
		"warm_bob":
			var heat := 0.5 + 0.5 * sin(t * 0.8)
			UiKit.draw_glow(c, p, r * (4.5 + 1.5 * heat), Color(ThermoView.HOT, 0.12 + 0.12 * heat))
			for k in 10:
				var a := TAU * k / 10.0 + t * (0.4 + 0.8 * heat)
				var rr := r * (1.9 + 0.5 * sin(t * (3.0 + k) + k))
				c.draw_circle(p + Vector2.from_angle(a) * rr, 2.5, Color(ThermoView.temp_colour(heat), 0.7))
			p += Vector2(sin(t * 31.0), cos(t * 27.0)) * r * 0.03 * heat
			if heat > 0.8:
				mood = "happy"
		"quantum_bob":
			var ghost := p + Vector2(sin(t * 1.7) * r * 2.2, cos(t * 1.3) * r * 0.6)
			ghost_bob(c, ghost, r * 0.9, 0.3 + 0.12 * sin(t * 9.0))
			UiKit.draw_glow(c, p, r * 5.0, Color(Palette.BOB_GLOW, 0.12))
		"theoretical_bob":
			for y in range(-int(r * 2.4), int(r * 2.4), 10):
				c.draw_line(center + Vector2(0, y), center + Vector2(0, y + 5), Color(Palette.TEXT_FAINT, 0.7), 1.5)
			p.x -= r * 1.4
			var mirror := Vector2(center.x * 2.0 - p.x, p.y)
			ghost_bob(c, mirror, r, 0.45)
		_:  # force_aware_bob, and the fallback for anything new
			p.y += sin(t * 2.0) * 8.0
			UiKit.draw_glow(c, p, 150.0, Color(Palette.BOB_GLOW, 0.14))
			_orbit_arrows(c, p, t)
			if fmod(t, 7.0) > 6.0:
				mood = "happy"  # smug about it
	var worn := UiKit.form_mark
	UiKit.form_mark = form  # the hero shows the form he is introducing
	UiKit.draw_bob(c, p, r, look, stretch, mood, 1.2, form_value(form))
	UiKit.form_mark = worn


## The body stage (UiKit.FORM_*) a form is drawn with.
static func form_value(form: String) -> float:
	return UiKit.FORM_DOT if form in DOT_FORMS else UiKit.FORM_DISC


## Bob's two perception arrows orbit him, like thoughts he is having.
static func _orbit_arrows(c: CanvasItem, p: Vector2, t: float) -> void:
	for i in 2:
		var a := t * 0.9 + PI * i
		var col: Color = Palette.VELOCITY if i == 0 else Palette.ACCELERATION
		var from := p + Vector2.from_angle(a) * 52.0
		var to := p + Vector2.from_angle(a + 0.5) * 52.0
		var mid := p + Vector2.from_angle(a + 0.25) * 52.0
		c.draw_polyline(PackedVector2Array([from, mid, to]), Color(col, 0.75), 3.0, true)
		var tangent := (to - mid).normalized()
		c.draw_colored_polygon(PackedVector2Array([to + tangent * 8.0, to + Vector2(-tangent.y, tangent.x) * 6.0,
			to - Vector2(-tangent.y, tangent.x) * 6.0]), Color(col, 0.75))


## Height (orange) and speed (cyan) share one bar: the total never changes.
static func _budget_bar(c: CanvasItem, foot: Vector2, r: float, height: float) -> void:
	var tall := r * 2.4
	var w := 8.0
	var top := foot - Vector2(0, tall)
	c.draw_rect(Rect2(top - Vector2(w * 0.5, 0), Vector2(w, tall)), Color(Palette.PANEL_EDGE, 0.9), false, 1.5)
	var pe := tall * height
	c.draw_rect(Rect2(foot - Vector2(w * 0.5, pe), Vector2(w, pe)), Color(Palette.ACCELERATION, 0.85))
	c.draw_rect(Rect2(top - Vector2(w * 0.5, 0), Vector2(w, tall - pe)), Color(Palette.VELOCITY, 0.85))


## A see-through Bob (a possibility, a mirror image, a ghost).
static func ghost_bob(c: CanvasItem, p: Vector2, r: float, alpha: float) -> void:
	UiKit.draw_glow(c, p, r * 2.4, Color(Palette.BOB_GLOW, 0.3 * alpha))
	c.draw_circle(p, r, Color(Palette.BOB, alpha))
	for side in [-1.0, 1.0]:
		c.draw_circle(p + Vector2(side * r * 0.36, -r * 0.08), r * 0.13, Color(Palette.BOB_EYE, alpha * 1.4))
