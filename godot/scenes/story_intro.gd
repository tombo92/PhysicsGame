class_name StoryIntro
extends Control
## The animated intro that opens every chapter: a title card, then a few
## beats, each an animated little scene with one line of Bob's story typed
## out underneath. Tap to hurry the text or go to the next beat; Skip ends
## it. Beats advance by themselves after a reading pause, so it also plays
## hands-free.
##
## Scenes are drawn in code (no image assets); each scene id in
## data/chapters.json maps to one _scene_* function below.

signal finished

const SCENES: Array[String] = ["void", "spark", "wake", "line", "nudge", "flag",
	"bored", "up", "fall", "spikes", "arc"]
const TYPE_SPEED := 42.0  # characters per second
const TITLE_SECONDS := 2.2

var chapter: Dictionary

var _beats: Array = []
var _beat := 0
var _t := 0.0  # seconds into this beat
var _clock := 0.0  # seconds since the intro started
var _chars := 0.0
var _hold := 0.0
var _stage: Control
var _caption: Label
var _dots: Control
var _caption_panel: PanelContainer
var _go: Button
var _skip: Button
var _title_layer: Control
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_beats = chapter.get("intro", [])
	add_child(Backdrop.new())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.apply_safe_margins(margin, 16)
	add_child(margin)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var kicker := UiKit.label(str(chapter.get("kicker", "")).to_upper(), UiKit.SIZE_SMALL, Palette.ACCENT, 600)
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kicker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(kicker)
	_skip = UiKit.button("Skip", _finish)
	_skip.theme_type_variation = "TextLink"
	_skip.add_theme_font_size_override("font_size", UiKit.SIZE_BODY)
	top.add_child(_skip)

	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.draw.connect(_draw_stage)
	col.add_child(_stage)

	_caption_panel = PanelContainer.new()
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pbox := UiKit.box(Color(Palette.PANEL, 0.88), 22, Palette.PANEL_EDGE, 2, 20)
	_caption_panel.add_theme_stylebox_override("panel", pbox)
	col.add_child(_caption_panel)
	var cap_col := VBoxContainer.new()
	cap_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_col.add_theme_constant_override("separation", 10)
	_caption_panel.add_child(cap_col)
	_caption = UiKit.label("", UiKit.SIZE_BODY + 2)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.custom_minimum_size.y = 92
	_caption.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	cap_col.add_child(_caption)
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_col.add_child(bottom)
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.custom_minimum_size = Vector2(0, 24)
	_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dots.draw.connect(_draw_dots)
	bottom.add_child(_dots)
	_go = UiKit.button("Let's go", _finish, true)
	_go.custom_minimum_size.x = 180
	_go.visible = false
	bottom.add_child(_go)

	# Big chapter title that fades in over the first beat, then gets out of the way.
	_title_layer = Control.new()
	_title_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_layer.draw.connect(_draw_title)
	add_child(_title_layer)

	resized.connect(func(): _caption.custom_minimum_size.y = 92 if size.y > size.x else 58)
	_show_beat(0)


func _process(delta: float) -> void:
	_t += delta
	_clock += delta
	if _clock > TITLE_SECONDS * 0.6 or _beat > 0:
		_chars += delta * TYPE_SPEED
	var text_len := _caption.get_total_character_count()
	_caption.visible_characters = mini(int(_chars), text_len)
	if _chars >= text_len and not _done:
		_hold += delta
		if _beat < _beats.size() - 1 and _hold > 1.6 + text_len * 0.035:
			_show_beat(_beat + 1)
	_go.visible = _beat == _beats.size() - 1 and _chars >= text_len
	_stage.queue_redraw()
	_dots.queue_redraw()
	_title_layer.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if tapped:
		_advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back_to_menu"):
		_finish()
	elif event.is_action_pressed("confirm") or event.is_action_pressed("push_right"):
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _advance() -> void:
	if _done:
		return
	if _chars < _caption.get_total_character_count():
		_chars = _caption.get_total_character_count()  # finish typing first
		_clock = maxf(_clock, TITLE_SECONDS)
	elif _beat < _beats.size() - 1:
		_show_beat(_beat + 1)
	else:
		_finish()


func _show_beat(i: int) -> void:
	_beat = clampi(i, 0, _beats.size() - 1)
	_t = 0.0
	_chars = 0.0
	_hold = 0.0
	_caption.text = str(_beats[_beat].get("text", "")) if not _beats.is_empty() else ""
	_caption.visible_characters = 0
	if i > 0:
		Sfx.play("whoosh")
	if _go.visible:
		UiKit.focus_if_keyboard(_go)


func _finish() -> void:
	if _done:
		return
	_done = true
	Settings.mark_seen(str(chapter.get("id", "")))
	finished.emit()


# ── Overlays ────────────────────────────────────────────────────────────

func _draw_title() -> void:
	if _clock > TITLE_SECONDS + 0.6:
		return
	var a := clampf(_clock / 0.4, 0.0, 1.0) * clampf((TITLE_SECONDS + 0.6 - _clock) / 0.6, 0.0, 1.0)
	var title := str(chapter.get("title", ""))
	var f := UiKit.font(700)
	var fs := int(clampf(size.x / 11.0, 40.0, 76.0))
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var rise := (1.0 - ease(clampf(_clock / 0.6, 0.0, 1.0), 0.3)) * 30.0
	var y := size.y * 0.42 + rise
	_title_layer.draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.BACKGROUND_BOTTOM, 0.55 * a))
	UiKit.draw_glow(_title_layer, Vector2(size.x * 0.5, y - fs * 0.3), w * 0.8, Color(Palette.ACCENT, 0.12 * a))
	var kicker := str(chapter.get("kicker", "")).to_upper()
	var kf := UiKit.font(600)
	var kw := kf.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL).x
	_title_layer.draw_string(kf, Vector2((size.x - kw) * 0.5, y - fs - 6), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL, Color(Palette.ACCENT, a))
	_title_layer.draw_string(f, Vector2((size.x - w) * 0.5, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.TEXT, a))


func _draw_dots() -> void:
	var n := _beats.size()
	for i in n:
		var c := Vector2(10 + i * 22, _dots.size.y * 0.5)
		if i == _beat:
			_dots.draw_rect(Rect2(c - Vector2(4, 4), Vector2(18, 8)), Palette.ACCENT)
		else:
			_dots.draw_circle(c, 4.0, Palette.TEXT_FAINT if i > _beat else Palette.TEXT_DIM)


# ── The stage ───────────────────────────────────────────────────────────

func _draw_stage() -> void:
	if _beats.is_empty():
		return
	var scene := str(_beats[_beat].get("scene", "void"))
	var s := _stage.size
	var u := minf(s.x, s.y * 1.3) / 10.0
	if u < 4.0:
		return
	var c := s * Vector2(0.5, 0.55)
	# Fade each scene in so cuts feel soft.
	_stage.modulate.a = clampf(_t / 0.35, 0.0, 1.0)
	var fn := "_scene_" + scene
	if has_method(fn):
		call(fn, c, u, _t)


func _bob(p: Vector2, u: float, look := Vector2.ZERO, mood := "normal", stretch := Vector2.ZERO) -> void:
	if mood == "normal" and fmod(_clock, 3.1) < 0.12:
		mood = "blink"
	UiKit.draw_bob(_stage, p, u * 0.55, look, stretch, mood)


func _rail(c: Vector2, half: float, alpha := 1.0) -> void:
	_stage.draw_line(c - Vector2(half, 0), c + Vector2(half, 0), Color(Palette.FIELD, 0.14 * alpha), 10.0)
	_stage.draw_line(c - Vector2(half, 0), c + Vector2(half, 0), Color(0.8, 0.85, 1.0, 0.5 * alpha), 2.0)
	var step := 28.0
	var x := -floorf(half / step) * step
	while x <= half:
		_stage.draw_line(c + Vector2(x, -5), c + Vector2(x, 5), Color(0.8, 0.85, 1.0, 0.25 * alpha), 1.5)
		x += step


func _text(p: Vector2, text: String, size: int, color: Color) -> void:
	if size < 2:
		return
	var f := UiKit.font(700)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_stage.draw_string(f, p - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _scene_void(c: Vector2, u: float, t: float) -> void:
	# Nothing. Well, almost: something is about to happen.
	var k := clampf((t - 1.2) / 1.5, 0.0, 1.0)
	if k > 0.0:
		var flick := 0.5 + 0.5 * sin(t * 9.0)
		UiKit.draw_glow(_stage, c, u * 0.6, Color(Palette.BOB_GLOW, 0.25 * k * flick))
		_stage.draw_circle(c, 1.5, Color(1, 1, 1, k * flick))


func _scene_spark(c: Vector2, u: float, t: float) -> void:
	var grow := ease(clampf(t / 1.1, 0.0, 1.0), 0.4)
	if t < 0.9:
		for i in 12:
			var a := TAU * i / 12.0 + t
			var d0 := u * (0.3 + t * 3.0)
			_stage.draw_line(c + Vector2.from_angle(a) * d0, c + Vector2.from_angle(a) * (d0 + u * 0.6),
				Color(Palette.BOB_GLOW, 1.0 - t / 0.9), 2.0, true)
	UiKit.draw_glow(_stage, c, u * (0.6 + 2.6 * grow), Color(Palette.BOB_GLOW, 0.4))
	if grow > 0.05:
		UiKit.draw_bob(_stage, c, u * 0.55 * grow, Vector2.ZERO, Vector2.ZERO, "sleep", 0.6)


func _scene_wake(c: Vector2, u: float, t: float) -> void:
	var mood := "sleep"
	var look := Vector2.ZERO
	if t > 0.7:
		mood = "normal"
		if fmod(t, 1.6) < 0.12:
			mood = "blink"
	if t > 1.3 and t < 2.0:
		look = Vector2.LEFT
	elif t >= 2.0 and t < 2.7:
		look = Vector2.RIGHT
	elif t >= 2.7:
		mood = "happy"
	var hop := absf(sin(t * 6.0)) * u * 0.3 if t > 2.7 and t < 3.4 else 0.0
	_bob(c - Vector2(0, hop), u, look, mood)


func _scene_line(c: Vector2, u: float, t: float) -> void:
	var half := ease(clampf(t / 0.9, 0.0, 1.0), 0.3) * _stage.size.x * 0.44
	_rail(c, half)
	var look := Vector2.LEFT if fmod(t, 2.0) < 1.0 else Vector2.RIGHT
	_bob(c, u, look)
	# The rumour of "up": a dashed line that is not quite there.
	if t > 1.5:
		var a := 0.35 * (0.5 + 0.5 * sin(t * 4.0))
		var y := 0.0
		while y < u * 3.0:
			_stage.draw_line(c - Vector2(0, u + y), c - Vector2(0, u + y + 6), Color(Palette.TEXT_DIM, a), 2.0)
			y += 12.0
		_text(c - Vector2(0, u * 4.3), "?", int(u * 0.9), Color(Palette.TEXT_DIM, a * 2.0))


func _scene_nudge(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.44
	_rail(c, half)
	var speed := u * 3.2
	var x := 0.0
	var mood := "normal"
	if t > 1.0:
		# Glides on forever, wrapping around (a line has no friction).
		x = fposmod((t - 1.0) * speed + half, half * 2.0) - half
		mood = "wow"
	if t > 0.4 and t < 1.0:
		var k := (t - 0.4) / 0.6
		UiKit.draw_arrow(_stage, c + Vector2(-u * (2.6 - k), 0), c + Vector2(-u * 0.7, 0), Palette.ACCELERATION, 5.0)
	var p := c + Vector2(x, 0)
	var stretch := Vector2(0.18, 0) if t > 1.0 else Vector2.ZERO
	_bob(p, u, Vector2.RIGHT if t > 0.3 else Vector2.LEFT, mood, stretch)
	if t > 1.0:
		UiKit.draw_arrow(_stage, p + Vector2(u * 0.65, 0), p + Vector2(u * 1.9, 0), Palette.VELOCITY, 4.0)
		_text(p + Vector2(u * 1.3, -u * 0.35), "v", int(u * 0.45), Palette.VELOCITY)


func _scene_flag(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.44
	_rail(c, half)
	var goal := c + Vector2(half - u * 0.8, 0)
	var rise := ease(clampf(t / 0.8, 0.0, 1.0), 0.4)
	UiKit.draw_glow(_stage, goal - Vector2(0, u * 0.6), u * 2.0 * rise, Color(Palette.GOAL, 0.3))
	UiKit.draw_flag(_stage, goal, u * 1.4 * rise, Palette.GOAL, t)
	var p := c - Vector2(half * 0.6, 0)
	_bob(p, u, Vector2.RIGHT, "wow" if t > 0.8 else "normal")
	# Little sparkles of longing drift up from Bob.
	for i in 4:
		var k := fposmod(t * 0.6 + i * 0.25, 1.0)
		var sp := p + Vector2(sin(i * 2.3 + t) * u * 0.4, -u * (0.8 + k * 1.6))
		_stage.draw_circle(sp, 3.0 * (1.0 - k), Color(Palette.GOAL, 1.0 - k))


func _scene_bored(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.44
	_rail(c, half)
	var x := sin(t * 1.4) * half * 0.6
	var dir := Vector2.RIGHT if cos(t * 1.4) > 0.0 else Vector2.LEFT
	_bob(c + Vector2(x, 0), u, dir, "sleep" if fmod(t, 2.2) > 1.2 else "normal")
	for i in 3:
		var k := fposmod(t * 0.45 + i / 3.0, 1.0)
		_text(c + Vector2(x + u * (0.6 + k * 0.8), -u * (0.9 + k * 1.8)), "z", int(u * (0.35 + k * 0.3)), Color(Palette.TEXT_DIM, 1.0 - k))


func _scene_up(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.44
	var base := c + Vector2(0, u * 1.2)
	_rail(base, half, 0.6)
	var grow := ease(clampf((t - 0.5) / 1.0, 0.0, 1.0), 0.35)
	if grow > 0.0:
		var top := base - Vector2(0, u * 4.4 * grow)
		_stage.draw_line(base, top, Color(Palette.FIELD, 0.15), 10.0)
		UiKit.draw_arrow(_stage, base, top, Color(0.85, 0.9, 1.0, 0.8), 2.5)
		_text(top + Vector2(u * 0.7, u * 0.3), "up", int(u * 0.5), Color(Palette.TEXT, grow))
	var hop := absf(sin(t * 7.0)) * u * 0.5 if t > 1.2 else 0.0
	_bob(base - Vector2(u * 1.4, hop), u, Vector2(1, -1), "wow" if t > 0.3 else "normal")
	if t > 0.3:
		var pop := minf((t - 0.3) / 0.2, 1.0)
		_text(base - Vector2(u * 1.4, u * 1.1 + hop), "!", int(u * 0.8 * pop), Palette.ACCENT)


func _scene_fall(c: Vector2, u: float, t: float) -> void:
	var floor_y := c.y + u * 2.0
	var half := _stage.size.x * 0.4
	_stage.draw_line(Vector2(c.x - half, floor_y + u * 0.55), Vector2(c.x + half, floor_y + u * 0.55), Palette.WALL_TOP, 4.0)
	_stage.draw_rect(Rect2(Vector2(c.x - half, floor_y + u * 0.57), Vector2(half * 2.0, u * 0.6)), Palette.WALL)
	# A bouncing fall, restitution 0.55, looping every 3 s.
	var tt := fmod(t, 3.0)
	var h := u * 4.2
	var g := 2.0 * h / 0.55 / 0.55  # falls h in 0.55 s
	var y := 0.0
	var v := 0.0
	var squash := 0.0
	var phase := tt
	var drop := sqrt(2.0 * h / g)
	if phase < drop:
		y = h - 0.5 * g * phase * phase
		v = g * phase
	else:
		phase -= drop
		v = g * drop * 0.55
		while v > g * 0.05 and phase > 2.0 * v / g:
			phase -= 2.0 * v / g
			v *= 0.55
		if v > g * 0.05:
			y = v * phase - 0.5 * g * phase * phase
			squash = clampf(0.3 - phase * 3.0, 0.0, 0.3) * (v / (g * drop))
		v = 0.0
	var p := Vector2(c.x - u * 0.8, floor_y - y)
	_bob(p, u, Vector2.DOWN, "wow" if y > u * 0.3 else "normal", Vector2(1, 0) * squash)
	var ga := c + Vector2(u * 2.6, -u * 1.5)
	UiKit.draw_arrow(_stage, ga, ga + Vector2(0, u * 1.5), Palette.TEXT_DIM, 3.0)
	_text(ga + Vector2(u * 0.5, u * 0.9), "g", int(u * 0.5), Palette.TEXT_DIM)


func _scene_spikes(c: Vector2, u: float, t: float) -> void:
	var floor_y := c.y + u * 2.0
	var half := _stage.size.x * 0.4
	var rise := ease(clampf(t / 0.6, 0.0, 1.0), 0.3)
	var n := int(half * 2.0 / 18.0)
	var w := half * 2.0 / n
	for i in n:
		var x0 := c.x - half + i * w
		var tip := Vector2(x0 + w * 0.5, floor_y - u * 0.7 * rise)
		_stage.draw_polygon(PackedVector2Array([Vector2(x0, floor_y), tip, Vector2(x0 + w, floor_y)]),
			PackedColorArray([Palette.HAZARD_DARK, Palette.HAZARD, Palette.HAZARD_DARK]))
	UiKit.draw_glow(_stage, Vector2(c.x, floor_y), half, Color(Palette.HAZARD, 0.15 * rise))
	var jitter := Vector2(sin(t * 50.0), 0) * u * 0.06 if t > 0.6 else Vector2.ZERO
	var p := c - Vector2(0, u * 0.6) + jitter
	_bob(p, u, Vector2.DOWN, "wow")
	if t > 0.8:
		# A drop of nervous sweat.
		var k := fposmod(t - 0.8, 1.2) / 1.2
		var d := p + Vector2(u * 0.55, -u * 0.35 + k * u * 0.8)
		_stage.draw_circle(d, u * 0.1, Color(Palette.VELOCITY, 1.0 - k))
		_stage.draw_colored_polygon(PackedVector2Array([d + Vector2(-u * 0.1, 0), d + Vector2(0, -u * 0.2), d + Vector2(u * 0.1, 0)]), Color(Palette.VELOCITY, 1.0 - k))


func _scene_arc(c: Vector2, u: float, t: float) -> void:
	var floor_y := c.y + u * 2.0
	var half := _stage.size.x * 0.42
	_stage.draw_line(Vector2(c.x - half, floor_y), Vector2(c.x + half, floor_y), Palette.WALL_TOP, 4.0)
	var start := Vector2(c.x - half * 0.85, floor_y - u * 0.6)
	var goal := Vector2(c.x + half * 0.8, floor_y - u * 0.6)
	UiKit.draw_glow(_stage, goal, u * 2.0, Color(Palette.GOAL, 0.25))
	UiKit.draw_flag(_stage, goal + Vector2(u * 0.3, u * 0.6), u * 1.3, Palette.GOAL, t)
	var k := clampf(fmod(t, 3.4) / 2.4, 0.0, 1.0)
	var e := ease(k, -1.6)
	var pos_at := func(q: float) -> Vector2:
		return start.lerp(goal, q) - Vector2(0, sin(q * PI) * u * 3.6)
	# The path so far, as a fading light trail.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 24:
		var q := e * i / 23.0
		pts.append(pos_at.call(q))
		cols.append(Color(Palette.TRAIL, 0.6 * i / 23.0))
	if e > 0.02:
		_stage.draw_polyline_colors(pts, cols, 3.0, true)
	var p: Vector2 = pos_at.call(e)
	var ahead: Vector2 = pos_at.call(minf(e + 0.02, 1.0)) - p
	_bob(p, u, ahead, "happy" if k >= 1.0 else "wow", ahead.normalized() * 0.15 if k < 1.0 else Vector2.ZERO)
