class_name SettingsPanel
extends Control
## The settings card, reachable from every level (gear in the top bar) and
## the title screen: sound and music switches, Bob's abilities (unlocked
## ones with their line, the rest greyed out without a word), his knowledge
## level (school tiers, docs/design/tiers-roadmap.md) and the trophy case.
## The level waits behind it like behind the briefing card.

signal closed

const TILE := 52.0

var _sound: Button
var _music: Button
var _card: PanelContainer


static func open(parent: Control) -> SettingsPanel:
	var p := SettingsPanel.new()
	parent.add_child(p)
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var box := UiKit.box(Color(Palette.PANEL, 0.98), 22, Palette.PANEL_EDGE, 2, 18)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 18
	_card.add_theme_stylebox_override("panel", box)
	center.add_child(_card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	scroll.add_child(col)
	_build(col)
	resized.connect(_fit.bind(scroll))
	_fit(scroll)
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.96, 0.96)
	var t := create_tween().set_parallel()
	t.tween_property(_card, "modulate:a", 1.0, 0.15)
	t.tween_property(_card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Settings.changed.connect(_sync)
	_sync()
	UiKit.focus_if_keyboard(_sound)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_sync):
		Settings.changed.disconnect(_sync)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()


func _fit(scroll: ScrollContainer) -> void:
	var w := minf(600.0, size.x - 24.0)
	_card.custom_minimum_size.x = w
	scroll.custom_minimum_size = Vector2(w - 36.0, maxf(200.0, size.y - 80.0))
	_card.pivot_offset = _card.size * 0.5


func _sync() -> void:
	_sound.text = "Sound and vibration: " + ("on" if Settings.sound_on else "off")
	_music.text = "Music: " + ("on" if Music.enabled() else "off")


func _build(col: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var title := UiKit.label("Settings", UiKit.SIZE_TITLE, Palette.TEXT, 700)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(IconButton.make("close", close, "Close"))

	_sound = UiKit.button("", func():
		Settings.set_sound(not Settings.sound_on)
		if Settings.sound_on:
			Sfx.play("toggle"))
	col.add_child(_sound)
	_music = UiKit.button("", func():
		if not Settings.sound_on:
			Settings.set_music(true)
			Settings.set_sound(true)
		else:
			Settings.set_music(not Settings.music_on))
	col.add_child(_music)

	var known := GameProgress.model.physics_known
	_section(col, "BOB'S ABILITIES")
	var have := Abilities.unlocked(known)
	for id: String in Abilities.ALL:
		var a: Dictionary = Abilities.ALL[id]
		if have.has(id):
			col.add_child(_row(id, str(a.name), str(a.line), Palette.ACCENT, true))
		else:
			col.add_child(_row(id, "???", "", Palette.TEXT_FAINT, true))
	var grey := HFlowContainer.new()
	grey.add_theme_constant_override("h_separation", 8)
	grey.add_theme_constant_override("v_separation", 8)
	col.add_child(grey)
	for p in Abilities.PLANNED:
		grey.add_child(_tile(str(p.id), Color(Palette.TEXT_FAINT, 0.6), true))

	_section(col, "KNOWLEDGE LEVEL")
	var tiers := [["Bob Wonders", "Primary school: feel it, no numbers"],
		["Bob Counts", "Secondary school: numbers and formulas"],
		["Bob Proves", "University: calculus and proofs"]]
	for i in tiers.size():
		var on := i == 0
		var r := _row("", str(tiers[i][0]) if on else str(tiers[i][0]) + " (locked)", str(tiers[i][1]),
			Palette.GOAL if on else Palette.TEXT_FAINT, false)
		r.modulate.a = 1.0 if on else 0.55
		col.add_child(r)

	var model := GameProgress.model
	var earned := 0
	for id: String in Trophies.ALL:
		if model.has_trophy(id):
			earned += 1
	_section(col, "TROPHIES  %d / %d  ·  %d POINTS" % [earned, Trophies.ALL.size(), Trophies.score(model)])
	for id: String in Trophies.ALL:
		var t: Dictionary = Trophies.ALL[id]
		var got := model.has_trophy(id)
		var tier_col: Color = Trophies.TIER_COLOR[str(t.tier)]
		var name := str(t.name) if got or not Trophies.is_secret(id) else "???"
		var line := str(t.line) if got or not Trophies.is_secret(id) else "A secret."
		var r := _row("trophy", name, line, tier_col if got else Palette.TEXT_FAINT, false)
		r.modulate.a = 1.0 if got else 0.6
		col.add_child(r)


func _section(col: VBoxContainer, text: String) -> void:
	var l := UiKit.label(text, UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600)
	col.add_child(UiKit.label(" ", 6))
	col.add_child(l)


## One line of the card: an icon tile, a name and a description.
func _row(icon: String, name: String, line: String, color: Color, ability: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if icon != "":
		row.add_child(_tile(icon, color, ability))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	texts.add_child(UiKit.label(name, UiKit.SIZE_BODY, Palette.TEXT if color != Palette.TEXT_FAINT else Palette.TEXT_DIM,
		600))
	if line != "":
		var l := UiKit.label(line, UiKit.SIZE_SMALL, Palette.TEXT_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(l)
	return row


func _tile(icon: String, color: Color, ability: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(TILE, TILE)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := c.size * 0.5
		c.draw_circle(m, TILE * 0.5, Color(color, 0.12))
		c.draw_arc(m, TILE * 0.5 - 1.0, 0, TAU, 32, Color(color, 0.5), 2.0, true)
		if ability:
			AbilityIcons.draw(c, icon, m, TILE * 0.22, color, 4.0)
		else:
			IconButton.draw_icon(c, icon, m, TILE * 0.22, color, 4.0))
	return c
