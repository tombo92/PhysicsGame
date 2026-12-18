class_name AbilityCard
extends Control
## The unlock moment (Tom, 2026-12-18: "the abilities get lost"): after the
## level that completes a section, this card comes up over the result card.
## A big gold medal with the ability's icon, its name and line, Bob showing
## it off in a little loop (the title screen's ability egg), how to fire it,
## and "Try it now", which goes straight on to the level made for it.

signal try_pressed
signal closed

const GOLD := Palette.ACCENT

var ability := ""
var form := UiKit.FORM_DISC
var has_next := false

var _clock := 0.0
var _card: PanelContainer
var _medal: Control
var _film: Control
var _try: Button


static func egg_of(id: String) -> String:
	return "skid" if id == "brake" else id


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var a: Dictionary = Abilities.ALL[ability]
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_BOTTOM, 0.75)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var cb := UiKit.box(Palette.PANEL, 26, GOLD, 3, 20)
	cb.shadow_color = Color(GOLD, 0.3)
	cb.shadow_size = 34
	_card.add_theme_stylebox_override("panel", cb)
	center.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_card.add_child(col)
	var head := UiKit.label("NEW ABILITY UNLOCKED", UiKit.SIZE_SMALL, GOLD, 700)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	_medal = Control.new()
	_medal.custom_minimum_size = Vector2(150, 150)
	_medal.draw.connect(_draw_medal)
	row.add_child(_medal)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 6)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(UiKit.label(str(a.name), UiKit.SIZE_TITLE + 8, Palette.TEXT, 700))
	var line := UiKit.label(str(a.line), UiKit.SIZE_SMALL, Palette.TEXT_DIM)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 300
	text.add_child(line)
	_film = Control.new()
	_film.custom_minimum_size = Vector2(300, 64)
	_film.draw.connect(_draw_film)
	text.add_child(_film)
	var how := "Fire it with the gold button, or E on a keyboard. Old levels you replay allow it too."
	var how_l := UiKit.label(how, UiKit.SIZE_SMALL - 2, Palette.TEXT_DIM)
	how_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(how_l)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	col.add_child(buttons)
	_try = UiKit.button("Try it now" if has_next else "Got it", func():
		if has_next:
			try_pressed.emit()
		else:
			_close(), true)
	_try.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_try.size_flags_stretch_ratio = 1.4
	_try.custom_minimum_size.y = 60
	buttons.add_child(_try)
	if has_next:
		var later := UiKit.button("Later", _close)
		later.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		later.custom_minimum_size.y = 60
		buttons.add_child(later)
	fit(get_viewport_rect().size)
	_pop()


func _process(delta: float) -> void:
	_clock += delta
	_medal.queue_redraw()
	_film.queue_redraw()


func fit(screen: Vector2) -> void:
	if _card == null:
		return
	_card.custom_minimum_size.x = minf(680.0, screen.x - 24.0)
	var short := screen.y < 520.0
	_medal.custom_minimum_size = Vector2(110, 110) if short else Vector2(150, 150)
	_film.custom_minimum_size.y = 52 if short else 64


func _pop() -> void:
	modulate.a = 0.0
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.7, 0.7)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("sparkle")
	Sfx.haptic(30)
	UiKit.focus_if_keyboard(_try)


func _close() -> void:
	closed.emit()
	queue_free()


func _draw_medal() -> void:
	var c := _medal.size * 0.5
	var r := minf(_medal.size.x, _medal.size.y) * 0.34
	UiKit.draw_glow(_medal, c, r * 2.6, Color(GOLD, 0.25 + 0.1 * sin(_clock * 3.0)))
	for k in 12:
		var ang := k * TAU / 12.0 + _clock * 0.4
		var d := Vector2.from_angle(ang)
		_medal.draw_line(c + d * r * 1.15, c + d * r * 1.42, GOLD, 3.0, true)
	_medal.draw_circle(c, r, Palette.ACCENT_DARK)
	_medal.draw_arc(c, r, 0, TAU, 48, GOLD, 4.0, true)
	AbilityIcons.draw(_medal, ability, c, r * 0.5, GOLD, 5.0)


## Bob shows the ability off, on a loop (the title screen's ability egg).
func _draw_film() -> void:
	var rect := Rect2(Vector2.ZERO, _film.size)
	_film.draw_rect(rect, Color(Palette.BACKGROUND, 0.8))
	_film.draw_rect(rect, Palette.PANEL_EDGE, false, 1.5)
	var egg := egg_of(ability)
	var dur: float = EasterEggs.DURATION.get(egg, 2.0) + 0.8
	var r := _film.size.y * 0.24
	var floor_y := _film.size.y - 8.0
	_film.draw_line(Vector2(8, floor_y), Vector2(_film.size.x - 8, floor_y), Palette.WALL_EDGE, 2.0)
	EasterEggs.draw_menu_egg(_film, Vector2(_film.size.x * 0.5, floor_y - r), r, fmod(_clock, dur), egg, form)
