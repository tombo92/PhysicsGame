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
	"bored", "up", "fall", "spikes", "arc",
	"sandwich", "heavy", "cannon", "bounce", "budget",
	"flow", "well", "orbit", "tug", "feel",
	"springy", "repeat", "pump", "tick", "wobble",
	"flick", "meet", "stand", "ripples", "wavebob",
	"glow", "beam", "mirror", "bend", "prism",
	"rob", "tap", "rock", "cradle", "we",
	"cold", "jiggle", "lid", "spread", "warm",
	"rub", "cling", "push", "plates", "drain", "dots", "curl", "circle", "loop",
	"lump", "halve", "rays", "clock", "size", "roll", "skater", "lever",
	"away", "tilt", "legs", "rings", "chamber", "curls", "pair", "smash",
	"limit", "creep", "twoclocks", "squash", "lightcone"]
const TYPE_SPEED := 42.0
## "up" scene: when Bob starts turning from a dot into a disc, and for how long.
const UP_FLAT := 1.0
const UP_GROW := 1.4  # characters per second
const TITLE_SECONDS := 2.2

var chapter: Dictionary

var _beats: Array = []
var _beat := 0
var _t := 0.0  # seconds into this beat
var _clock := 0.0  # seconds since the intro started
var _form := UiKit.FORM_DISC  # Bob's form in the scene being drawn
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
	if _t >= UP_FLAT and _t - delta < UP_FLAT and not _beats.is_empty() and _beats[_beat].get("scene") == "up":
		Sfx.play("sparkle")  # Bob turns 2D: the moment gets a sound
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
	_title_layer.draw_string(kf, Vector2((size.x - kw) * 0.5, y - fs - 6), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1,
			UiKit.SIZE_SMALL, Color(Palette.ACCENT, a))
	_title_layer.draw_string(f, Vector2((size.x - w) * 0.5, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(Palette.TEXT, a))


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
	_form = _form_of(scene, _t)
	var fn := "_scene_" + scene
	if has_method(fn):
		call(fn, c, u, _t)
	elif StoryLight.SCENES.has(scene):
		StoryLight.draw(self, scene, c, u, _t)
	elif StoryMomentum.SCENES.has(scene):
		StoryMomentum.draw(self, scene, c, u, _t)
	elif StoryThermo.SCENES.has(scene):
		StoryThermo.draw(self, scene, c, u, _t)
	elif StorySpin.SCENES.has(scene):
		StorySpin.draw(self, scene, c, u, _t)
	elif StoryDeep.SCENES.has(scene):
		StoryDeep.draw(self, scene, c, u, _t)
	elif StorySmash.SCENES.has(scene):
		StorySmash.draw(self, scene, c, u, _t)
	elif StorySpeed.SCENES.has(scene):
		StorySpeed.draw(self, scene, c, u, _t)
	elif StoryEM.SCENES.has(scene):
		StoryEM.draw(self, scene, c, u, _t)


## How far Bob has grown in a scene: a dot on his line (chapter 1 and the
## start of chapter 2), a disc with a face from the moment he notices "up".
func _form_of(scene: String, t: float) -> float:
	match scene:
		"void", "spark", "wake", "line", "nudge", "flag", "bored":
			return UiKit.FORM_DOT
		"up":
			return lerpf(UiKit.FORM_DOT, UiKit.FORM_DISC, ease(clampf((t - UP_FLAT) / UP_GROW, 0.0, 1.0), 0.5))
	return UiKit.FORM_DISC


func _bob(p: Vector2, u: float, look := Vector2.ZERO, mood := "normal", stretch := Vector2.ZERO) -> void:
	if mood == "normal" and fmod(_clock, 3.1) < 0.12:
		mood = "blink"
	UiKit.draw_bob(_stage, p, u * 0.55, look, stretch, mood, 1.0, _form)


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
		UiKit.draw_bob(_stage, c, u * 0.55 * grow, Vector2.ZERO, Vector2.ZERO, "sleep", 0.6, _form)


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
	# A dot has no eyes to open: it lights up (a ring of light), then glances
	# left and right by swaying.
	if t > 0.7 and t < 1.6:
		var k := (t - 0.7) / 0.9
		_stage.draw_arc(c, u * (0.6 + 1.6 * k), 0.0, TAU, 48, Color(Palette.BOB_GLOW, 0.5 * (1.0 - k)), 3.0, true)
	var sway := -sin(clampf((t - 1.3) / 1.4, 0.0, 1.0) * TAU) * u * 0.25
	_bob(c + Vector2(sway, -hop), u, look, mood)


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
		_text(c + Vector2(x + u * (0.6 + k * 0.8), -u * (0.9 + k * 1.8)), "z", int(u * (0.35 + k * 0.3)),
				Color(Palette.TEXT_DIM, 1.0 - k))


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
	var settled := UP_FLAT + UP_GROW
	var hop := absf(sin((t - settled) * 7.0)) * u * 0.5 if t > settled + 0.4 else 0.0
	var bp := base - Vector2(u * 1.4, hop)
	# Bob turns flat (Tom, 2026-12-18: this went under). Light rings run out
	# of him, a plane of grid unfolds round him, and "2D!" pops.
	var m := clampf((t - UP_FLAT) / UP_GROW, 0.0, 1.0)
	if m > 0.0:
		var sheet := ease(m, 0.4)
		var cell := u * 0.55
		for i in range(-3, 4):
			var a := Color(Palette.FIELD, 0.7 * sheet * (1.0 - absf(i) / 4.0))
			var off := i * cell * sheet
			var reach := cell * 3.0 * sheet
			_stage.draw_line(bp + Vector2(-reach, off), bp + Vector2(reach, off), a, 1.5)
			_stage.draw_line(bp + Vector2(off, -reach), bp + Vector2(off, reach), a, 1.5)
	if m > 0.0 and m < 1.0:
		_stage.draw_rect(Rect2(Vector2.ZERO, _stage.size), Color(1, 1, 1, 0.18 * (1.0 - m) * (1.0 - m)))
		UiKit.draw_glow(_stage, bp, u * (1.5 + 3.0 * (1.0 - m)), Color(Palette.BOB_GLOW, 0.7 * (1.0 - m)))
		for k in 2:
			var r := fposmod(m * 1.6 + k * 0.5, 1.0)
			_stage.draw_arc(bp, u * (0.6 + 4.0 * r), 0.0, TAU, 48, Color(Palette.BOB_GLOW, 0.9 * (1.0 - r)), 5.0, true)
	_bob(bp, u * (1.0 + 0.5 * sin(PI * m)), Vector2(1, -1), "wow" if t > 0.3 else "normal")
	if t > 0.3 and t < UP_FLAT:
		var pop := minf((t - 0.3) / 0.2, 1.0)
		_text(bp - Vector2(0, u * 1.1), "!", int(u * 0.8 * pop), Palette.ACCENT)
	if t > settled - 0.3:
		var pop2 := ease(minf((t - settled + 0.3) / 0.35, 1.0), 0.4)
		_text(bp + Vector2(-u * 1.8, -u * 1.2), "2D!", int(u * 1.2 * pop2), Palette.ACCENT)


func _scene_fall(c: Vector2, u: float, t: float) -> void:
	var floor_y := c.y + u * 2.0
	var half := _stage.size.x * 0.4
	_stage.draw_line(Vector2(c.x - half, floor_y + u * 0.55), Vector2(c.x + half, floor_y + u * 0.55), Palette.WALL_TOP,
			4.0)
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
		_stage.draw_colored_polygon(PackedVector2Array([d + Vector2(-u * 0.1, 0), d + Vector2(0, -u * 0.2),
				d + Vector2(u * 0.1, 0)]), Color(Palette.VELOCITY, 1.0 - k))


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


# ── Chapter 3: energy ───────────────────────────────────────────────────

func _floor(c: Vector2, u: float, y: float, half: float) -> void:
	_stage.draw_rect(Rect2(Vector2(c.x - half, y), Vector2(half * 2.0, u * 0.5)), Palette.WALL)
	_stage.draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), Palette.WALL_TOP, 4.0)


func _sandwich(p: Vector2, u: float, bite: float) -> void:
	# Two slices and a glowing, extremely dense filling.
	var w := u * 1.1
	UiKit.draw_glow(_stage, p, u * 1.4, Color(Palette.FIELD, 0.25))
	_stage.draw_rect(Rect2(p + Vector2(-w * 0.5, -u * 0.32), Vector2(w * (1.0 - bite), u * 0.18)), Color("e8c48a"))
	_stage.draw_rect(Rect2(p + Vector2(-w * 0.5, -u * 0.12), Vector2(w * (1.0 - bite), u * 0.12)), Palette.FIELD)
	_stage.draw_rect(Rect2(p + Vector2(-w * 0.5, 0.02 * u), Vector2(w * (1.0 - bite), u * 0.18)), Color("e8c48a"))


func _scene_sandwich(c: Vector2, u: float, t: float) -> void:
	var drift := c + Vector2(u * (2.6 - minf(t, 1.8) * 1.2), sin(t * 2.0) * u * 0.2 - u * 0.2)
	var bite := clampf((t - 2.0) / 0.6, 0.0, 1.0)
	if bite < 1.0:
		_sandwich(drift, u, bite)
	var mood := "wow" if t > 0.6 and t < 2.0 else ("happy" if t >= 2.6 else "normal")
	var chew := Vector2(0.08 * sin(t * 18.0), 0) if t > 2.0 and t < 2.8 else Vector2.ZERO
	_bob(c - Vector2(u * 0.6, 0), u, Vector2.RIGHT, mood, chew)


func _scene_heavy(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.44
	_rail(c, half)
	# The push arrow is the same size as before; Bob barely notices it.
	var x := u * 0.25 * maxf(0.0, t - 0.8) * maxf(0.0, t - 0.8)
	var p := c - Vector2(u * 1.5 - x, 0)
	if t > 0.4:
		UiKit.draw_arrow(_stage, p - Vector2(u * 2.4, 0), p - Vector2(u * 0.9, 0), Palette.ACCELERATION, 5.0)
	UiKit.draw_glow(_stage, p, u * 1.6, Color(Palette.FIELD, 0.2))
	UiKit.draw_bob(_stage, p, u * 0.75, Vector2.LEFT, Vector2(0, -0.12),
			"sleep" if fmod(t, 2.4) > 1.8 else "normal", 1.0, _form)
	_text(p - Vector2(0, u * 1.2), "×4", int(u * 0.55), Palette.FIELD)
	_text(c + Vector2(u * 2.6, -u * 1.3), "a = F / m", int(u * 0.5), Color(Palette.TEXT_DIM, clampf(t - 1.5, 0.0, 1.0)))


func _scene_cannon(c: Vector2, u: float, t: float) -> void:
	var floor_y := c.y + u * 2.0
	var half := _stage.size.x * 0.42
	_floor(c, u, floor_y, half)
	var mouth := Vector2(c.x - half * 0.8, floor_y - u * 0.7)
	var dir := Vector2(1, -1.2).normalized()
	# The cannon: a fat tube with a wheel.
	var back := mouth - dir * u * 1.5
	_stage.draw_line(back, mouth, Palette.WALL_EDGE, u * 0.75)
	_stage.draw_circle(back + Vector2(0, u * 0.35), u * 0.4, Palette.WALL_TOP)
	var tt := fmod(t, 3.2) - 0.5
	if tt < 0.0:
		return
	if tt < 0.25:
		UiKit.draw_glow(_stage, mouth + dir * u * 0.4, u * 1.5 * (1.0 - tt / 0.25), Color(Palette.ACCENT, 0.6))
	# A parabola: constant sideways speed, steady downward pull.
	var vx := u * 3.2
	var vy := -u * 5.2
	var g := u * 6.0
	var pts := PackedVector2Array()
	var land := (-vy + sqrt(vy * vy + 2.0 * g * (floor_y - u * 0.55 - mouth.y))) / g
	var k := minf(tt, land)
	for i in 30:
		var q := k * i / 29.0
		pts.append(mouth + Vector2(vx * q, vy * q + 0.5 * g * q * q))
	if pts.size() > 1:
		_stage.draw_polyline(pts, Color(Palette.TRAIL, 0.5), 3.0, true)
	var p: Vector2 = pts[pts.size() - 1]
	var vel := Vector2(vx, vy + g * k)
	_bob(p, u, vel.normalized(), "wow" if tt < land else "dead", vel.normalized() * 0.12 if tt < land else Vector2.ZERO)


func _scene_bounce(c: Vector2, u: float, t: float) -> void:
	var floor_y := c.y + u * 2.2
	var half := u * 1.6
	# A springy pad: zig-zag spring under a bright top.
	var pad := Rect2(Vector2(c.x - half, floor_y - u * 0.3), Vector2(half * 2.0, u * 0.3))
	var period := 1.6
	var ph := fmod(t, period) / period
	var y := 4.0 * ph * (1.0 - ph)  # 0 at the pad, 1 at the top
	var squish := clampf(0.06 - absf(ph - 0.0) , 0.0, 0.06) + clampf(ph - 0.94, 0.0, 0.06)
	_stage.draw_rect(pad, Palette.WALL_TOP)
	_stage.draw_line(pad.position, pad.position + Vector2(pad.size.x, 0), Palette.GOAL, 4.0)
	var top_y := floor_y - u * 0.3 - u * 0.55 - u * 3.4
	# The height Bob started from, and the height he always comes back to.
	var x := c.x + half + u * 0.8
	while x < c.x + half + u * 3.6:
		_stage.draw_line(Vector2(x, top_y), Vector2(x + 8, top_y), Color(Palette.TEXT_DIM, 0.7), 2.0)
		x += 16.0
	_text(Vector2(c.x + half + u * 2.2, top_y - u * 0.25), "same height", int(u * 0.38), Palette.TEXT_DIM)
	var p := Vector2(c.x, floor_y - u * 0.3 - u * 0.55 - y * u * 3.4)
	_bob(p, u, Vector2.DOWN if ph > 0.5 else Vector2.UP, "happy" if y > 0.8 else "wow", Vector2(0, -1) * squish * 4.0)


func _scene_budget(c: Vector2, u: float, t: float) -> void:
	# A swing between height and speed: one bar, two colours, constant length.
	var floor_y := c.y + u * 2.0
	var ph := 0.5 + 0.5 * sin(t * 2.0)  # 1 = at the top, 0 = at the bottom
	var x := c.x - u * 2.2 + cos(t * 2.0) * u * 1.6
	var p := Vector2(x, floor_y - u * 0.6 - ph * u * 2.8)
	var path := PackedVector2Array()
	for i in 41:
		var a := -PI * 0.5 + PI * i / 40.0
		path.append(Vector2(c.x - u * 2.2 + sin(a) * u * 1.6, floor_y - u * 0.6 - u * 2.8 * (sin(a) * sin(a))))
	_stage.draw_polyline(path, Color(Palette.TRAIL, 0.25), 3.0, true)
	_bob(p, u * 0.8, Vector2.RIGHT, "happy")
	var bar := Rect2(Vector2(c.x + u * 0.8, floor_y - u * 3.4), Vector2(u * 0.9, u * 3.2))
	var h := bar.size.y * ph
	_stage.draw_rect(Rect2(bar.position + Vector2(0, bar.size.y - h), Vector2(bar.size.x, h)), Color(Palette.FIELD, 0.85))
	_stage.draw_rect(Rect2(bar.position, Vector2(bar.size.x, bar.size.y - h)), Color(Palette.VELOCITY, 0.85))
	_stage.draw_rect(bar, Palette.TEXT_DIM, false, 2.0)
	var lx := bar.end.x + u * 1.3
	_text(Vector2(lx, bar.position.y + u * 0.4), "speed", int(u * 0.42), Palette.VELOCITY)
	_text(Vector2(lx, bar.end.y - u * 0.1), "height", int(u * 0.42), Palette.FIELD)


# ── Chapter 4: fields ───────────────────────────────────────────────────

func _field_arrow(p: Vector2, v: Vector2, u: float, alpha: float) -> void:
	if v.length() < 0.01:
		return
	var d := v.normalized()
	var n := Vector2(-d.y, d.x)
	var len := u * 0.35 * clampf(v.length(), 0.3, 1.4)
	_stage.draw_line(p - d * len, p + d * len, Color(Palette.FIELD, 0.5 * alpha), 2.0, true)
	_stage.draw_polyline(PackedVector2Array([p + d * len - d * 6 + n * 5, p + d * len, p + d * len - d * 6 - n * 5]),
			Color(Palette.FIELD, 0.7 * alpha), 2.0, true)


func _scene_flow(c: Vector2, u: float, t: float) -> void:
	# A swirling vector field; Bob drifts along with it.
	var s := _stage.size
	var a := clampf(t / 0.8, 0.0, 1.0)
	var step := u * 1.2
	var y := step * 0.5
	while y < s.y:
		var x := step * 0.5
		while x < s.x:
			var q := Vector2(x, y) - c
			_field_arrow(Vector2(x, y), Vector2(-q.y, q.x).normalized() * (0.6 + 0.6 * sin(q.length() / u)), u, a)
			x += step
		y += step
	var ang := t * 0.7
	var p := c + Vector2.from_angle(ang) * u * 2.6
	_bob(p, u, Vector2.from_angle(ang + PI * 0.5), "wow")


func _heavy_thing(p: Vector2, u: float, t: float) -> void:
	UiKit.draw_glow(_stage, p, u * 2.4, Color(Palette.FIELD, 0.22 + 0.06 * sin(t * 3.0)))
	for i in 3:
		var k := fposmod(t * 0.5 + i / 3.0, 1.0)
		_stage.draw_arc(p, u * (2.4 - 2.0 * k), 0, TAU, 48, Color(Palette.FIELD, 0.35 * k), 2.0, true)
	_stage.draw_circle(p, u * 0.42, Color("05060b"))
	_stage.draw_arc(p, u * 0.42, 0, TAU, 32, Color(Palette.FIELD, 0.9), 2.5, true)


func _scene_well(c: Vector2, u: float, t: float) -> void:
	var w := c + Vector2(u * 1.6, 0)
	var a := clampf(t / 0.8, 0.0, 1.0)
	for i in 12:
		var dir := Vector2.from_angle(TAU * i / 12.0)
		for r in [1.6, 2.6]:
			_field_arrow(w + dir * u * r, -dir * (1.6 / r), u, a)
	_heavy_thing(w, u, t)
	var p := c - Vector2(u * 2.8, 0) + Vector2(sin(t * 1.3) * u * 0.15 + minf(t, 2.0) * u * 0.15, 0)
	_bob(p, u, Vector2.RIGHT, "wow" if t > 1.0 else "normal", Vector2(0.1, 0) if t > 1.0 else Vector2.ZERO)


func _scene_orbit(c: Vector2, u: float, t: float) -> void:
	_heavy_thing(c, u * 0.8, t)
	var r := u * 2.6
	_stage.draw_arc(c, r, 0, TAU, 64, Color(Palette.TRAIL, 0.12), 2.0, true)
	var ang := -PI * 0.5 + t * 1.4
	var p := c + Vector2.from_angle(ang) * r
	var tangent := Vector2.from_angle(ang + PI * 0.5)
	# Trail: the last bit of the orbit.
	var pts := PackedVector2Array()
	for i in 16:
		pts.append(c + Vector2.from_angle(ang - 1.2 + 1.2 * i / 15.0) * r)
	_stage.draw_polyline(pts, Color(Palette.TRAIL, 0.5), 3.0, true)
	UiKit.draw_arrow(_stage, p + tangent * u * 0.6, p + tangent * u * 1.6, Palette.VELOCITY, 4.0)
	UiKit.draw_arrow(_stage, p - (p - c).normalized() * u * 0.6, p - (p - c).normalized() * u * 1.4,
			Palette.ACCELERATION, 4.0)
	_bob(p, u * 0.8, tangent, "happy")


func _scene_tug(c: Vector2, u: float, t: float) -> void:
	var l := c - Vector2(u * 3.2, 0)
	var r := c + Vector2(u * 3.2, 0)
	_heavy_thing(l, u * 0.8, t)
	_heavy_thing(r, u * 0.8, t + 0.7)
	var wob := sin(t * 2.2) * u * 0.25 * maxf(0.0, 1.0 - t / 3.0)
	var p := c + Vector2(wob, 0)
	var pull := u * (1.4 + wob / u)
	UiKit.draw_arrow(_stage, p - Vector2(u * 0.6, 0), p - Vector2(u * 0.6 + pull, 0), Palette.ACCELERATION, 4.0)
	UiKit.draw_arrow(_stage, p + Vector2(u * 0.6, 0), p + Vector2(u * 0.6 + u * 2.8 - pull, 0), Palette.ACCELERATION, 4.0)
	_bob(p, u, Vector2.ZERO, "happy" if t > 2.5 else "wow")
	if t > 2.5:
		_text(p - Vector2(0, u * 1.1), "= 0", int(u * 0.6), Color(Palette.GOAL, clampf(t - 2.5, 0.0, 1.0)))


func _scene_feel(c: Vector2, u: float, t: float) -> void:
	# Every arrow of the field at once, and Bob in the middle of it, glowing.
	var s := _stage.size
	var w1 := c + Vector2(-u * 3.0, u * 0.6)
	var w2 := c + Vector2(u * 3.4, -u * 0.8)
	var a := clampf(t / 1.2, 0.0, 1.0)
	var step := u * 1.1
	var y := step * 0.5
	while y < s.y:
		var x := step * 0.5
		while x < s.x:
			var p := Vector2(x, y)
			var f := Vector2.ZERO
			for w in [w1, w2]:
				var d: Vector2 = w - p
				f += d.normalized() * u * u * 2.0 / maxf(d.length_squared(), u * u)
			_field_arrow(p, f, u, a * (0.6 + 0.4 * sin(t * 3.0 + x * 0.02 + y * 0.03)))
			x += step
		y += step
	_heavy_thing(w1, u * 0.6, t)
	_heavy_thing(w2, u * 0.6, t + 1.0)
	UiKit.draw_glow(_stage, c, u * (1.6 + 0.4 * sin(t * 4.0)), Color(Palette.BOB_GLOW, 0.35 * a))
	_bob(c, u, Vector2.UP, "happy")


# ── Chapter 5: oscillations ─────────────────────────────────────────────

func _spring_cup(base: Vector2, p: Vector2, u: float, with_bob := true, look := Vector2.ZERO, mood := "normal") -> void:
	UiKit.draw_spring(_stage, base, p - Vector2(u * 0.75, 0), u * 0.7, Color(Palette.TEXT_DIM, 0.8))
	_stage.draw_rect(Rect2(base - Vector2(u * 0.3, u * 0.8), Vector2(u * 0.3, u * 1.6)), Palette.WALL_TOP)
	UiKit.draw_cup(_stage, p + Vector2(0, u * 0.18), u * 0.75, Vector2.UP, Palette.BOB_GLOW)
	if with_bob:
		_bob(p, u, look, mood)


func _scene_springy(c: Vector2, u: float, t: float) -> void:
	var base := c - Vector2(u * 5.0, 0)
	var x := sin(t * 2.4) * u * 1.8 * clampf(t / 0.6, 0.0, 1.0)
	var p := c + Vector2(x, 0)
	# Bob drops into the cup, then rides along.
	var fall := clampf(1.0 - t / 0.5, 0.0, 1.0)
	_spring_cup(base, p, u, false)
	var bp := p - Vector2(0, u * 3.0 * fall * fall)
	_bob(bp, u, Vector2(signf(cos(t * 2.4)), 0) if t > 0.6 else Vector2.DOWN, "wow" if t > 0.6 else "normal",
		Vector2(0, 0.15) if fall > 0.0 else Vector2.ZERO)


func _scene_repeat(c: Vector2, u: float, t: float) -> void:
	# The cup above, and its position over time drawn below as a curve.
	var w := 2.4
	var top := c - Vector2(0, u * 1.4)
	var x := sin(t * w) * u * 1.8
	_spring_cup(top - Vector2(u * 5.0, 0), top + Vector2(x, 0), u, true, Vector2(signf(cos(t * w)), 0))
	var y0 := c.y + u * 1.9
	var left := c.x - u * 4.5
	var pts := PackedVector2Array()
	var span := u * 9.0
	for i in 90:
		var k := i / 89.0
		var tt := t - (1.0 - k) * 4.0
		pts.append(Vector2(left + k * span, y0 - sin(tt * w) * u * 0.9))
	_stage.draw_polyline(pts, Color(Palette.TRAIL, 0.6), 3.0, true)
	# One period, marked between two equal crests.
	var period := TAU / w
	var k0 := 1.0 - fposmod(t - PI * 0.5 / w, period) / 4.0
	for j in 2:
		var kx := k0 - j * period / 4.0
		if kx >= 0.0 and kx <= 1.0:
			var px := left + kx * span
			_stage.draw_line(Vector2(px, y0 - u * 1.2), Vector2(px, y0 + u * 1.0), Color(Palette.FIELD, 0.5), 2.0)
	if k0 - period / 4.0 >= 0.0:
		var a := left + (k0 - period / 4.0) * span
		var b := left + k0 * span
		UiKit.draw_arrow(_stage, Vector2(a, y0 + u * 1.2), Vector2(b, y0 + u * 1.2), Color(Palette.FIELD, 0.8), 2.5)
		_text(Vector2((a + b) * 0.5, y0 + u * 1.85), "T", int(u * 0.5), Palette.FIELD)


func _scene_pump(c: Vector2, u: float, t: float) -> void:
	# A swing grows with pushes in time, then calms with pushes against it.
	var pivot := c - Vector2(0, u * 2.6)
	var length := u * 3.6
	var w := 2.2
	var grow := clampf(t / 2.8, 0.0, 1.0)
	var calm := clampf((t - 3.4) / 2.2, 0.0, 1.0)
	var amp := 0.12 + 0.75 * grow - 0.8 * calm
	amp = maxf(0.05, amp)
	var ang := amp * sin(t * w)
	var p := pivot + Vector2(sin(ang), cos(ang)) * length
	UiKit.draw_rod(_stage, pivot, p, Color(Palette.TEXT_DIM, 0.7))
	UiKit.draw_cup(_stage, p + Vector2(0, u * 0.18), u * 0.75, Vector2.UP, Palette.BOB_GLOW)
	var dir := Vector2(signf(cos(t * w)), 0)
	if t < 3.0 or t > 3.4:
		var along := t < 3.0
		var arrow_dir := dir if along else -dir
		var col := Palette.ACCELERATION if along else Palette.VELOCITY
		UiKit.draw_arrow(_stage, p - arrow_dir * u * 1.7, p - arrow_dir * u * 0.8, col, 4.0)
	_bob(p, u, dir, "wow" if t < 3.2 else "normal")


func _scene_tick(c: Vector2, u: float, t: float) -> void:
	# Same rope length, big and small swing, same beat.
	var w := 2.0
	var length := u * 3.2
	for i in 2:
		var pivot := c + Vector2((-1.0 if i == 0 else 1.0) * u * 2.6, -u * 2.2)
		var amp := 0.75 if i == 0 else 0.12
		var ang := amp * sin(t * w)
		var p := pivot + Vector2(sin(ang), cos(ang)) * length
		var col := Palette.TEXT_DIM if i == 0 else Palette.FIELD
		UiKit.draw_rod(_stage, pivot, p, Color(col, 0.7))
		var flash := clampf(1.0 - absf(fposmod(t * w / PI + 0.5, 1.0) - 0.5) * 8.0, 0.0, 1.0)
		if i == 0:
			UiKit.draw_cup(_stage, p + Vector2(0, u * 0.18), u * 0.75, Vector2.UP, Palette.BOB_GLOW)
			_bob(p, u, Vector2(signf(cos(t * w)), 0), "happy" if flash > 0.3 else "normal")
		else:
			UiKit.draw_glow(_stage, p, u * (0.8 + 0.8 * flash), Color(Palette.FIELD, 0.2 + 0.4 * flash))
			_stage.draw_circle(p, u * 0.25, Palette.FIELD)
		if flash > 0.0:
			_text(pivot - Vector2(0, u * 0.4), "tick", int(u * 0.45), Color(Palette.FIELD, flash))


func _scene_wobble(c: Vector2, u: float, t: float) -> void:
	BobForms.draw_hero(_stage, c, u * 0.55, t, "wave_bob")


# ── Chapter 6: waves ────────────────────────────────────────────────────

## A rope across the stage whose height (in units of u, up positive) is
## shape(x in -1..1).
func _rope(c: Vector2, u: float, half: float, shape: Callable) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 81:
		var k := -1.0 + 2.0 * i / 80.0
		pts.append(c + Vector2(k * half, -float(shape.call(k)) * u))
	_stage.draw_polyline(pts, Color(Palette.TRAIL, 0.15), 8.0, true)
	_stage.draw_polyline(pts, Color(Palette.TEXT_DIM, 0.95), 3.0, true)
	return pts


static func _bump(k: float, centre: float, width: float) -> float:
	var q := (k - centre) / width
	return exp(-q * q)


func _scene_flick(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.4
	var centre := -1.0 + fposmod(t * 0.45, 2.6) - 0.15
	_rope(c, u, half, func(k: float) -> float: return 1.6 * _bump(k, centre, 0.13))
	_bob(c - Vector2(half + u * 0.2, 0), u, Vector2.RIGHT, "wow" if centre > -0.6 else "normal")
	# A little dot painted on the rope only goes up and down.
	var dot_k := 0.35
	var dot := c + Vector2(dot_k * half, -1.6 * _bump(dot_k, centre, 0.13) * u)
	_stage.draw_circle(dot, u * 0.16, Palette.ACCELERATION)


func _scene_meet(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.4
	var x := fposmod(t * 0.4, 1.8) - 0.9
	var d := (x + 0.9) * 1.1
	var shape := func(k: float) -> float: return _bump(k, -1.0 + d, 0.13) + _bump(k, 1.0 - d, 0.13)
	_rope(c, u * 1.3, half, shape)
	var top := float(shape.call(0.0))
	_bob(c - Vector2(0, (1.3 * top + 0.6) * u), u, Vector2.ZERO, "wow" if top > 1.2 else "normal")


func _scene_stand(c: Vector2, u: float, t: float) -> void:
	var half := _stage.size.x * 0.4
	_rope(c, u, half, func(k: float) -> float: return 1.4 * sin(k * PI * 2.0) * cos(t * 3.0))
	# The still points: little glowing markers that never move.
	for n in 5:
		var k := -1.0 + n * 0.5
		var p := c + Vector2(k * half, 0)
		UiKit.draw_glow(_stage, p, u * 0.7, Color(Palette.GOAL, 0.25))
		_stage.draw_circle(p, u * 0.12, Palette.GOAL)
	_bob(c + Vector2(-0.5 * half, -u * 0.6), u, Vector2.RIGHT, "happy")


func _scene_ripples(c: Vector2, u: float, t: float) -> void:
	var a := c + Vector2(-u * 1.6, u * 2.2)
	var b := c + Vector2(u * 1.6, u * 2.2)
	var lam := u * 1.3
	for src in [a, b]:
		for n in 6:
			var r := fposmod(t * u * 1.2, lam) + n * lam
			_stage.draw_arc(src, r, PI, TAU, 40, Color(Palette.FIELD, 0.4 * (1.0 - n / 6.0)), 2.0, true)
		_stage.draw_circle(src, u * 0.2, Palette.FIELD)
	# The calm lines, where the two sets of ripples always cancel.
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 12:
			var y := c.y + u * 2.0 - i * u * 0.5
			var dy := c.y + u * 2.2 - y
			pts.append(Vector2(c.x + side * (u * 0.65 + dy * 0.28), y))
		_stage.draw_polyline(pts, Color(Palette.GOAL, 0.55), 3.0, true)
	_bob(c + Vector2(u * 0.65 + u * 1.7 * 0.28, -u * 0.3), u * 0.8, Vector2.DOWN, "wow")


func _scene_wavebob(c: Vector2, u: float, t: float) -> void:
	BobForms.draw_hero(_stage, c, u * 0.6, t, "wave_bob")
