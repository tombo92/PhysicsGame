class_name LevelScreen
extends Control
## One level: world view, HUD, Bob's speech bubble and the result overlay.
## Owns a LevelSession and feeds it the abstracted push each frame.

signal finished(next: bool)

const FAIL_RESET_DELAY := 1.3
const HINT_AFTER_FAILS := 2

var level: LevelData
var has_next := false
var session: LevelSession

var _view: WorldView
var _title: Label
var _fuel_box: Control
var _fuel_bar: ProgressBar
var _readout: Label
var _speech: Label
var _speech_next: Button
var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_next: Button

var _lines := PackedStringArray()
var _line_index := 0
var _fails := 0
var _fail_timer := 0.0
var _resolved := false


func setup(p_level: LevelData, p_has_next: bool) -> void:
	level = p_level
	has_next = p_has_next


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	session = LevelSession.new(level)
	_build_ui()
	_view.set_session(session)
	_lines = level.intro_lines()
	_lines.append("Goal: %s. Push with %s." % [", ".join(level.objectives), BobInput.push_hint()])
	_show_line(0)


func _process(delta: float) -> void:
	if session.state == LevelSession.State.PLAYING:
		session.set_push(BobInput.get_push())
		session.advance(delta)
		if session.state == LevelSession.State.WON:
			_on_won()
		elif session.state == LevelSession.State.LOST:
			_on_lost()
	elif session.state == LevelSession.State.LOST:
		_fail_timer -= delta
		if _fail_timer <= 0.0:
			_restart()
	_update_hud()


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


func _restart() -> void:
	session.reset()
	_view.clear_trail()
	_overlay.visible = false
	_resolved = false


func _on_won() -> void:
	if _resolved:
		return
	_resolved = true
	BobInput.release_pointer()
	var result: Dictionary = GameProgress.complete(level)
	var body := PackedStringArray([level.line("win", "Bob made it. Bob is as surprised as you are.")])
	if not result.new_physics.is_empty():
		body.append("New idea: %s." % ", ".join(_pretty(result.new_physics)))
	var evolved: Dictionary = result.evolved_to
	if not evolved.is_empty():
		body.append("Bob evolved into %s! %s" % [evolved.get("name", "?"), evolved.get("blurb", "")])
	_overlay_title.text = "Bob made it!"
	_overlay_body.text = "\n\n".join(body)
	_overlay_next.visible = has_next
	_overlay.visible = true
	if has_next:
		_overlay_next.grab_focus()


func _on_lost() -> void:
	_fails += 1
	_fail_timer = FAIL_RESET_DELAY
	BobInput.release_pointer()
	var key := "fail_hazard" if session.fail_reason == "hazard" else "fail_time"
	var fallback := "Bob has been gently un-existed. Trying again." if session.fail_reason == "hazard" \
		else "Bob took too long and got bored. Trying again."
	var text := level.line(key, fallback)
	if _fails >= HINT_AFTER_FAILS and level.line("hint") != "":
		text += "\n" + level.line("hint")
	_speech.text = text
	_speech_next.visible = false


func _show_line(i: int) -> void:
	_line_index = clampi(i, 0, _lines.size() - 1)
	_speech.text = _lines[_line_index]
	_speech_next.visible = _line_index < _lines.size() - 1


func _update_hud() -> void:
	_fuel_bar.value = session.fuel_fraction() * 100.0
	var v := session.bob.velocity
	var a := session.bob.acceleration
	if level.dimensions == 1:
		_readout.text = "v = %+.1f m/s    a = %+.1f m/s²" % [v.x, a.x]
	else:
		_readout.text = "|v| = %.1f m/s    |a| = %.1f m/s²" % [v.length(), a.length()]


static func _pretty(ids: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		out.append(id.replace("_", " "))
	return out


# ── UI construction ────────────────────────────────────────────────────

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.BACKGROUND
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	# Top bar.
	var bar := _margin(12, 10)
	root.add_child(bar)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 16)
	bar.add_child(top)
	top.add_child(_button("‹ Menu", func(): finished.emit(false)))
	_title = Label.new()
	_title.text = level.title
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	top.add_child(_title)
	_fuel_box = HBoxContainer.new()
	_fuel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_box.visible = level.has_limited_fuel()
	var fuel_label := Label.new()
	fuel_label.text = "push juice"
	fuel_label.add_theme_color_override("font_color", Palette.TEXT_DIM)
	_fuel_box.add_child(fuel_label)
	_fuel_bar = ProgressBar.new()
	_fuel_bar.custom_minimum_size = Vector2(160, 22)
	_fuel_bar.show_percentage = false
	_fuel_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_bar.add_theme_stylebox_override("background", _bar_style(Color(1, 1, 1, 0.08)))
	_fuel_bar.add_theme_stylebox_override("fill", _bar_style(Palette.ACCELERATION))
	_fuel_box.add_child(_fuel_bar)
	top.add_child(_fuel_box)
	top.add_child(_button("Reset ⟲", _restart))

	# World.
	_view = WorldView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_view)

	# Readout + speech bubble.
	var bottom := _margin(16, 10)
	root.add_child(bottom)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(col)
	_readout = Label.new()
	_readout.add_theme_color_override("font_color", Palette.TEXT_DIM)
	_readout.add_theme_font_size_override("font_size", 16)
	col.add_child(_readout)
	var bubble := PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override("panel", _panel_style())
	col.add_child(bubble)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(row)
	_speech = Label.new()
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speech.custom_minimum_size.y = 56
	row.add_child(_speech)
	_speech_next = _button("›", func(): _show_line(_line_index + 1))
	_speech_next.custom_minimum_size = Vector2(56, 48)
	row.add_child(_speech_next)

	# Result overlay.
	_overlay = PanelContainer.new()
	_overlay.visible = false
	_overlay.add_theme_stylebox_override("panel", _panel_style(Color(Palette.PANEL, 0.97)))
	_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_overlay.custom_minimum_size = Vector2(520, 0)
	add_child(_overlay)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 14)
	_overlay.add_child(ov)
	_overlay_title = Label.new()
	_overlay_title.add_theme_font_size_override("font_size", 32)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_overlay_title)
	_overlay_body = Label.new()
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_body.custom_minimum_size.x = 480
	ov.add_child(_overlay_body)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	ov.add_child(buttons)
	buttons.add_child(_button("Menu", func(): finished.emit(false)))
	buttons.add_child(_button("Again", _restart))
	_overlay_next = _button("Next level ›", func(): finished.emit(true))
	buttons.add_child(_overlay_next)


func _margin(h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, h)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, v)
	return m


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)  # comfortable touch target
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(on_press)
	return b


static func _bar_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(6)
	return s


static func _panel_style(color := Palette.PANEL) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(12)
	s.set_content_margin_all(16)
	return s
