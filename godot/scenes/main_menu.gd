class_name MainMenu
extends Control
## Title screen and level select. Levels unlock one at a time.

signal level_chosen(index: int)

var levels: Array[LevelData] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.BACKGROUND
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size.x = 560
	center.add_child(col)

	col.add_child(_spacer(24))
	var title := Label.new()
	title.text = "Bob"
	title.add_theme_font_size_override("font_size", 72)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := Label.new()
	sub.text = "a point mass with ambitions"
	sub.add_theme_color_override("font_color", Palette.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	var stage := GameProgress.current_stage()
	var form := Label.new()
	form.text = "Current form: %s\n%s" % [stage.get("name", "Point Bob"), stage.get("blurb", "")]
	form.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(form)
	col.add_child(_spacer(8))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	var first_button: Button = null
	for i in levels.size():
		var level := levels[i]
		var done := GameProgress.model.is_completed(level.id)
		var unlocked := i == 0 or done or GameProgress.model.is_completed(levels[i - 1].id)
		var b := Button.new()
		var tag := "1D" if level.dimensions == 1 else "2D"
		# Plain text only: the default font has no check-mark or lock glyphs
		# and the web build cannot fall back to system fonts.
		b.text = "%d · %s  %s%s" % [i + 1, level.title, tag, "  · done" if done else ""]
		b.tooltip_text = "" if unlocked else "Finish the level before to unlock this one."
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(274, 56)
		b.disabled = not unlocked
		b.pressed.connect(func(): level_chosen.emit(i))
		grid.add_child(b)
		if unlocked and not done and first_button == null:
			first_button = b
	if first_button != null:
		first_button.call_deferred("grab_focus")

	col.add_child(_spacer(8))
	var tip := Label.new()
	tip.text = "Push Bob by dragging anywhere, with the arrow keys / WASD, or a gamepad stick.\nR restarts a level, Esc comes back here."
	tip.add_theme_color_override("font_color", Palette.TEXT_DIM)
	tip.add_theme_font_size_override("font_size", 16)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	var reset := Button.new()
	reset.text = "Forget everything (reset progress)"
	reset.flat = true
	reset.add_theme_font_size_override("font_size", 14)
	reset.pressed.connect(func():
		GameProgress.reset_progress()
		level_chosen.emit(-1))
	col.add_child(reset)
	if OS.has_feature("web"):
		# On the homeserver the game is one of several in the arcade.
		var arcade := Button.new()
		arcade.text = "‹ Back to the arcade"
		arcade.flat = true
		arcade.add_theme_font_size_override("font_size", 14)
		arcade.pressed.connect(func(): JavaScriptBridge.eval("window.location.href = '/game'"))
		col.add_child(arcade)
	col.add_child(_spacer(24))


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c
