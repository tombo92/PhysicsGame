class_name IconButton
extends Button
## A round, thumb-sized button with a vector icon drawn in code (the web
## font has no symbol glyphs, and vector icons stay sharp at any scale).

var icon_name := "back"
var icon_color := Palette.TEXT
## Uses left, drawn as dots under the icon (ability button); < 0 = none.
var pips := -1:
	set(value):
		pips = value
		queue_redraw()


static func make(p_icon: String, on_press: Callable, tooltip := "") -> IconButton:
	var b := IconButton.new()
	b.icon_name = p_icon
	b.tooltip_text = tooltip
	b.custom_minimum_size = Vector2(UiKit.TOUCH, UiKit.TOUCH)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(on_press)
	UiKit.juice(b, "back" if p_icon == "back" else "tap")
	return b


func _ready() -> void:
	var round_box := UiKit.box(Color(Palette.PANEL_HI, 0.85), 99, Palette.PANEL_EDGE, 2, 0)
	round_box.shadow_color = Color(0, 0, 0, 0.35)
	round_box.shadow_size = 6
	round_box.shadow_offset = Vector2(0, 3)
	var hover := round_box.duplicate()
	hover.bg_color = Palette.PANEL_HI.lightened(0.08)
	var pressed_box := round_box.duplicate()
	pressed_box.bg_color = Palette.PANEL
	add_theme_stylebox_override("normal", round_box)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", pressed_box)
	add_theme_stylebox_override("hover_pressed", pressed_box)
	var focus := UiKit.box(Color(0, 0, 0, 0), 99, Palette.ACCENT, 3, 0)
	focus.draw_center = false
	add_theme_stylebox_override("focus", focus)


func set_icon(p_icon: String) -> void:
	icon_name = p_icon
	queue_redraw()


func _draw() -> void:
	if pips >= 0:
		for k in pips:
			draw_circle(Vector2(size.x * 0.5 + (k - (pips - 1) * 0.5) * 9.0, size.y - 9.0), 3.0, Palette.ACCENT)
	var c := size * 0.5
	var s := minf(size.x, size.y) * 0.2
	var col := icon_color if not button_pressed else Palette.TEXT_DIM
	var w := maxf(2.5, s * 0.32)
	match icon_name:
		"back":
			draw_polyline(PackedVector2Array([c + Vector2(s * 0.35, -s), c + Vector2(-s * 0.55, 0),
					c + Vector2(s * 0.35, s)]), col, w, true)
		"next":
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.35, -s), c + Vector2(s * 0.55, 0),
					c + Vector2(-s * 0.35, s)]), col, w, true)
		"ability_brake":
			# Bob with skid lines behind him: a stop (two bars would read as pause).
			draw_circle(c + Vector2(s * 0.35, 0), s * 0.6, col)
			for k in 3:
				var y := (k - 1) * s * 0.45
				draw_line(c + Vector2(-s * 1.1, y), c + Vector2(-s * 0.4, y), col, w * 0.6)
		"ability_flip":
			# Plus and minus swapping round a circle.
			draw_arc(c, s, PI * 0.1, PI * 0.9, 12, col, w, true)
			draw_arc(c, s, PI * 1.1, PI * 1.9, 12, col, w, true)
			draw_line(c + Vector2(-s * 0.45, 0), c + Vector2(s * 0.45, 0), col, w)
			draw_line(c + Vector2(0, -s * 0.45), c + Vector2(0, s * 0.45), col, w)
		"restart":
			draw_arc(c, s, -PI * 0.35, PI * 1.35, 24, col, w, true)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * s
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.55, -s * 0.2), tip + Vector2(s * 0.35,
					-s * 0.45), tip + Vector2(s * 0.05, s * 0.5)]), col)
		"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.6, -s), c + Vector2(s, 0), c + Vector2(-s * 0.6,
					s)]), col)
		"skip":
			for dx in [-s * 0.7, s * 0.15]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(dx - s * 0.3, -s * 0.75),
						c + Vector2(dx + s * 0.55, 0), c + Vector2(dx - s * 0.3, s * 0.75)]), col)
		"sound_on", "sound_off":
			var body := PackedVector2Array([c + Vector2(-s, -s * 0.4), c + Vector2(-s * 0.45, -s * 0.4),
					c + Vector2(s * 0.1, -s),
				c + Vector2(s * 0.1, s), c + Vector2(-s * 0.45, s * 0.4), c + Vector2(-s, s * 0.4)])
			draw_colored_polygon(body, col)
			if icon_name == "sound_on":
				draw_arc(c + Vector2(s * 0.1, 0), s * 0.55, -PI * 0.3, PI * 0.3, 10, col, w * 0.7, true)
				draw_arc(c + Vector2(s * 0.1, 0), s * 1.0, -PI * 0.3, PI * 0.3, 12, col, w * 0.7, true)
			else:
				var x := c + Vector2(s * 0.75, 0)
				var d := s * 0.38
				draw_line(x - Vector2(d, d), x + Vector2(d, d), col, w * 0.7, true)
				draw_line(x + Vector2(-d, d), x + Vector2(d, -d), col, w * 0.7, true)
		"music_on", "music_off":
			# A pair of beamed eighth notes.
			var h1 := c + Vector2(-s * 0.55, s * 0.6)
			var h2 := c + Vector2(s * 0.65, s * 0.35)
			for h in [h1, h2]:
				draw_circle(h, s * 0.3, col)
			draw_line(h1 + Vector2(s * 0.27, 0), h1 + Vector2(s * 0.27, -s * 1.35), col, w * 0.6, true)
			draw_line(h2 + Vector2(s * 0.27, 0), h2 + Vector2(s * 0.27, -s * 1.35), col, w * 0.6, true)
			draw_line(h1 + Vector2(s * 0.27, -s * 1.35), h2 + Vector2(s * 0.27, -s * 1.35), col, w * 0.9, true)
			if icon_name == "music_off":
				draw_line(c + Vector2(-s, -s), c + Vector2(s, s), Palette.HAZARD, w * 0.7, true)
		"fullscreen":
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var k: Vector2 = c + corner * s
				draw_polyline(PackedVector2Array([k - Vector2(corner.x * s * 0.6, 0), k, k - Vector2(0,
						corner.y * s * 0.6)]), col, w * 0.8, true)
		"help":
			# A question mark: hook plus dot.
			draw_arc(c + Vector2(0, -s * 0.35), s * 0.55, PI * 1.05, PI * 2.35, 16, col, w * 0.8, true)
			var hook := c + Vector2(0, -s * 0.35) + Vector2.from_angle(PI * 2.35) * s * 0.55
			draw_line(hook, c + Vector2(0, s * 0.35), col, w * 0.8, true)
			draw_circle(c + Vector2(0, s * 0.9), w * 0.55, col)
		"book":
			draw_rect(Rect2(c - Vector2(s, s * 0.8), Vector2(s * 0.92, s * 1.6)), col, false, w * 0.6)
			draw_rect(Rect2(c - Vector2(-s * 0.08, s * 0.8), Vector2(s * 0.92, s * 1.6)), col, false, w * 0.6)
