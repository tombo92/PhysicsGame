class_name UiKit
extends RefCounted
## Shared look and feel: the font, the theme, button juice, soft-glow
## textures and how Bob himself is drawn. Everything is built in code so a
## restyle is a diff you can read.

const FONT_PATH := "res://assets/fonts/Fredoka.ttf"

## Font sizes, in logical pixels. The window keeps its short side between
## 520 and 800 logical pixels (see Main), so 22 is ~16 CSS px on a phone.
const SIZE_BODY := 22
const SIZE_SMALL := 17
const SIZE_TITLE := 30
const SIZE_HERO := 96
## Minimum touch target, logical pixels (~44 CSS px on a phone).
const TOUCH := 60.0

## What every Bob wears today: "", "hat", "easter", "valentine",
## "halloween" (see EasterEggs).
static var costume := ""
## Bob's evolution form (concept_graph "evolution" id). From Force-aware Bob
## on, every form leaves one small mark on Bob himself (Tom 2026-12-17), so
## the form shows in the levels too, not only in the menu. "" = none.
static var form_mark := ""
## Forms that have a mark (_draw_trait / _draw_brows). Point and Moving Bob
## are a point: nothing to mark.
const MARKS := ["force_aware_bob", "energy_aware_bob", "field_interacting_bob", "charged_bob", "wave_bob",
	"luminous_bob", "social_bob", "warm_bob", "spinning_bob", "swift_bob", "quantum_bob",
	"theoretical_bob"]
## Seconds for costume animation; < 0 means the real clock (tools pin it).
static var anim_clock := -1.0
static var _fonts := {}
static var _glow: Texture2D
static var _vignette: Texture2D


static func font(weight := 500) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var base: Font = load(FONT_PATH)
	var fv := FontVariation.new()
	fv.base_font = base
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	_fonts[weight] = fv
	return fv


## A white radial blob, opaque in the middle and gone at the edge. Tint it
## with modulate to make any glow.
static func glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		_glow = t
	return _glow


static func vignette_texture() -> Texture2D:
	if _vignette == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.6)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.05, 0.5)
		_vignette = t
	return _vignette


static func draw_glow(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	ci.draw_texture_rect(glow_texture(), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false,
			color)


static func box(bg: Color, radius := 18, border := Color(0, 0, 0, 0), border_w := 0, margin := 16.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.corner_detail = 6
	s.anti_aliasing = true
	if border_w > 0:
		s.border_color = border
		s.set_border_width_all(border_w)
	s.set_content_margin_all(margin)
	return s


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(500)
	t.default_font_size = SIZE_BODY
	t.set_color("font_color", "Label", Palette.TEXT)

	var normal := box(Palette.PANEL_HI, 18, Palette.PANEL_EDGE, 2, 14)
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.shadow_color = Color(0, 0, 0, 0.35)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 3)
	var hover := normal.duplicate()
	hover.bg_color = Palette.PANEL_HI.lightened(0.08)
	hover.border_color = Palette.WALL_EDGE
	var pressed := normal.duplicate()
	pressed.bg_color = Palette.PANEL.darkened(0.1)
	pressed.shadow_size = 2
	pressed.shadow_offset = Vector2(0, 1)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(Palette.PANEL, 0.6)
	disabled.border_color = Color(Palette.PANEL_EDGE, 0.5)
	disabled.shadow_size = 0
	var focus := box(Color(0, 0, 0, 0), 20, Palette.ACCENT, 3, 0)
	focus.draw_center = false
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	for pair in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled],
			["focus", focus], ["hover_pressed", pressed]]:
		t.set_stylebox(pair[0], "Button", pair[1])
	t.set_color("font_color", "Button", Palette.TEXT)
	t.set_color("font_hover_color", "Button", Palette.TEXT)
	t.set_color("font_pressed_color", "Button", Palette.TEXT_DIM)
	t.set_color("font_focus_color", "Button", Palette.TEXT)
	t.set_color("font_hover_pressed_color", "Button", Palette.TEXT_DIM)
	t.set_color("font_disabled_color", "Button", Palette.TEXT_FAINT)
	t.set_font("font", "Button", font(600))

	# The one loud button on a screen: "Play", "Next level".
	t.set_type_variation("PrimaryButton", "Button")
	var p_normal := normal.duplicate()
	p_normal.bg_color = Palette.ACCENT
	p_normal.border_color = Palette.ACCENT.lightened(0.3)
	p_normal.shadow_color = Color(Palette.ACCENT, 0.35)
	p_normal.shadow_size = 14
	p_normal.shadow_offset = Vector2.ZERO
	var p_hover := p_normal.duplicate()
	p_hover.bg_color = Palette.ACCENT.lightened(0.1)
	var p_pressed := p_normal.duplicate()
	p_pressed.bg_color = Palette.ACCENT.darkened(0.15)
	p_pressed.shadow_size = 6
	for pair in [["normal", p_normal], ["hover", p_hover], ["pressed", p_pressed], ["hover_pressed", p_pressed]]:
		t.set_stylebox(pair[0], "PrimaryButton", pair[1])
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "PrimaryButton", Palette.ACCENT_DARK.darkened(0.3))

	# Text-only links.
	t.set_type_variation("TextLink", "Button")
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(10)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(s, "TextLink", empty)
	t.set_color("font_color", "TextLink", Palette.TEXT_DIM)
	t.set_color("font_hover_color", "TextLink", Palette.TEXT)
	t.set_color("font_pressed_color", "TextLink", Palette.ACCENT)
	t.set_font_size("font_size", "TextLink", SIZE_SMALL)
	t.set_font("font", "TextLink", font(500))

	# Thin, rounded scroll bars.
	var grabber := box(Color(1, 1, 1, 0.18), 4, Color(0, 0, 0, 0), 0, 0)
	grabber.content_margin_left = 3
	grabber.content_margin_right = 3
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 3
	track.content_margin_right = 3
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(st, "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("scroll_focus", "VScrollBar", track)
	return t


## Squishy press feedback and a click sound, for any button.
static func juice(b: Button, sound := "tap") -> Button:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func():
		b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(b, "scale", Vector2.ONE, 0.25))
	b.pressed.connect(func(): Sfx.play(sound))
	return b


static func button(text: String, on_press: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, TOUCH)
	b.focus_mode = Control.FOCUS_ALL
	if primary:
		b.theme_type_variation = "PrimaryButton"
	b.pressed.connect(on_press)
	return juice(b)


static func label(text: String, size := SIZE_BODY, color := Palette.TEXT, weight := 500) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if weight != 500:
		l.add_theme_font_override("font", font(weight))
	return l


## Notches, rounded corners and home indicators: the part of the window
## that is safe to put buttons in, as insets in logical pixels (left, top,
## right, bottom). Browsers already keep the page inside the safe area, so
## this only matters for the native phone builds.
static func safe_insets(vp: Viewport) -> Vector4:
	if not OS.has_feature("mobile") or vp == null:
		return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0.0 or win.y <= 0.0:
		return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var k := vp.get_visible_rect().size / win
	return Vector4(safe.position.x * k.x, safe.position.y * k.y,
		maxf(0.0, win.x - safe.end.x) * k.x, maxf(0.0, win.y - safe.end.y) * k.y)


static func apply_safe_margins(m: MarginContainer, base: int) -> void:
	var apply := func():
		var s := safe_insets(m.get_viewport())
		m.add_theme_constant_override("margin_left", base + int(s.x))
		m.add_theme_constant_override("margin_top", base + int(s.y))
		m.add_theme_constant_override("margin_right", base + int(s.z))
		m.add_theme_constant_override("margin_bottom", base + int(s.w))
	m.ready.connect(apply)
	m.resized.connect(apply)
	apply.call()


## Focus only makes sense for keyboards and gamepads; on a phone the ring
## would just follow your thumb around.
static func focus_if_keyboard(c: Control) -> void:
	if c != null and BobInput.last_device != BobInput.Device.POINTER:
		c.call_deferred("grab_focus")


# ── Bob ─────────────────────────────────────────────────────────────────

## Draw Bob: a warm, glowing point with eyes.
##   look     where his eyes point (any length; normalised here)
##   stretch  squash-and-stretch: direction * amount (0 = round)
##   mood     "normal", "happy", "dead", "wow", "sleep", "blink"
## Bob grows with the dimension he lives in. `form` is that dimension, so a
## level's `dimensions` goes straight in and fractions blend smoothly:
##   1  a fat dot: just a point with a glow, no face (chapter 1)
##   2  the round face with eyes (from chapter 2, "Up Is a Thing")
##   3  the face stays the head and a small body grows out underneath it
##      (not used by a level yet; the body is here so 3D needs no new Bob)
## Every Bob is seen from slightly above (TILT): a flat contact shadow lies
## under him, the eyes sit a little low on the head, and the body of the 3D
## Bob hangs from the same "foot" point (see foot_of) so nothing jumps.
const FORM_DOT := 1.0
const FORM_DISC := 2.0
const FORM_BODY := 3.0
## How far the camera looks down: 0 = from the side, 1 = straight from above.
const TILT := 0.28
const EYE_Y := 0.03
## Bob breathes at rest: a slow swell of 2.5 % (period in s, art-style.md says 2-3).
const BREATH_PERIOD := 2.6
## Where the light comes from, in multiples of r (top left, a little above).
const LIGHT := Vector2(-0.3, -0.34)
## Shading steps of the sphere (opaque circles, no alpha seams).
const SHADE_STEPS := 18
## Point Bob's bright core, as a share of the disc he grows into. He is a
## point mass: no size, only light (never under POINT_MIN_PX on screen).
const POINT_SIZE := 0.2
const POINT_MIN_PX := 2.5


## How big Bob's body is drawn for a head radius of 1: a point at FORM_DOT,
## full size from 1.6 on (the face grows in meanwhile).
static func body_scale(form: float) -> float:
	return lerpf(POINT_SIZE, 1.0, smoothstep(1.0, 1.6, form))


## Where the 3D Bob's body touches the ground (and the contact shadow
## lies), for a head of radius r at p.
static func foot_of(p: Vector2, r: float, form := FORM_DISC) -> Vector2:
	return p + Vector2(0, r * (1.04 + 0.72 * clampf(form - FORM_DISC, 0.0, 1.0)))


static func draw_bob(ci: CanvasItem, p: Vector2, r: float, look := Vector2.ZERO,
		stretch := Vector2.ZERO, mood := "normal", glow := 1.0, form := FORM_DISC) -> void:
	# 0 = the dot has no face yet, 1 = the face is all there. The eyes come
	# out of the middle while the dot becomes a disc.
	var fk := smoothstep(1.15, 1.9, form)
	var bk := clampf(form - FORM_DISC, 0.0, 1.0)
	var clock := anim_clock if anim_clock >= 0.0 else Time.get_ticks_msec() / 1000.0
	# Point Bob is a point: a tiny white-hot core in his glow, which swells
	# into the disc while the face comes out. pk = how much point is left.
	var pk := 1.0 - smoothstep(1.0, 1.6, form)
	var rb := maxf(r * body_scale(form), minf(POINT_MIN_PX, r))
	var foot := foot_of(p, rb, form)
	# Resting Bob breathes: the swell keeps his underside on the shadow.
	var amount := clampf(stretch.length(), 0.0, 0.4)
	var breath := sin(clock * TAU / BREATH_PERIOD) * (1.0 - clampf(amount * 8.0, 0.0, 1.0))
	if glow > 0.0:
		var pulse := 1.0 + 0.14 * breath * (1.0 - fk)  # a dot has only its glow to show it lives
		var thick := 1.0 + 0.25 * (1.0 - fk)
		draw_glow(ci, p, r * 5.0, Color(Palette.BOB_GLOW, 0.22 * glow * thick * pulse))
		draw_glow(ci, p, r * 2.4, Color(Palette.BOB_GLOW, 0.45 * glow * thick * pulse))
	if pk < 1.0:
		_draw_contact_shadow(ci, foot, rb * (1.0 + 0.1 * bk), amount, 1.0 - pk)
	if pk > 0.0:
		_draw_twinkle(ci, p, r, pk, clock)
	if bk > 0.0:
		_draw_body(ci, p, rb, bk, clock, stretch)
	var rot := stretch.angle() if amount > 0.001 else 0.0
	var sx := 1.0 + amount
	var sy := 1.0 / sx  # a squashed Bob keeps his volume
	sx *= 1.0 - 0.02 * breath
	sy *= 1.0 + 0.025 * breath
	var bp := p + Vector2(0, rb * (1.0 - sy)) if amount < 0.001 else p
	ci.draw_set_transform(bp, rot, Vector2(sx, sy))
	_draw_sphere(ci, rb, r)
	if form_mark != "" and fk > 0.5:
		_draw_trait(ci, form_mark, rb, r, clock)
	if pk > 0.0:
		ci.draw_circle(Vector2.ZERO, rb * 0.6, Color(1, 1, 1, 0.9 * pk))
	if fk < 1.0 and mood in ["sleep", "dead"]:
		# No face to close or cross out: the dot just dims.
		ci.draw_circle(Vector2.ZERO, rb, Color(Palette.BACKGROUND, 0.4 * (1.0 - fk)))
	elif fk < 1.0 and mood == "happy":
		draw_glow(ci, Vector2.ZERO, rb * 3.2, Color(Palette.BOB_GLOW, 0.3 * (1.0 - fk)))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if fk > 0.02:
		_draw_face(ci, bp, rb * fk, rb, look, mood, fk)
	if form_mark == "force_aware_bob" and fk > 0.5 and mood in ["normal", "blink", "wow"]:
		_draw_brows(ci, bp, rb, look)
	if costume != "" and pk < 0.5:  # a point has nowhere to wear a hat
		var frame := Transform2D(rot, Vector2.ZERO) * Transform2D(0.0, Vector2(sx, sy), 0.0, Vector2.ZERO) \
				* Transform2D(-rot, Vector2.ZERO)
		Costumes.draw(ci, bp, rb, costume, frame, stretch)


## One mark per form, on Bob's own body (origin = his centre, squash frame
## already set), big and plain enough to survive at 11 px. `shown` is the
## on-screen radius: below 14 px the fine lines are dropped.
static func _draw_trait(ci: CanvasItem, id: String, r: float, shown: float, clock: float) -> void:
	var w := maxf(1.2, r * 0.07)
	match id:
		"energy_aware_bob":
			# A tank: amber fills his lower part below the eyes, its level sloshing.
			var tilt := sin(clock * 3.0) * 0.08
			var pts := PackedVector2Array()
			for i in 21:
				pts.append(Vector2.from_angle(lerpf(0.24 + tilt, PI - 0.24 + tilt, i / 20.0)) * r * 0.97)
			ci.draw_colored_polygon(pts, Color(Palette.ACCELERATION, 0.45))
			ci.draw_line(pts[0], pts[pts.size() - 1], Color(Palette.ACCELERATION, 0.9), w, true)
		"field_interacting_bob":
			# Field lines run over him like meridians on a globe.
			for k in [0.42, 0.8]:
				_ellipse(ci, Vector2.ZERO, Vector2(r * k, r * 0.98), Color(Palette.FIELD, 0.75), w)
		"charged_bob":
			# A little plus sign, like a freckle he is proud of.
			var c := Vector2(r * 0.5, -r * 0.42)
			var s := r * 0.2
			ci.draw_circle(c, s * 1.35, Color(EMView.PLUS, 0.25))
			ci.draw_line(c - Vector2(s, 0), c + Vector2(s, 0), EMView.PLUS, maxf(1.5, w * 1.3), true)
			ci.draw_line(c - Vector2(0, s), c + Vector2(0, s), EMView.PLUS, maxf(1.5, w * 1.3), true)
		"wave_bob":
			# A ripple runs round his middle.
			var pts := PackedVector2Array()
			for i in 25:
				var x := lerpf(-0.9, 0.9, i / 24.0)
				pts.append(Vector2(x * r, r * (0.45 + 0.1 * sin(x * 9.0 - clock * 4.0))))
			ci.draw_polyline(pts, Color(Palette.VELOCITY, 0.85), w * 1.2, true)
		"luminous_bob":
			# A rainbow crown along his top edge.
			var n := Palette.SPECTRUM.size()
			for i in n:
				var a0 := PI + 0.35 + (PI - 0.7) * i / n
				ci.draw_arc(Vector2.ZERO, r * 0.9, a0, a0 + (PI - 0.7) / n, 6, Palette.SPECTRUM[i], w * 1.8, true)
		"social_bob":
			# Rob rides along, stuck to his side, asleep.
			var c := Vector2(r * 0.78, r * 0.55)
			ci.draw_circle(c, r * 0.32, Color("8b93a8"))
			ci.draw_circle(c + LIGHT * r * 0.1, r * 0.22, Color("b6bdcf"))
			if shown >= 14.0:
				for side in [-1.0, 1.0]:
					var e := c + Vector2(side * r * 0.1, r * 0.03)
					ci.draw_line(e - Vector2(r * 0.05, 0), e + Vector2(r * 0.05, 0), Palette.BOB_EYE, maxf(1.0, w * 0.7))
		"warm_bob":
			# Warmed through (he glows a shade more orange), with rosy cheeks.
			ci.draw_circle(Vector2.ZERO, r * 0.98, Color(ThermoView.HOT, 0.2 + 0.05 * sin(clock * 2.0)))
			for side in [-1.0, 1.0]:
				ci.draw_circle(Vector2(side * r * 0.52, r * 0.26), r * 0.14, Color("ff7a6a", 0.6))
		"spinning_bob":
			# A stripe across his face that turns slowly.
			var sd := Vector2.from_angle(clock * 1.6)
			ci.draw_line(-sd * r * 0.85, sd * r * 0.85, Color(Palette.BOB_GLOW, 0.55), maxf(1.5, w * 1.2))
			ci.draw_circle(sd * r * 0.85, maxf(1.5, w * 0.8), Color(1, 1, 1, 0.8))
		"swift_bob":
			# A small gold clock on his forehead that ticks slower than the real
			# one, plus three speed streaks behind him.
			var cc := Vector2(0, -r * 0.55)
			ci.draw_arc(cc, r * 0.2, 0, TAU, 20, Color(RelView.BOB_CLOCK, 0.9), maxf(1.2, w * 0.8), true)
			ci.draw_line(cc, cc + Vector2.from_angle(-PI * 0.5 + clock * 0.8) * r * 0.15, RelView.BOB_CLOCK,
				maxf(1.0, w * 0.7), true)
			for k in 3:
				var y := (k - 1) * r * 0.32
				ci.draw_line(Vector2(-r * 1.15, y), Vector2(-r * (1.55 + 0.15 * (k % 2)), y),
					Color(Palette.VELOCITY, 0.6), maxf(1.2, w), true)
		"quantum_bob":
			# He is not quite sure where his edge is: a second rim, slightly off.
			var off := Vector2(sin(clock * 7.0), cos(clock * 5.0)) * r * 0.09
			ci.draw_arc(off, r * 1.02, 0, TAU, 36, Color("b49bff", 0.7), w, true)
			ci.draw_arc(-off * 0.6, r * 0.98, 0, TAU, 36, Color(Palette.VELOCITY, 0.5), w * 0.8, true)
		"theoretical_bob":
			# Blueprint: a dashed symmetry axis and a drafting rim.
			var y := -r
			while y < r:
				ci.draw_line(Vector2(0, y), Vector2(0, minf(y + r * 0.16, r)), Color(Palette.FIELD, 0.85), w, true)
				y += r * 0.3
			ci.draw_arc(Vector2.ZERO, r * 0.96, 0, TAU, 36, Color(Palette.FIELD, 0.8), w, true)


static func _ellipse(ci: CanvasItem, c: Vector2, ax: Vector2, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		pts.append(c + Vector2(cos(TAU * i / 32.0) * ax.x, sin(TAU * i / 32.0) * ax.y))
	ci.draw_polyline(pts, color, width, true)


## Force-aware Bob is smug about it: two determined eyebrows.
static func _draw_brows(ci: CanvasItem, p: Vector2, r: float, look: Vector2) -> void:
	var l := (look.normalized() if look.length() > 0.001 else Vector2.ZERO) * r * 0.2
	var w := maxf(1.5, r * 0.09)
	for side in [-1.0, 1.0]:
		var c: Vector2 = p + l + Vector2(side * r * 0.31, r * (EYE_Y - 0.3))
		# Inner ends low, outer ends high: determined, slightly smug.
		ci.draw_line(c + Vector2(-side * r * 0.12, r * 0.05), c + Vector2(side * r * 0.12, -r * 0.04),
				Palette.BOB_EYE, w, true)


## One round body from opaque circles that shrink towards the light: smooth
## volume with no seams, and no texture. Origin = his centre (the caller
## has set the squash transform). `shown` is the on-screen radius, which
## decides how much detail survives.
static func _draw_sphere(ci: CanvasItem, r: float, shown: float) -> void:
	var rim := Palette.BOB_GLOW.lerp(Palette.BOB, 0.25).darkened(0.1)
	var core := Palette.BOB.lightened(0.0)
	for i in SHADE_STEPS:
		var k := float(i) / (SHADE_STEPS - 1)
		var c := rim.lerp(core, pow(k, 0.8))
		ci.draw_circle(LIGHT * r * 0.5 * k, r * (1.0 - 0.8 * k), c)
	if shown >= 14.0:
		# Bounce light on the shadow side, and a small oval glint.
		ci.draw_arc(Vector2.ZERO, r * 0.94, deg_to_rad(20), deg_to_rad(100), 10,
				Color(Palette.BOB_GLOW, 0.5), maxf(1.0, r * 0.05), true)
	if shown >= 9.0:
		ci.draw_circle(LIGHT * r * 1.05 + Vector2(0, r * 0.03), r * 0.13, Color(1, 1, 1, 0.9))


## The face at scale fr (r while the dot is still growing one). `fk` is how
## far the face has grown: eyes first appear closed, then open.
static func _draw_face(ci: CanvasItem, p: Vector2, fr: float, r: float, look: Vector2, mood: String,
		fk := 1.0) -> void:
	var dir := look.normalized() if look.length() > 0.001 else Vector2.ZERO
	var l := dir * fr * 0.2
	# Eyes sit on a ball: looking sideways they turn away and narrow.
	var narrow := 1.0 - 0.3 * absf(dir.x)
	var w := maxf(1.5, r * 0.11) * clampf(fr / r, 0.3, 1.0)
	if mood == "normal" and fk < 0.6:
		mood = "blink"
	for side in [-1.0, 1.0]:
		var e: Vector2 = p + Vector2(side * fr * 0.31 * lerpf(1.0, narrow, 0.5), fr * EYE_Y) + l
		match mood:
			"blink", "sleep":
				ci.draw_line(e - Vector2(fr * 0.13, 0), e + Vector2(fr * 0.13, 0), Palette.BOB_EYE, w, true)
			"happy":
				ci.draw_arc(e + Vector2(0, fr * 0.07), fr * 0.15, PI * 1.1, PI * 1.9, 8, Palette.BOB_EYE, w, true)
			"dead":
				var d := fr * 0.12
				ci.draw_line(e - Vector2(d, d), e + Vector2(d, d), Palette.BOB_EYE, w, true)
				ci.draw_line(e + Vector2(-d, d), e + Vector2(d, -d), Palette.BOB_EYE, w, true)
			"wow":
				ci.draw_circle(e, fr * 0.19, Palette.BOB_EYE)
				ci.draw_circle(e + Vector2(-fr * 0.06, -fr * 0.07), fr * 0.065, Color.WHITE)
			_:
				# 0.13 x 0.19 r, at least 2 x 3 px.
				var ry := maxf(fr * 0.19, 1.5)
				ci.draw_set_transform(e, 0.0, Vector2(maxf(0.13 * fr, 1.0) / ry * narrow, 1.0))
				ci.draw_circle(Vector2.ZERO, ry, Palette.BOB_EYE)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				if fr >= 9.0:
					ci.draw_circle(e + Vector2(-fr * 0.035, -fr * 0.07), fr * 0.06, Color.WHITE)
	if mood == "happy" or mood == "wow":
		var m := p + Vector2(0, fr * (0.34 + EYE_Y + 0.08)) + l * 0.5
		if mood == "happy":
			ci.draw_arc(m, fr * 0.16, 0.2, PI - 0.2, 10, Palette.BOB_EYE, w, true)
		else:
			ci.draw_circle(m, fr * 0.09, Palette.BOB_EYE)


## The soft shadow that tells the eye the camera looks down a little and
## that Bob stands on something. One smooth blob (the glow texture, black),
## flattened by TILT; it widens when he squashes.
static func _draw_contact_shadow(ci: CanvasItem, foot: Vector2, r: float, squash := 0.0, alpha := 1.0) -> void:
	var w := r * 0.95 * (1.0 + squash * 0.6)
	ci.draw_set_transform(foot, 0.0, Vector2(1.0, TILT))
	ci.draw_texture_rect(glow_texture(), Rect2(Vector2(-w, -w), Vector2(w, w) * 2.0), false,
			Color(0, 0, 0, 0.6 * alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Point Bob's sparkle: four thin rays that fade to their tips and turn
## slowly, like a star seen through a lens. It says "point of light", not
## "small ball", at any size. `k` fades it out as he grows a body.
static func _draw_twinkle(ci: CanvasItem, p: Vector2, r: float, k: float, clock: float) -> void:
	var reach := r * (0.95 + 0.12 * sin(clock * 2.1)) * k
	var half := maxf(0.8, r * 0.05) * k
	var hot := Color(Palette.BOB.lightened(0.5), 0.85 * k)
	var clear := Color(Palette.BOB_GLOW, 0.0)
	for i in 4:
		var d := Vector2.from_angle(clock * 0.25 + PI * 0.5 * i + PI * 0.25)
		var n := Vector2(-d.y, d.x) * half
		var tip := reach * (1.0 if i % 2 == 0 else 0.7)
		ci.draw_polygon(PackedVector2Array([p + n, p + d * tip, p - n]), PackedColorArray([hot, clear, hot]))


## 3D Bob: a small round body under the big head, seen from slightly
## above, so the head hides its top. Two stubby arms and two feet, all shaded
## like the head (light top left), a soft shadow where the head overlaps the
## body. Feet and arms shuffle with his speed. `k` 0..1 grows it out from
## behind the head.
static func _draw_body(ci: CanvasItem, p: Vector2, r: float, k: float, clock: float, stretch: Vector2) -> void:
	var base := Palette.BOB.lerp(Palette.BOB_GLOW, 0.15)
	var limb := base.darkened(0.05)
	var walk := clampf(stretch.length() * 4.0, 0.0, 1.0)
	var swing := sin(clock * 9.0) * walk
	var idle := sin(clock * TAU / 2.6) * 0.05  # arms breathe with him
	var ek := ease(k, 0.4)
	var torso := p + Vector2(0, r * (0.5 + 0.78 * ek))
	# Feet: flat shaded ovals, toes a little outwards, lifting in turn when he moves.
	for side in [-1.0, 1.0]:
		var f := torso + Vector2(side * r * 0.24, r * 0.38 * ek - maxf(0.0, swing * side) * r * 0.14)
		_draw_ball(ci, f, Vector2(r * 0.2, r * 0.13) * ek, limb, side * 0.2)
	# Arms: stubby ovals hanging from the shoulders, swinging against the feet.
	for side in [-1.0, 1.0]:
		var a := torso + Vector2(side * r * 0.44, -r * 0.04 - side * swing * r * 0.06)
		_draw_ball(ci, a, Vector2(r * 0.13, r * 0.21) * ek, limb, side * (-0.5 - idle + swing * 0.25))
	_draw_ball(ci, torso, Vector2(r * 0.46, r * 0.44) * ek, base, 0.0)
	# The head's shadow on the shoulders, so head and body read as two parts.
	ci.draw_set_transform(p + Vector2(0, r * 0.95), 0.0, Vector2(1.0, 0.28))
	ci.draw_texture_rect(glow_texture(), Rect2(Vector2(-r, -r) * 0.7 * ek, Vector2(r, r) * 1.4 * ek), false,
			Color(0, 0, 0, 0.45))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A small shaded oval (semi-axes `size`, turned by `rot`) lit from the top
## left like the head: dark rim to bright core, opaque steps, no seams.
static func _draw_ball(ci: CanvasItem, c: Vector2, size: Vector2, base: Color, rot: float) -> void:
	if size.x < 0.3 or size.y < 0.3:
		return
	ci.draw_set_transform(c, rot, Vector2(1.0, size.y / size.x))
	# Same warm rim as the head, so arms and feet are Bob, not grey parts.
	var rim := Palette.BOB_GLOW.lerp(base, 0.35).darkened(0.14)
	var core := base.lightened(0.08)
	for i in 8:
		var t := float(i) / 7.0
		ci.draw_circle(LIGHT * size.x * 0.5 * t, size.x * (1.0 - 0.7 * t), rim.lerp(core, pow(t, 0.8)))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_arrow(ci: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var d := to - from
	if d.length() < 2.0:
		return
	var n := d.normalized()
	var head := minf(12.0, d.length() * 0.5)
	ci.draw_line(from, to - n * head * 0.6, color, width, true)
	ci.draw_colored_polygon(PackedVector2Array([
		to, to - n * head + Vector2(-n.y, n.x) * head * 0.6, to - n * head - Vector2(-n.y, n.x) * head * 0.6]), color)


static func draw_flag(ci: CanvasItem, foot: Vector2, height: float, color: Color, t: float) -> void:
	# A pole with a knob and a waving pennant, lit from the top left: the
	# lower half of the cloth is a shade darker, so it reads as cloth.
	var top := foot + Vector2(0, -height)
	var w := height * 0.62
	var h := height * 0.42
	var amp := height * 0.06
	var wave := func(u: float) -> float: return sin(TAU * t / 1.6 - u * 3.0) * u * amp
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in 7:
		var u := float(i) / 6.0
		upper.append(top + Vector2(u * w, wave.call(u)))
	for i in range(6, -1, -1):
		var u := float(i) / 6.0
		var tail := 0.5 * (1.0 - u * 0.25)  # the cloth narrows a little towards the tip
		upper.append(top + Vector2(u * w * 0.96, h * tail + wave.call(u)))
	for i in 7:
		var u := float(i) / 6.0
		lower.append(top + Vector2(u * w * 0.96, h * 0.5 * (1.0 - u * 0.25) + wave.call(u)))
	for i in range(6, -1, -1):
		var u := float(i) / 6.0
		lower.append(top + Vector2(u * w * 0.92, h * (1.0 - u * 0.12) + wave.call(u)))
	ci.draw_colored_polygon(lower, color.darkened(0.3))
	ci.draw_colored_polygon(upper, color)
	ci.draw_line(foot, top + Vector2(0, -height * 0.04), color.lightened(0.15), maxf(2.0, height * 0.07), true)
	ci.draw_circle(top + Vector2(0, -height * 0.06), maxf(1.5, height * 0.06), color.lightened(0.35))


## A coil spring from `a` to `b`, `width` px across, drawn as a zigzag.
static func draw_spring(ci: CanvasItem, a: Vector2, b: Vector2, width: float, color: Color, coils := 9) -> void:
	var d := b - a
	if d.length() < 1.0:
		return
	var n := Vector2(-d.y, d.x).normalized() * width * 0.5
	var pts := PackedVector2Array([a, a + d * 0.06])
	for i in coils * 2:
		var k := 0.06 + 0.88 * (i + 0.5) / float(coils * 2)
		pts.append(a + d * k + n * (1.0 if i % 2 == 0 else -1.0))
	pts.append(a + d * 0.94)
	pts.append(b)
	ci.draw_polyline(pts, color, 2.5, true)


## The cup Bob rides in: a bowl of radius r around p, opening towards `up`
## (a screen-space direction).
static func draw_cup(ci: CanvasItem, p: Vector2, r: float, up: Vector2, color: Color) -> void:
	var a0 := (-up).angle()
	ci.draw_arc(p, r, a0 - PI * 0.42, a0 + PI * 0.42, 20, Color(color, 0.25), r * 0.5, true)
	ci.draw_arc(p, r, a0 - PI * 0.5, a0 + PI * 0.5, 24, color, 3.0, true)


## A pendulum rod with its pivot.
static func draw_rod(ci: CanvasItem, pivot: Vector2, end: Vector2, color: Color, width := 2.5) -> void:
	ci.draw_line(pivot, end, color, width, true)
	ci.draw_circle(pivot, width * 2.2, color)
