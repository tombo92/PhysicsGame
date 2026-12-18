class_name ResultCard
extends Control
## The card after a won level, over the dimmed world: Bob in the form he
## has now, the title, the new idea in its own gold box (Tom, 2026-12-18:
## "highlight New idea more"), the story and clock lines, and the buttons.
## On short screens it goes compact: no mascot, one row of buttons.

signal next_pressed
signal again_pressed
signal menu_pressed

const EVOLVED := "Bob evolved!"

## Bob's body stage on the card (UiKit.FORM_*): the one he has now.
var form := UiKit.FORM_DISC
var has_next := false

var _card: PanelContainer
var _col: VBoxContainer
var _star: Control
var _title: Label
var _idea_box: PanelContainer
var _idea: Label
var _body: Label
var _next: Button
var _menu: Button
var _buttons: HBoxContainer


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_BOTTOM, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var cb := UiKit.box(Palette.PANEL, 28, Color(Palette.GOAL, 0.6), 2, 24)
	cb.shadow_color = Color(Palette.GOAL, 0.18)
	cb.shadow_size = 30
	_card.add_theme_stylebox_override("panel", cb)
	center.add_child(_card)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 16)
	_card.add_child(_col)
	_star = Control.new()
	_star.custom_minimum_size = Vector2(0, 70)
	_star.draw.connect(func():
		var c := _star.size * 0.5
		UiKit.draw_glow(_star, c, 70.0, Color(Palette.GOAL, 0.35))
		UiKit.draw_bob(_star, c, 24.0, Vector2(0, -1), Vector2.ZERO, "happy", 1.0, form))
	_col.add_child(_star)
	_title = UiKit.label("", UiKit.SIZE_TITLE + 4, Palette.TEXT, 700)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_title)
	_idea_box = PanelContainer.new()
	var ib := UiKit.box(Color(Palette.ACCENT, 0.14), 16, Color(Palette.ACCENT, 0.85), 2, 10)
	ib.shadow_color = Color(Palette.ACCENT, 0.25)
	ib.shadow_size = 12
	_idea_box.add_theme_stylebox_override("panel", ib)
	_col.add_child(_idea_box)
	_idea = UiKit.label("", UiKit.SIZE_BODY + 2, Palette.ACCENT, 700)
	_idea.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_idea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_idea_box.add_child(_idea)
	_body = UiKit.label("", UiKit.SIZE_BODY, Palette.TEXT_DIM)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_body)
	_next = UiKit.button("Next level", func(): next_pressed.emit(), true)
	_next.custom_minimum_size.y = 68
	_col.add_child(_next)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 12)
	_col.add_child(_buttons)
	var again := UiKit.button("Again", func(): again_pressed.emit())
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buttons.add_child(again)
	_menu = UiKit.button("Menu", func(): menu_pressed.emit())
	_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buttons.add_child(_menu)


## Fill the card. `idea` is the new physics, already readable ("" = none).
func fill(title: String, idea: String, lines: PackedStringArray, p_has_next: bool) -> void:
	has_next = p_has_next
	_title.text = title
	_idea.text = "New idea: %s" % idea if idea != "" else ""
	_idea_box.visible = idea != ""
	_body.text = "\n\n".join(lines)
	_next.visible = has_next
	_menu.theme_type_variation = "" if has_next else "PrimaryButton"


func title() -> String:
	return _title.text


func idea() -> String:
	return _idea.text if _idea_box.visible else ""


func body() -> String:
	return _body.text


## Fade the card in with a little bounce; the new idea pops a beat later.
func pop() -> void:
	visible = true
	modulate.a = 0.0
	_card.scale = Vector2(0.85, 0.85)
	_card.pivot_offset = _card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _idea_box.visible:
		_idea_box.pivot_offset = _idea_box.size * 0.5
		_idea_box.scale = Vector2.ONE
		var it := create_tween()
		it.tween_interval(0.35)
		it.tween_property(_idea_box, "scale", Vector2(1.08, 1.08), 0.15).set_ease(Tween.EASE_OUT)
		it.tween_property(_idea_box, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _title.text == EVOLVED:
		Sfx.play("sparkle")
		Music.duck(1.0)
	UiKit.focus_if_keyboard(_next if has_next else _menu)


## Size the card for the screen. `short` screens get the compact card.
func fit(screen: Vector2) -> void:
	var short := screen.y < 640.0
	_card.custom_minimum_size.x = minf(640.0 if short else 560.0, screen.x - 32.0)
	_body.custom_minimum_size.x = _card.custom_minimum_size.x - 48.0
	_idea.custom_minimum_size.x = _body.custom_minimum_size.x - 24.0
	_star.visible = not short
	_body.add_theme_font_size_override("font_size", UiKit.SIZE_SMALL if short else UiKit.SIZE_BODY)
	_idea.add_theme_font_size_override("font_size", UiKit.SIZE_BODY if short else UiKit.SIZE_BODY + 2)
	_col.add_theme_constant_override("separation", 10 if short else 16)
	var want: Control = _buttons if short else _col
	if _next.get_parent() != want:
		_next.get_parent().remove_child(_next)
		want.add_child(_next)
		if short:
			_buttons.move_child(_next, 0)
			_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_next.size_flags_stretch_ratio = 1.4
		else:
			_col.move_child(_next, _buttons.get_index())
