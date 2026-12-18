class_name LevelCard
extends Button
## A level in the menu: number badge, title, 1D/2D tag and its state
## (done, next up, locked), all drawn in code.

var level: LevelData
var number := 1
var done := false
## Won within the level's par time once: a small gold star behind the state line.
var clock_star := false
## Not playable yet for anyone (MainMenu.playable): locked, labeled "coming soon".
var soon := false
## A won level Bob may replay with an ability (Abilities.for_play): a small
## gold medal next to the tick says "come back and try it with this".
var replay_ability := ""


func _ready() -> void:
	custom_minimum_size = Vector2(220, 76)
	focus_mode = Control.FOCUS_ALL
	text = ""
	var accent := Palette.GOAL if done else Palette.ACCENT
	var normal := UiKit.box(Color(Palette.PANEL_HI, 0.9), 20, Palette.PANEL_EDGE, 2, 0)
	normal.shadow_color = Color(0, 0, 0, 0.3)
	normal.shadow_size = 8
	normal.shadow_offset = Vector2(0, 4)
	if not done and not disabled:
		normal.border_color = Color(accent, 0.7)
		normal.shadow_color = Color(accent, 0.18)
		normal.shadow_size = 14
		normal.shadow_offset = Vector2.ZERO
	var hover := normal.duplicate()
	hover.bg_color = Palette.PANEL_HI.lightened(0.07)
	var pressed_box := normal.duplicate()
	pressed_box.bg_color = Palette.PANEL
	var off := UiKit.box(Color(Palette.PANEL, 0.55), 20, Color(Palette.PANEL_EDGE, 0.5), 2, 0)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", pressed_box)
	add_theme_stylebox_override("hover_pressed", pressed_box)
	add_theme_stylebox_override("disabled", off)


func _draw() -> void:
	var h := size.y
	var badge := Vector2(h * 0.5 + 2, h * 0.5)
	var col := Palette.TEXT if not disabled else Palette.TEXT_FAINT
	var f := UiKit.font(700)
	# Number badge.
	var badge_col := Palette.GOAL if done else (Palette.ACCENT if not disabled else Palette.PANEL_EDGE)
	draw_circle(badge, 21.0, Color(badge_col, 0.16 if not disabled else 0.5))
	draw_arc(badge, 21.0, 0, TAU, 32, Color(badge_col, 0.8 if not disabled else 0.6), 2.0, true)
	if disabled:
		_lock(badge)
	else:
		var n := str(number)
		var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(f, badge + Vector2(-nw * 0.5, 8), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, badge_col.lightened(0.2))
	# Title.
	var x := h + 6.0
	var right := 56.0 if replay_ability == "" else 92.0
	var avail := size.x - x - right
	var tf := UiKit.font(600)
	var fs := UiKit.SIZE_BODY
	var title := level.title
	while fs > 17 and tf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 1
	while title.length() > 4 and tf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		title = title.substr(0, title.length() - 2).strip_edges() + "…"
	draw_string(tf, Vector2(x, h * 0.5 - 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var state := "done" if done else ("coming soon" if soon else ("locked" if disabled else "ready"))
	var sub := "%dD · %s" % [level.dimensions, state]
	draw_string(UiKit.font(500), Vector2(x, h * 0.5 + 22), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL - 1,
		Palette.TEXT_DIM if not disabled else Palette.TEXT_FAINT)
	if done and clock_star:
		# Behind the short state line, where no title can run into it.
		var sw := UiKit.font(500).get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL - 1).x
		_star(Vector2(x + sw + 12.0, h * 0.5 + 16), 7.0)
	# State icon on the right.
	var ic := Vector2(size.x - 34.0, h * 0.5)
	if done and replay_ability != "":
		var m := ic + Vector2(-36, 0)
		draw_circle(m, 13.0, Palette.ACCENT_DARK)
		draw_arc(m, 13.0, 0, TAU, 28, Palette.ACCENT, 2.0, true)
		AbilityIcons.draw(self, replay_ability, m, 6.0, Palette.ACCENT, 2.0)
	if done:
		draw_circle(ic, 15.0, Color(Palette.GOAL, 0.2))
		draw_polyline(PackedVector2Array([ic + Vector2(-7, 0), ic + Vector2(-2, 6), ic + Vector2(8, -6)]), Palette.GOAL,
				3.5, true)
	elif not disabled:
		var bob := sin(Time.get_ticks_msec() / 220.0) * 2.0
		draw_colored_polygon(PackedVector2Array([ic + Vector2(-6 + bob, -10), ic + Vector2(9 + bob, 0),
				ic + Vector2(-6 + bob, 10)]), Palette.ACCENT)


func _process(_delta: float) -> void:
	if not done and not disabled:
		queue_redraw()


func _lock(c: Vector2) -> void:
	var col := Palette.TEXT_FAINT
	draw_rect(Rect2(c + Vector2(-8, -2), Vector2(16, 12)), col)
	draw_arc(c + Vector2(0, -3), 5.5, PI, TAU, 12, col, 2.5, true)


## The bonus clock star: five points, gold.
func _star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI * 0.5 + PI * i / 5.0) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, Palette.ACCENT)
