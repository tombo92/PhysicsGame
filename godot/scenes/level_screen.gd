class_name LevelScreen
extends Control
## One level: world view, HUD, Bob's speech bubble and the result card.
## Owns a LevelSession and feeds it the abstracted push each frame.
##
## Touch first: drag anywhere that is not a button to push Bob; every
## button is at least thumb-sized; the layout works in portrait and
## landscape.

signal finished(next: bool)

const FAIL_RESET_DELAY := 1.3
const HINT_AFTER_FAILS := 2
const RESULT_DELAY := 0.7

var level: LevelData
var has_next := false
var number := 0
var session: LevelSession

var _view: WorldView
var _title: Label
var _fuel_box: Control
var _fuel_bar: ProgressBar
var _v_chip: Label
var _a_chip: Label
var _speech: Label
var _speech_more: Control
var _bubble: PanelContainer
var _top: HBoxContainer
var _stats: HBoxContainer
var _restart_button: Control
var _root: VBoxContainer
var _rotate_tip: Label
var _hint: Control
var _overlay: Control
var _card: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_next: Button
var _overlay_menu: Button
var _overlay_star: Control
var _overlay_col: VBoxContainer
var _overlay_buttons: HBoxContainer

var _lines := PackedStringArray()
var _line_index := 0
var _fails := 0
var _fail_timer := 0.0
var _result_timer := -1.0
var _resolved := false
var _clock := 0.0
var _had_fuel := true
var _last_tick := -1
## The time limit ticks for its last few seconds.
const TICK_SECONDS := 5


func setup(p_level: LevelData, p_has_next: bool, p_index := 0) -> void:
	level = p_level
	has_next = p_has_next
	number = p_index + 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	session = LevelSession.new(level)
	_build_ui()
	_view.set_session(session)
	_view.bonked.connect(func(strength: float):
		Sfx.play("bonk", lerpf(1.2, 0.8, strength))
		Sfx.haptic(int(8 + 14 * strength)))
	_view.hopped.connect(func():
		Sfx.play("whoosh", 1.3)
		Sfx.haptic(12))
	_view.ticked.connect(_on_ticked)
	_view.boinged.connect(func(strength: float):
		Sfx.play("boing", lerpf(0.9, 1.15, strength))
		Sfx.haptic(int(10 + 10 * strength)))
	_lines = level.intro_lines()
	_lines.append("Goal: %s. Push with %s." % [", ".join(level.objectives), BobInput.push_hint()])
	_show_line(0)
	resized.connect(_relayout)
	_relayout()


func _process(delta: float) -> void:
	_clock += delta
	if session.state == LevelSession.State.PLAYING:
		session.set_push(BobInput.get_push())
		session.advance(delta)
		_play_running_sounds()
		if session.state == LevelSession.State.WON:
			_on_won()
		elif session.state == LevelSession.State.LOST:
			_on_lost()
	elif session.state == LevelSession.State.LOST:
		_fail_timer -= delta
		if _fail_timer <= 0.0:
			_restart()
	if _result_timer > 0.0:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_show_result()
	_update_hud()
	_hint.queue_redraw()
	_speech_more.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if BobInput.handle_pointer(event):
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_level"):
		_restart()
	elif event.is_action_pressed("back_to_menu"):
		finished.emit(false)
	elif event.is_action_pressed("confirm") and _overlay.visible and has_next:
		finished.emit(true)
	else:
		return
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	BobInput.release_pointer()
	Sfx.stop_push()


## Sounds that follow the level as it runs: the push hiss, the juice
## running dry, and a tick for the last seconds on the clock.
func _play_running_sounds() -> void:
	if session.state != LevelSession.State.PLAYING:
		Sfx.stop_push()
		return
	Sfx.set_push(session.current_push().length())
	var has_fuel := session.fuel_left > 0.0
	if _had_fuel and not has_fuel:
		Sfx.play("sputter")
		Sfx.haptic(30)
	_had_fuel = has_fuel
	if level.time_limit > 0.0:
		var left := int(ceilf(level.time_limit - session.elapsed))
		if left <= TICK_SECONDS and left > 0 and left != _last_tick:
			Sfx.play("tick", 1.0 + 0.08 * (TICK_SECONDS - left))
		_last_tick = left


## The clock pendulum ticks low, Bob's own swing ticks high: when they
## line up the player hears the beat (chapter 5).
func _on_ticked(clock: bool) -> void:
	Sfx.play("tick", 0.62 if clock else 0.95)


func _restart() -> void:
	session.reset()
	_had_fuel = true
	_last_tick = -1
	_view.clear_trail()
	_overlay.visible = false
	_resolved = false
	_result_timer = -1.0


func _on_won() -> void:
	if _resolved:
		return
	_resolved = true
	BobInput.release_pointer()
	_view.celebrate()
	Sfx.stop_push()
	Sfx.play("win")
	Sfx.haptic(40)
	Music.duck(1.4)
	var result: Dictionary = GameProgress.complete(level)
	var body := PackedStringArray([level.line("win", "Bob made it. Bob is as surprised as you are.")])
	if not result.new_physics.is_empty():
		body.append("New idea: %s." % ", ".join(_pretty(result.new_physics)))
	var evolved: Dictionary = result.evolved_to
	if not evolved.is_empty():
		body.append("Bob evolved into %s! %s" % [evolved.get("name", "?"), evolved.get("blurb", "")])
	_overlay_title.text = "Bob evolved!" if not evolved.is_empty() else "Bob made it!"
	_overlay_body.text = "\n\n".join(body)
	_overlay_next.visible = has_next
	_overlay_menu.theme_type_variation = "" if has_next else "PrimaryButton"
	_result_timer = RESULT_DELAY


func _show_result() -> void:
	_overlay.visible = true
	_overlay.modulate.a = 0.0
	_card.scale = Vector2(0.85, 0.85)
	_card.pivot_offset = _card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_overlay, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _overlay_title.text == "Bob evolved!":
		Sfx.play("sparkle")
		Music.duck(1.0)
	UiKit.focus_if_keyboard(_overlay_next if has_next else _overlay_menu)


func _on_lost() -> void:
	_fails += 1
	_fail_timer = FAIL_RESET_DELAY
	BobInput.release_pointer()
	Sfx.stop_push()
	if session.fail_reason == "hazard":
		_view.pop()
		Sfx.play("fail")
		Sfx.haptic(70)
	else:
		_view.mood = "sleep"
		_view.shake(5.0)
		Sfx.play("fail", 0.7)
	var key := "fail_hazard" if session.fail_reason == "hazard" else "fail_time"
	var fallback := "Bob has been gently un-existed. Trying again." if session.fail_reason == "hazard" \
		else "Bob took too long and got bored. Trying again."
	var text := level.line(key, fallback)
	if _fails >= HINT_AFTER_FAILS and level.line("hint") != "":
		text += "\n" + level.line("hint")
	_speech.text = text
	_speech_more.visible = false
	_pop_bubble()


func _show_line(i: int) -> void:
	_line_index = clampi(i, 0, _lines.size() - 1)
	_speech.text = _lines[_line_index]
	_speech_more.visible = _line_index < _lines.size() - 1
	_pop_bubble()


func _pop_bubble() -> void:
	if _bubble == null or not is_inside_tree():
		return
	_bubble.pivot_offset = _bubble.size * Vector2(0.1, 1.0)
	_bubble.scale = Vector2(0.97, 0.97)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_bubble, "scale", Vector2.ONE, 0.25)


func _update_hud() -> void:
	_fuel_bar.value = session.fuel_fraction() * 100.0
	var v := session.bob.velocity
	var a := session.bob.acceleration
	if level.dimensions == 1:
		_v_chip.text = "v %+.1f m/s" % v.x
		_a_chip.text = "a %+.1f m/s²" % a.x
	else:
		_v_chip.text = "|v| %.1f m/s" % v.length()
		_a_chip.text = "|a| %.1f m/s²" % a.length()
	# The juice bar blinks when it is nearly empty.
	var low := session.fuel_fraction() < 0.2
	_fuel_bar.modulate.a = 0.5 + 0.5 * absf(sin(_clock * 8.0)) if low and session.fuel_fraction() > 0.0 else 1.0


func _relayout() -> void:
	var portrait := size.y > size.x
	# Short landscape screens: the stats ride along in the top bar so the
	# world gets the height.
	var want_parent: Control = _root if portrait else _top
	if _stats.get_parent() != want_parent:
		_stats.get_parent().remove_child(_stats)
		want_parent.add_child(_stats)
		if portrait:
			_root.move_child(_stats, 1)
			_stats.size_flags_horizontal = Control.SIZE_FILL
		else:
			_top.move_child(_stats, _restart_button.get_index())
			_stats.size_flags_horizontal = Control.SIZE_SHRINK_END
			_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rotate_tip.visible = portrait and level.dimensions == 2
	# On short screens the result card goes compact: no mascot, one row of buttons.
	var short := size.y < 640.0
	_card.custom_minimum_size.x = minf(640.0 if short else 560.0, size.x - 32.0)
	_overlay_body.custom_minimum_size.x = _card.custom_minimum_size.x - 48.0
	_overlay_star.visible = not short
	_overlay_body.add_theme_font_size_override("font_size", UiKit.SIZE_SMALL if short else UiKit.SIZE_BODY)
	var want: Control = _overlay_buttons if short else _overlay_col
	if _overlay_next.get_parent() != want:
		_overlay_next.get_parent().remove_child(_overlay_next)
		want.add_child(_overlay_next)
		if short:
			_overlay_buttons.move_child(_overlay_next, 0)
			_overlay_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_overlay_next.size_flags_stretch_ratio = 1.4
		else:
			_overlay_col.move_child(_overlay_next, _overlay_buttons.get_index())


static func _pretty(ids: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		out.append(id.replace("_", " "))
	return out


# ── UI construction ────────────────────────────────────────────────────

func _build_ui() -> void:
	var back := Backdrop.new()
	back.focus = Vector2(0.5, 0.45)
	add_child(back)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.apply_safe_margins(margin, 12)
	add_child(margin)
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	_root = root

	# Top bar: back, level name, restart.
	var top := HBoxContainer.new()
	_top = top
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	top.add_child(IconButton.make("back", func(): finished.emit(false), "Menu"))
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", -4)
	top.add_child(names)
	var kicker := UiKit.label("LEVEL %d · %dD" % [number, level.dimensions], UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600)
	names.add_child(kicker)
	_title = UiKit.label(level.title, UiKit.SIZE_BODY + 2, Palette.TEXT, 600)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(_title)
	_restart_button = IconButton.make("restart", _restart, "Restart")
	top.add_child(_restart_button)

	# Stats: the numbers behind the arrows, in the arrows' colours.
	var stats := HBoxContainer.new()
	_stats = stats
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_theme_constant_override("separation", 8)
	root.add_child(stats)
	_v_chip = _chip(stats, Palette.VELOCITY)
	_a_chip = _chip(stats, Palette.ACCELERATION)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(spacer)
	_fuel_box = HBoxContainer.new()
	_fuel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_box.add_theme_constant_override("separation", 8)
	_fuel_box.visible = level.has_limited_fuel()
	stats.add_child(_fuel_box)
	var fuel_label := UiKit.label("juice", UiKit.SIZE_SMALL, Palette.TEXT_DIM, 600)
	fuel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fuel_box.add_child(fuel_label)
	_fuel_bar = ProgressBar.new()
	_fuel_bar.custom_minimum_size = Vector2(120, 16)
	_fuel_bar.show_percentage = false
	_fuel_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_bar.add_theme_stylebox_override("background", UiKit.box(Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.12), 1, 0))
	var fill := UiKit.box(Palette.ACCELERATION, 8, Color(0, 0, 0, 0), 0, 0)
	fill.shadow_color = Color(Palette.ACCELERATION, 0.45)
	fill.shadow_size = 8
	_fuel_bar.add_theme_stylebox_override("fill", fill)
	_fuel_box.add_child(_fuel_bar)

	# World.
	_view = WorldView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_view)
	_hint = Control.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint.draw.connect(_draw_drag_hint)
	_view.add_child(_hint)

	_rotate_tip = UiKit.label("Tip: turn your phone sideways for a bigger view.", UiKit.SIZE_SMALL, Palette.TEXT_FAINT)
	_rotate_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_rotate_tip)

	# Bob's speech bubble. Tap it for the next line.
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	var bb := UiKit.box(Color(Palette.PANEL, 0.92), 20, Palette.PANEL_EDGE, 2, 14)
	bb.shadow_color = Color(0, 0, 0, 0.35)
	bb.shadow_size = 10
	_bubble.add_theme_stylebox_override("panel", bb)
	_bubble.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if _speech_more.visible:
				Sfx.play("blip")
				_show_line(_line_index + 1)
			_bubble.accept_event())
	root.add_child(_bubble)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_bubble.add_child(row)
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = Vector2(44, 44)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.draw.connect(func():
		var mood := "normal"
		if session.state == LevelSession.State.LOST:
			mood = "dead" if session.fail_reason == "hazard" else "sleep"
		elif session.state == LevelSession.State.WON:
			mood = "happy"
		elif fmod(_clock, 3.3) < 0.12:
			mood = "blink"
		UiKit.draw_bob(face, face.size * 0.5, 15.0, Vector2(1, 0.2), Vector2.ZERO, mood, 0.6))
	row.add_child(face)
	_speech = UiKit.label("", UiKit.SIZE_BODY)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speech.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speech.custom_minimum_size.y = 56
	row.add_child(_speech)
	_speech_more = Control.new()
	_speech_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_more.custom_minimum_size = Vector2(28, 28)
	_speech_more.size_flags_vertical = Control.SIZE_SHRINK_END
	_speech_more.draw.connect(func():
		# A bouncing "more" chevron.
		var c := _speech_more.size * 0.5 + Vector2(sin(_clock * 6.0) * 3.0, 0)
		_speech_more.draw_polyline(PackedVector2Array([c + Vector2(-4, -8), c + Vector2(4, 0), c + Vector2(-4, 8)]),
				Palette.ACCENT, 3.0, true)
		face.queue_redraw())
	row.add_child(_speech_more)

	_build_result_card()


func _chip(parent: Control, color: Color) -> Label:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := UiKit.box(Color(color, 0.10), 12, Color(color, 0.35), 1, 6)
	b.content_margin_left = 12
	b.content_margin_right = 12
	p.add_theme_stylebox_override("panel", b)
	parent.add_child(p)
	var l := UiKit.label("", UiKit.SIZE_SMALL, color, 600)
	l.custom_minimum_size.x = 112
	p.add_child(l)
	return l


func _build_result_card() -> void:
	_overlay = Control.new()
	_overlay.visible = false
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_BOTTOM, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	_card = PanelContainer.new()
	var cb := UiKit.box(Palette.PANEL, 28, Color(Palette.GOAL, 0.6), 2, 24)
	cb.shadow_color = Color(Palette.GOAL, 0.18)
	cb.shadow_size = 30
	_card.add_theme_stylebox_override("panel", cb)
	center.add_child(_card)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 16)
	_card.add_child(ov)
	_overlay_col = ov
	var star := Control.new()
	_overlay_star = star
	star.custom_minimum_size = Vector2(0, 70)
	star.draw.connect(func():
		var c := star.size * 0.5
		UiKit.draw_glow(star, c, 70.0, Color(Palette.GOAL, 0.35))
		UiKit.draw_bob(star, c, 24.0, Vector2(0, -1), Vector2.ZERO, "happy"))
	ov.add_child(star)
	_overlay_title = UiKit.label("", UiKit.SIZE_TITLE + 4, Palette.TEXT, 700)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_overlay_title)
	_overlay_body = UiKit.label("", UiKit.SIZE_BODY, Palette.TEXT_DIM)
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_overlay_body)
	_overlay_next = UiKit.button("Next level", func(): finished.emit(true), true)
	_overlay_next.custom_minimum_size.y = 68
	ov.add_child(_overlay_next)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	ov.add_child(buttons)
	_overlay_buttons = buttons
	var again := UiKit.button("Again", _restart)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(again)
	_overlay_menu = UiKit.button("Menu", func(): finished.emit(false))
	_overlay_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_overlay_menu)


## Until the player first pushes, a ghost finger shows the drag gesture.
func _draw_drag_hint() -> void:
	if session.has_pushed or session.state != LevelSession.State.PLAYING or BobInput.pointer_active \
			or BobInput.last_device != BobInput.Device.POINTER or _clock < 1.2:
		return
	var s := _hint.size
	var t := fmod(_clock - 1.2, 2.0)
	var a := clampf((_clock - 1.2) / 0.5, 0.0, 1.0)
	var start := Vector2(s.x * 0.5 - 50.0, s.y * 0.72)
	var k := ease(clampf((t - 0.3) / 0.9, 0.0, 1.0), -2.0)
	var dir := Vector2(1, -0.35 if level.dimensions == 2 else 0.0).normalized()
	var p := start + dir * 110.0 * k
	var fade := a * clampf((2.0 - t) / 0.3, 0.0, 1.0)
	_hint.draw_arc(start, BobInput.stick_radius() * 0.6, 0, TAU, 48, Color(1, 1, 1, 0.12 * fade), 2.0, true)
	if k > 0.05:
		UiKit.draw_arrow(_hint, start, p, Color(Palette.ACCELERATION, 0.6 * fade), 4.0)
	_hint.draw_circle(p, 20.0, Color(1, 1, 1, 0.22 * fade))
	_hint.draw_circle(p, 13.0, Color(1, 1, 1, 0.65 * fade))
	var f := UiKit.font(600)
	var txt := "drag to push"
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL).x
	_hint.draw_string(f, start + Vector2(55.0 - w * 0.5, 54), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL,
			Color(Palette.TEXT, 0.7 * fade))
