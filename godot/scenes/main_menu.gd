class_name MainMenu
extends Control
## Title screen and level select, grouped by story chapter. Levels unlock
## one at a time; from the index's coming_soon_from on (level 26, Tom
## 2026-12-18) they are "coming soon". Portrait phones get one scrolling
## column; wide screens put Bob on the left and the levels on the right.

signal level_chosen(index: int)
signal intro_chosen(chapter: Dictionary)

var levels: Array[LevelData] = []
## Levels from this index on are "coming soon": shown, but locked for
## everyone. -1 means all levels are playable.
var playable := -1
## Admin view (?dev=1, Tom 2026-12-18): every level open, "coming soon" too,
## without playing the ones before.
var admin := false
var chapters: ChapterCatalog

var _wide := false
var _built := false
var _content: Control
## Bob's radius on the title screen (the web loading screen hands over here).
const HERO_BOB_RADIUS := 30.0
## How long the armed "Reset progress" waits for its second press.
const RESET_CONFIRM_SECONDS := 5.0

var _clock := 0.0
var _hero: Control
var _form := "point_bob"
var _blurb: Label
var _blurb_text := ""
## Easter egg (EasterEggs): which one plays, for how long, and the idle
## time before the title screen rolls the dice once.
var _egg := ""
var _egg_t := 0.0
var _line_t := 0.0
var _idle := 0.0
var _egg_wait := randf_range(6.0, 12.0)
var _egg_rolled := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if playable < 0 or playable > levels.size():
		playable = levels.size()
	add_child(Backdrop.new())
	if chapters == null:
		chapters = ChapterCatalog.load_default()
	resized.connect(_maybe_rebuild)
	_maybe_rebuild()


func _process(delta: float) -> void:
	_clock += delta
	_tick_egg(delta)
	if is_instance_valid(_hero):
		_hero.queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_idle = 0.0
		if _egg != "":
			_end_egg()


func _tick_egg(delta: float) -> void:
	if _line_t > 0.0:
		_line_t -= delta
		if _line_t <= 0.0 and is_instance_valid(_blurb):
			_blurb.text = _blurb_text
	if _egg != "":
		_egg_t += delta
		if _egg_t >= EasterEggs.DURATION.get(_egg, 0.0):
			_egg = ""
		return
	if _egg_rolled:
		return
	_idle += delta
	var today := EasterEggs.date_line()
	if not EasterEggs.used and _clock < 0.5 and today != "" and _blurb != null:
		EasterEggs.used = true
		_egg_rolled = true
		_say(today)
		return
	if _idle < _egg_wait:
		return
	_egg_rolled = true
	var veteran := levels.any(func(l: LevelData) -> bool: return GameProgress.model.is_completed(l.id))
	_egg = EasterEggs.pick_menu_egg(randf(), randf(), veteran, GameProgress.model.physics_known)
	if _egg != "":
		EasterEggs.used = true
		_egg_t = 0.0
		var line: String = EasterEggs.LINES[_egg]
		if not Trophies.award(GameProgress.model, "egg").is_empty():
			GameProgress.save_progress()
			ArcadeScore.submit(Trophies.score(GameProgress.model))
			line += "\nTrophy: " + str(Trophies.ALL.egg.name)
		_say(line)


## An egg's line stands on the "Current form" card for a moment.
func _say(text: String) -> void:
	if is_instance_valid(_blurb):
		_blurb.text = text
		_line_t = EasterEggs.LINE_SECONDS


func _end_egg() -> void:
	_egg = ""
	_line_t = 0.0
	if is_instance_valid(_blurb):
		_blurb.text = _blurb_text


func _maybe_rebuild() -> void:
	var wide := size.x > size.y * 1.25 and size.x >= 900.0
	if _built and wide == _wide:
		return
	_built = true
	_wide = wide
	if _content != null:
		_content.queue_free()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.apply_safe_margins(margin, 0)
	add_child(margin)
	_content = margin
	if _wide:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		margin.add_child(row)
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.size_flags_stretch_ratio = 0.8
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		left.add_theme_constant_override("separation", 14)
		row.add_child(left)
		_build_hero(left)
		var right := _scroll_column(row, 560.0, 0.6)
		right.get_parent().get_parent().size_flags_stretch_ratio = 1.2
		right.add_child(_spacer(84))
		_build_levels(right)
		_build_footer(right)
	else:
		var col := _scroll_column(margin, 640.0)
		_build_hero(col)
		_build_levels(col)
		_build_footer(col)
	_build_corner_buttons(margin)


## `share` is the part of the menu's width this column gets. The width is
## derived from the menu, not the scroll container: a disabled horizontal
## scroll makes the container grow to its content, which would feed back.
func _scroll_column(parent: Control, max_width: float, share := 1.0) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 18)
	scroll.add_child(pad)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	var fit := func():
		col.custom_minimum_size.x = minf(max_width, maxf(280.0, size.x * share - 48.0))
		for g in col.get_children():
			if g is GridContainer:
				g.columns = 1 if col.custom_minimum_size.x < 560.0 else 2
	resized.connect(fit)
	fit.call()
	return col


func _build_corner_buttons(parent: Control) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	holder.add_child(bar)
	# Sound and music live in the settings card (Tom, 2026-12-18). Full
	# screen only where the browser really can (not iPhone Safari).
	if can_go_fullscreen():
		bar.add_child(IconButton.make("fullscreen", _toggle_fullscreen, "Full screen"))
	bar.add_child(IconButton.make("gear", func(): SettingsPanel.open(self), "Settings and trophies"))
	var place := func():
		bar.size = bar.get_combined_minimum_size()
		bar.position = Vector2(holder.size.x - bar.size.x - 14.0, 14.0)
	holder.resized.connect(place)
	bar.minimum_size_changed.connect(place)
	place.call_deferred()


## The browser lets the page go full screen (iPhone Safari does not, for
## anything but video).
static func can_go_fullscreen() -> bool:
	if not OS.has_feature("web"):
		return false
	var doc = JavaScriptBridge.get_interface("document")
	return doc != null and bool(doc.fullscreenEnabled)


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _build_hero(col: VBoxContainer) -> void:
	col.add_child(_spacer(0 if _wide else 56))
	var hero := Control.new()
	hero.custom_minimum_size = Vector2(0, 104 if _wide else 150)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.draw.connect(func(): _draw_hero(hero))
	col.add_child(hero)
	_hero = hero

	var title := UiKit.label("Bob", UiKit.SIZE_HERO, Palette.TEXT, 700)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _wide:
		title.add_theme_font_size_override("font_size", 68)
	col.add_child(title)
	var sub := UiKit.label("a point mass with ambitions" if not admin else "Admin: every level open",
			UiKit.SIZE_BODY, Palette.TEXT_DIM if not admin else Palette.ACCENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	var stage := GameProgress.current_stage()
	_form = str(stage.get("id", "point_bob"))
	var form := PanelContainer.new()
	form.add_theme_stylebox_override("panel", UiKit.box(Color(Palette.PANEL, 0.7), 18, Palette.PANEL_EDGE, 1, 14))
	form.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(form)
	var fcol := VBoxContainer.new()
	fcol.add_theme_constant_override("separation", 2)
	form.add_child(fcol)
	var fk := UiKit.label("CURRENT FORM", UiKit.SIZE_SMALL - 3, Palette.ACCENT, 600)
	fk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fcol.add_child(fk)
	var fname := UiKit.label(str(stage.get("name", "Point Bob")), UiKit.SIZE_BODY + 2, Palette.TEXT, 600)
	fname.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fcol.add_child(fname)
	var blurb := UiKit.label(str(stage.get("blurb", "")), UiKit.SIZE_SMALL, Palette.TEXT_DIM)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.x = 260
	fcol.add_child(blurb)
	_blurb = blurb
	_blurb_text = blurb.text

	var next := _next_level()
	var play := UiKit.button("Play" if next == 0 and not GameProgress.model.is_completed(levels[0].id) else "Continue",
		func(): level_chosen.emit(next), true)
	play.custom_minimum_size = Vector2(260, 64 if _wide else 72)
	play.add_theme_font_size_override("font_size", UiKit.SIZE_TITLE)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not _wide:
		col.add_child(_spacer(4))
	col.add_child(play)
	UiKit.focus_if_keyboard(play)
	col.add_child(_spacer(0 if _wide else 12))


func _draw_hero(c: Control) -> void:
	var center := c.size * 0.5
	if _egg != "":
		EasterEggs.draw_menu_egg(c, center, HERO_BOB_RADIUS, _egg_t, _egg, BobForms.form_value(_form))
	else:
		BobForms.draw_hero(c, center, HERO_BOB_RADIUS, _clock, _form)


func _build_levels(col: VBoxContainer) -> void:
	var placed := {}
	for ch in chapters.chapters:
		var idx: Array[int] = []
		for i in levels.size():
			if levels[i].id in ch.get("levels", []):
				idx.append(i)
				placed[i] = true
		if not idx.is_empty():
			_chapter_block(col, ch, idx)
	var rest: Array[int] = []
	for i in levels.size():
		if not placed.has(i):
			rest.append(i)
	if not rest.is_empty():
		_chapter_block(col, {"kicker": "Extra", "title": "More levels"}, rest)


func _chapter_block(col: VBoxContainer, ch: Dictionary, idx: Array[int]) -> void:
	col.add_child(_spacer(6))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", -2)
	head.add_child(names)
	names.add_child(UiKit.label(str(ch.get("kicker", "")).to_upper(), UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600))
	names.add_child(UiKit.label(str(ch.get("title", "")), UiKit.SIZE_TITLE - 4, Palette.TEXT, 700))
	if idx[0] >= playable:
		var soon := UiKit.label("COMING SOON", UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600)
		soon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(soon)
	elif ch.has("intro"):
		var unlocked := _is_unlocked(idx[0])
		var story := UiKit.button("Story", func(): intro_chosen.emit(ch))
		story.theme_type_variation = "TextLink"
		story.add_theme_font_size_override("font_size", UiKit.SIZE_BODY)
		story.add_theme_color_override("font_color", Palette.ACCENT)
		story.disabled = not unlocked
		story.tooltip_text = "Watch the chapter intro again"
		head.add_child(story)
	var grid := GridContainer.new()
	grid.columns = 1 if col.custom_minimum_size.x < 560.0 else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for i in idx:
		var card := LevelCard.new()
		card.level = levels[i]
		card.number = i + 1
		card.done = GameProgress.model.is_completed(levels[i].id)
		card.clock_star = GameProgress.model.has_clock_star(levels[i].id)
		card.soon = i >= playable
		card.done = card.done and not card.soon
		card.disabled = not _is_unlocked(i)
		if card.done:
			var bring := Abilities.for_play(levels[i], GameProgress.model.physics_known, true)
			card.replay_ability = bring[0] if not bring.is_empty() else ""
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.tooltip_text = ("Replay with %s" % Abilities.ALL[card.replay_ability].name
			if card.replay_ability != "" else "") if not card.disabled else (
			"Coming soon: Bob is still building this one." if card.soon else "Finish the level before to unlock this one.")
		card.pressed.connect(func(): level_chosen.emit(i))
		grid.add_child(UiKit.juice(card))


func _build_footer(col: VBoxContainer) -> void:
	col.add_child(_spacer(10))
	var touch := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var tip := UiKit.label("Drag anywhere to push Bob. The further you drag, the harder he gets pushed." if touch
		else "Drag anywhere to push Bob, or use the arrow keys / WASD or a gamepad stick. R restarts, Esc goes back.",
		UiKit.SIZE_SMALL, Palette.TEXT_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	var links := HBoxContainer.new()
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	links.add_theme_constant_override("separation", 8)
	col.add_child(links)
	if OS.has_feature("web"):
		# On the homeserver the game is one of several in the arcade.
		var arcade := UiKit.button("Back to the arcade", func(): JavaScriptBridge.get_interface("location").assign("/game"))
		arcade.theme_type_variation = "TextLink"
		links.add_child(arcade)
	if LevelCatalog.may_reset_progress():
		links.add_child(_reset_button())
	col.add_child(_spacer(28))


## "Reset progress" asks twice: the first press only arms the button
## (it says so and falls back after a few seconds), the second one wipes.
func _reset_button() -> Button:
	var reset := UiKit.button("Reset progress", func(): pass)
	reset.theme_type_variation = "TextLink"
	var armed := [false]
	reset.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			reset.text = "Really delete all progress? Press again"
			get_tree().create_timer(RESET_CONFIRM_SECONDS).timeout.connect(func():
				if is_instance_valid(reset):
					armed[0] = false
					reset.text = "Reset progress")
			return
		GameProgress.reset_progress()
		Settings.forget_intros()
		level_chosen.emit(-1))
	return reset


func _is_unlocked(i: int) -> bool:
	if admin:
		return true
	if i >= playable:
		return false
	return i == 0 or GameProgress.model.is_completed(levels[i].id) or GameProgress.model.is_completed(levels[i - 1].id)


## The level the big Play button starts: the first unlocked, unfinished one.
func _next_level() -> int:
	for i in playable:
		if _is_unlocked(i) and not GameProgress.model.is_completed(levels[i].id):
			return i
	return 0


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
