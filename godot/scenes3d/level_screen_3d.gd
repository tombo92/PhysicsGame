extends Control
## A level of "Another Direction" (dimensions 3): Sim3D plus the 3D world
## view (world_3d.gd) under a 2D HUD. Same contract as LevelScreen: setup()
## then add to the tree; emits finished(next). Only the 3D engine has
## Node3D, so main.gd loads this file by path (never preload it from 2D code).
##
## Flow: briefing card -> play (sim fixed-step, paused while a view ring
## swings the camera) -> result card on a win; a fall or a missed flight
## shows Bob's line and resets after FAIL_RESET s.
## On the web the screen publishes window.bobLevel3d = {view, state, time,
## swings} for tests/web/play_levels.py.

signal finished(next: bool)

const WorldView := preload("res://scenes3d/world_3d.gd")

const HINT_SECONDS := 2.0
const FAIL_RESET := 1.6
const RESULT_DELAY := 0.5
const HINT_AFTER_FAILS := 2
const HINT_COLOR := Color("8aa2ff")

var level: LevelData
var has_next := false
var index := 0
var sim: Sim3D

var _world: Node3D  # WorldView (world_3d.gd)
var _acc := 0.0
var _started := false
var _resolved := false
var _hint_left := 0.0
var _fail_left := -1.0
var _result_left := -1.0
var _fails := 0
var _swings := 0
var _hud: Control
var _briefing: Control
var _result: Control
var _result_title: Label
var _result_body: Label
var _result_next: Button
var _speech: Label
var _clock: Label
var _launch_hint: Label
var _js_state = null


func setup(p_level: LevelData, p_has_next: bool, p_index: int) -> void:
	level = p_level
	has_next = p_has_next
	index = p_index


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sim = Sim3D.from_level(level.sim3d_def())
	_world = WorldView.new()
	add_child(_world)
	_world.setup(sim)
	get_viewport().size_changed.connect(_world.fit_camera)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_build_top_bar()
	_build_speech()
	_build_result()
	_build_briefing()
	EnginePrefetch.maybe_start(level.id)
	if OS.has_feature("web"):
		var page = JavaScriptBridge.get_interface("window")
		if page != null:
			_js_state = JavaScriptBridge.create_object("Object")
			page.bobLevel3d = _js_state
	_publish()


func _process(delta: float) -> void:
	_hint_left = maxf(0.0, _hint_left - delta)
	if _started and not _resolved and _fail_left < 0.0 and not _world.is_swinging():
		_step_sim(delta)
	if _fail_left >= 0.0:
		_fail_left -= delta
		if _fail_left < 0.0:
			_restart()
	if _result_left >= 0.0:
		_result_left -= delta
		if _result_left < 0.0:
			_show_result()
	_update_clock()
	_launch_hint.visible = _started and sim.in_launcher
	_hud.queue_redraw()
	_publish()


func _step_sim(delta: float) -> void:
	_acc = minf(_acc + delta, 0.1)
	var stick := BobInput.get_push()
	var was_grounded := sim.grounded
	var stop := sim.stop
	while _acc >= Sim3D.DT:
		_acc -= Sim3D.DT
		var vy := sim.vel.y
		sim.step(stick)
		if sim.just_hopped:
			Sfx.play("boing", 1.3)
		if sim.just_launched:
			Sfx.play("whoosh")
		if sim.mode == "body" and sim.grounded and not was_grounded and vy < -4.0:
			_world.land(-vy)
		was_grounded = sim.grounded
		if sim.state == Sim3D.State.WON:
			_on_won()
			return
		if sim.state == Sim3D.State.LOST:
			_on_lost()
			return
		if sim.just_gated >= 0:
			_swings += 1
			_acc = 0.0
			_world.swing()
			Sfx.play("chime")
			if sim.view_name() == "floor":
				_hint_left = HINT_SECONDS + WorldView.SWING
			return
	if sim.stop != stop:
		Sfx.play("tick", 1.0 + 0.1 * sim.stop)


func _unhandled_input(event: InputEvent) -> void:
	if _briefing.visible and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_start()


func _gui_input(event: InputEvent) -> void:
	if not _started or _resolved:
		return
	if BobInput.handle_pointer(event):
		accept_event()


# ── win, lose, restart ──────────────────────────────────────────────────

func _on_won() -> void:
	_resolved = true
	BobInput.release_pointer()
	Sfx.play("win")
	Sfx.haptic(40)
	Music.duck(1.4)
	var beat := level.par_time > 0.0 and sim.time <= level.par_time
	var result: Dictionary = GameProgress.complete(level, beat)
	ArcadeScore.submit(Trophies.score(GameProgress.model))
	var body := PackedStringArray([level.line("win", "Bob made it. In three directions, even.")])
	if not result.new_physics.is_empty():
		body.append("New idea: %s." % ", ".join(PackedStringArray(result.new_physics)).replace("_", " "))
	if level.par_time > 0.0:
		if beat:
			body.append("Clock star! %s s, under %s s.%s" % [_num(sim.time), _num(level.par_time),
					"" if result.new_clock_star else " (Already yours.)"])
		else:
			body.append("Done in %s s. Under %s s earns the clock star." % [_num(sim.time), _num(level.par_time)])
	var evolved: Dictionary = result.evolved_to
	if not evolved.is_empty():
		body.append("Bob evolved into %s! %s" % [evolved.get("name", "?"), evolved.get("blurb", "")])
	_result_title.text = "Bob evolved!" if not evolved.is_empty() else "Bob made it!"
	_result_body.text = "\n\n".join(body)
	_result_next.visible = has_next
	_result_left = RESULT_DELAY


func _on_lost() -> void:
	_fails += 1
	BobInput.release_pointer()
	Sfx.play("fail")
	Sfx.haptic(70)
	var fallback := "Bob flew off into nowhere. Curling up again." if sim.mode == "point" \
		else "Bob fell off. Depth is tricky. Trying again."
	var text := level.line("fail_hazard", fallback)
	if _fails >= HINT_AFTER_FAILS and level.line("hint") != "":
		text += "\n" + level.line("hint")
	_say(text)
	_fail_left = FAIL_RESET


func _restart() -> void:
	sim.reset()
	_world.restart()
	_acc = 0.0
	_fail_left = -1.0
	_result_left = -1.0
	_resolved = false
	_result.visible = false
	if _fails < HINT_AFTER_FAILS:
		_speech.get_parent().visible = false


func _show_result() -> void:
	_result.visible = true
	_result.modulate.a = 0.0
	create_tween().tween_property(_result, "modulate:a", 1.0, 0.25)
	if _result_title.text == "Bob evolved!":
		Sfx.play("sparkle")
	UiKit.focus_if_keyboard(_result_next if has_next else null)


func _say(text: String) -> void:
	_speech.text = text
	_speech.get_parent().visible = true


static func _num(x: float) -> String:
	var s := "%.1f" % x
	return s.trim_suffix(".0")


# ── HUD ─────────────────────────────────────────────────────────────────

func _build_top_bar() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 12
	top.offset_right = -16
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.add_child(IconButton.make("back", func(): finished.emit(false), "Menu"))
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", -4)
	top.add_child(names)
	names.add_child(UiKit.label("LEVEL %d · 3D" % (index + 1), UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600))
	var title := UiKit.label(level.title, UiKit.SIZE_BODY + 2, Palette.TEXT, 600)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(title)
	_clock = UiKit.label("", UiKit.SIZE_SMALL, Palette.TEXT_DIM, 600)
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_clock)
	top.add_child(IconButton.make("help", func(): _say(_help_text()), "What was the goal?"))
	top.add_child(IconButton.make("restart", _restart, "Restart"))
	_launch_hint = UiKit.label("left / right: speed   ·   hold down: launch", UiKit.SIZE_SMALL, Palette.TEXT_DIM, 600)
	_launch_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_launch_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_launch_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_launch_hint.offset_top = -44
	_launch_hint.offset_bottom = -16
	_launch_hint.visible = false
	add_child(_launch_hint)


func _help_text() -> String:
	var lines := level.intro_lines()
	if level.line("hint") != "":
		lines.append(level.line("hint"))
	return "\n".join(lines)


func _update_clock() -> void:
	if level.par_time <= 0.0 or not _started:
		_clock.text = ""
		return
	var left := level.par_time - sim.time
	# Plain text: the web build's font has no star or arrow glyphs.
	_clock.text = "star %d s" % ceili(left) if left > 0.0 else "%s s" % _num(snappedf(sim.time, 0.1))
	_clock.add_theme_color_override("font_color", Palette.ACCENT if left > 0.0 else Palette.TEXT_FAINT)


func _build_speech() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(Palette.PANEL, 0.92), 16, Palette.PANEL_EDGE, 2, 14))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 96
	panel.custom_minimum_size.x = 420
	_speech = UiKit.label("", UiKit.SIZE_BODY - 2, Palette.TEXT)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_speech)
	panel.visible = false
	add_child(panel)


func _build_briefing() -> void:
	_briefing = _card_layer()
	var col: VBoxContainer = _briefing.get_meta("col")
	col.add_child(UiKit.label("LEVEL %d · 3D" % (index + 1), UiKit.SIZE_SMALL, Palette.ACCENT, 600))
	col.add_child(UiKit.label(level.title, UiKit.SIZE_TITLE, Palette.TEXT, 700))
	var text := UiKit.label("\n".join(level.intro_lines()), UiKit.SIZE_BODY, Palette.TEXT_DIM)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(text)
	var how := "Stick or arrow keys: walk. Up hops in the side view and walks away in the top view." \
		if sim.mode == "body" else "Left and right pick a speed, hold down to launch."
	var tip := UiKit.label(how, UiKit.SIZE_SMALL, HINT_COLOR, 600)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	var go := UiKit.button("Go", _start, true)
	go.custom_minimum_size.y = 64
	col.add_child(go)
	_briefing.visible = true
	UiKit.focus_if_keyboard(go)


func _start() -> void:
	_briefing.visible = false
	_started = true
	_acc = 0.0


func _build_result() -> void:
	_result = _card_layer()
	var col: VBoxContainer = _result.get_meta("col")
	_result_title = UiKit.label("", UiKit.SIZE_TITLE + 4, Palette.TEXT, 700)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_result_title)
	_result_body = UiKit.label("", UiKit.SIZE_BODY, Palette.TEXT_DIM)
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_result_body)
	_result_next = UiKit.button("Next level", func(): finished.emit(true), true)
	_result_next.custom_minimum_size.y = 68
	col.add_child(_result_next)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for b in [UiKit.button("Again", _restart), UiKit.button("Menu", func(): finished.emit(false))]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


## A dimmed full-screen layer with a centred card; the card's column is in
## meta "col". Hidden at first.
func _card_layer() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_BOTTOM, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Palette.PANEL, 22, Palette.PANEL_EDGE, 2, 26))
	card.custom_minimum_size.x = 460
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	layer.set_meta("col", col)
	layer.visible = false
	return layer


func _draw_hud() -> void:
	if not _started or _resolved:
		return
	var hint := _hint_left > 0.0 and sim.view_name() == "floor"
	var r := BobInput.stick_radius()
	if BobInput.pointer_active:
		var a := BobInput.pointer_anchor
		_hud.draw_arc(a, r, 0, TAU, 48, Color(Palette.TEXT, 0.25), 3.0, true)
		var knob := a + (BobInput.pointer_current - a).limit_length(r)
		_hud.draw_circle(knob, 18, Color(Palette.BOB_GLOW, 0.8))
		if hint:
			_draw_away_glyph(a, r)
	elif hint:
		var c := Vector2(_hud.size.x * 0.5, _hud.size.y - r - 40)
		_hud.draw_arc(c, r, 0, TAU, 48, Color(Palette.TEXT, 0.12), 2.0, true)
		_draw_away_glyph(c, r)
	if sim.in_launcher:
		_draw_speed_stops()


## "Up = away" on the stick ring after a swing into the view from above.
func _draw_away_glyph(c: Vector2, r: float) -> void:
	var col := Color(HINT_COLOR, clampf(_hint_left / 0.4, 0.0, 1.0))
	var tip := c + Vector2(0, -r - 34)
	_hud.draw_line(c + Vector2(0, -r + 6), tip + Vector2(0, 8), col, 5.0, true)
	_hud.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-14, 18), tip + Vector2(14, 18)]), col)
	var f := UiKit.font(600)
	var w := f.get_string_size("away", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL).x
	_hud.draw_string(f, tip + Vector2(-w * 0.5, -10), "away", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL, col)


## The launcher's speed stops as dots above the hint, the chosen one big,
## with a ring that fills while the player holds down to launch.
func _draw_speed_stops() -> void:
	var n: int = (sim.launcher.get("speeds", [1.0]) as Array).size()
	var gap := 44.0
	var y := _hud.size.y - 84.0
	var x0 := _hud.size.x * 0.5 - gap * (n - 1) * 0.5
	for i in n:
		var p := Vector2(x0 + gap * i, y)
		var on := i == sim.stop
		_hud.draw_circle(p, 13.0 if on else 7.0, Palette.ACCENT if on else Color(Palette.TEXT, 0.35))
		if on and sim.launch_progress() > 0.0:
			_hud.draw_arc(p, 20.0, -PI * 0.5, -PI * 0.5 + TAU * sim.launch_progress(), 32, Palette.GOAL, 4.0, true)


func _publish() -> void:
	if _js_state == null:
		return
	_js_state.view = sim.view_name()
	_js_state.state = ["playing", "won", "lost"][sim.state]
	_js_state.started = _started
	_js_state.time = sim.time
	_js_state.swings = _swings
