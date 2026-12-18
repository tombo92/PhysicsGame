extends Control
## Entry point: swaps between the menu, story intros and level screens
## with a soft fade, and keeps the UI a sensible size on any screen.

## The window's short side, in logical pixels, is kept in this range: a
## phone gets big readable text and thumb-sized buttons, a monitor does
## not get a giant cartoon.
const SHORT_SIDE_MIN := 520.0
const SHORT_SIDE_MAX := 800.0
## Logical pixels per CSS pixel (density-independent pixel) on small screens.
const DENSITY := 1.4
const FADE := 0.18
## 3D levels run on the 3D engine only (Node3D), so their screen is loaded by
## path, never preloaded (docs/design/3d-entry.md §7).
const LEVEL_3D := "res://scenes3d/level_screen_3d.gd"
## The 3D switch card matches tools/web_shell.html (#07090f, #98a2bd, first 3D line).
const SWITCH_BACKGROUND := Color("07090f")
const SWITCH_TEXT := Color("98a2bd")
const SWITCH_LINE := "Bob is growing a third dimension. He was not consulted."
## Frames a directly started (3D) level draws before the loading screen goes.
const HANDOFF_FRAMES_3D := 6
## How long the switch card stays before the page switches engines.
const SWITCH_FADE := 0.45

var levels: Array[LevelData] = []
## Levels from this index on are "coming soon" (LevelCatalog.playable_count).
var playable := 0
var chapters: ChapterCatalog
var _screen: Control
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.make_theme()
	UiKit.costume = EasterEggs.costume()
	levels = LevelCatalog.load_all()
	playable = LevelCatalog.playable_count(levels)
	chapters = ChapterCatalog.load_default()
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	if _wants_spike_3d():
		_start_spike_3d()
		return
	_fade = ColorRect.new()
	_fade.color = Palette.BACKGROUND_BOTTOM
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.z_index = 100
	add_child(_fade)
	# After the switch to the 3D engine the page opens the level directly:
	# building the whole menu first (one card per level) only to throw it
	# away cost start-up time behind the loading screen.
	if not _play_from_url():
		show_menu()
	# Fade in from the loading screen's colour.
	create_tween().tween_property(_fade, "color:a", 0.0, 0.5)
	_hand_off_loading_screen()


## On the web the page's loading screen (tools/web_shell.html) is still on
## top: tell it where the menu's Bob is, so its Bob can glide there before
## it steps aside. Positions are fractions of the canvas, the radius a
## fraction of its width. get_interface, not eval: the homeserver's CSP
## has no 'unsafe-eval'.
func _hand_off_loading_screen() -> void:
	if not OS.has_feature("web"):
		return
	await get_tree().process_frame
	await get_tree().process_frame  # containers have laid out the menu
	var page = JavaScriptBridge.get_interface("window")
	if page == null or page.bobHere == null:
		return
	var menu := _screen as MainMenu
	if menu == null:
		# A level started straight from the URL (3D engine): keep the loading
		# screen until the level has drawn a few frames, so the first shader
		# compiles stall behind it and not in front of the player.
		for i in HANDOFF_FRAMES_3D:
			await get_tree().process_frame
		page.bobHere()
		return
	if not is_instance_valid(menu._hero):
		return
	var view := get_viewport_rect().size
	var p := menu._hero.get_global_rect().get_center()
	# The loader's Bob shrinks to the size the menu draws (a point at first).
	var shown := MainMenu.HERO_BOB_RADIUS * UiKit.body_scale(BobForms.form_value(menu._form))
	page.bobHere(p.x / view.x, p.y / view.y, shown / view.x)


## 3D spike (docs/design/3d-entry.md §7 step 1): /game/bob?engine=3d&spike=3d,
## locally `-- --spike3d`. Only the 3D engine has Node3D, so the spike is
## loaded by path and only when the engine can run it.
static func _wants_spike_3d() -> bool:
	if not ClassDB.class_exists("Node3D"):
		return false
	if "--spike3d" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("web"):
		var loc = JavaScriptBridge.get_interface("location")
		return loc != null and "spike=3d" in str(loc.search)
	return false


func _start_spike_3d() -> void:
	add_child(load("res://spike3d/deep_spike.gd").new())
	if OS.has_feature("web"):
		var page = JavaScriptBridge.get_interface("window")
		if page != null and page.bobHere != null:
			page.bobHere()


## The slim 2D web engine has no Node3D: reload the page on the 3D engine
## (/game/bob?engine=3d, prefetched since EnginePrefetch's level) and go
## straight into the level there. Progress lives in user:// (IndexedDB),
## which both engines share; the short wait lets the last save flush.
func _switch_to_3d_engine(level_id: String) -> void:
	if not OS.has_feature("web"):
		push_error("Level %s needs the 3D engine (Node3D)" % level_id)
		show_menu()
		return
	var loc = JavaScriptBridge.get_interface("location")
	if loc == null:
		show_menu()
		return
	var url := engine_3d_url(str(loc.pathname), str(loc.search), level_id)
	EnginePrefetch.start_now()  # no-op when already fetched; else the download starts during the fade
	# play() runs inside _swap, whose fade-in now reveals this card.
	_set_screen(_switch_card())
	await get_tree().create_timer(SWITCH_FADE + 0.3).timeout
	loc.assign(url)


## Shown while the page switches to the 3D engine: the loading screen's own
## colours and line, so the reload looks like one continuous screen.
func _switch_card() -> Control:
	var card := ColorRect.new()
	card.color = SWITCH_BACKGROUND
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line := UiKit.label(SWITCH_LINE, UiKit.SIZE_BODY, SWITCH_TEXT)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_top = 120.0  # below where the loading screen's Bob runs
	card.add_child(line)
	return card


## The same page on the 3D engine, opening `level_id`; other query keys
## (dev=1) are kept.
static func engine_3d_url(path: String, search: String, level_id: String) -> String:
	var keep := PackedStringArray()
	for part in search.trim_prefix("?").split("&", false):
		if not part.begins_with("engine=") and not part.begins_with("level="):
			keep.append(part)
	keep.append("engine=3d")
	keep.append("level=" + level_id.uri_encode())
	return path + "?" + "&".join(keep)


## After the switch: ?level=<id> on the 3D engine opens that level directly.
## Returns true when it did.
func _play_from_url() -> bool:
	if not OS.has_feature("web") or not ClassDB.class_exists("Node3D"):
		return false
	var loc = JavaScriptBridge.get_interface("location")
	if loc == null:
		return false
	var id := level_from_search(str(loc.search))
	for i in playable:
		if levels[i].id == id:
			play(i)
			return true
	return false


static func level_from_search(search: String) -> String:
	for part in search.trim_prefix("?").split("&", false):
		if part.begins_with("level="):
			return part.trim_prefix("level=").uri_decode()
	return ""


func _fit_window() -> void:
	var win := Vector2(get_window().size)
	if win.x <= 0.0 or win.y <= 0.0:
		return
	var dp := _pixels_per_dp()
	var short := clampf(minf(win.x, win.y) / dp * DENSITY, SHORT_SIDE_MIN, SHORT_SIDE_MAX)
	# A square base with aspect "expand": the short side is exactly `short`
	# logical pixels, the long side gets whatever the screen has.
	get_window().content_scale_size = Vector2i(int(short), int(short))


static func _pixels_per_dp() -> float:
	if OS.has_feature("web"):
		return maxf(1.0, DisplayServer.screen_get_scale())  # devicePixelRatio
	if OS.has_feature("mobile"):
		return maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	return maxf(1.0, DisplayServer.screen_get_scale())


func show_menu() -> void:
	var menu := MainMenu.new()
	menu.levels = levels
	menu.playable = playable
	menu.admin = LevelCatalog.dev_mode()
	menu.chapters = chapters
	menu.level_chosen.connect(func(i: int):
		if i < 0:
			_swap(func(): show_menu())  # progress was reset; rebuild the menu
		else:
			_swap(func(): play(i)))
	menu.intro_chosen.connect(func(ch: Dictionary): _swap(func(): show_intro(ch, -1)))
	_set_screen(menu)
	Music.play(_menu_track())


## The menu plays the music of the chapter the player is up to.
func _menu_track() -> String:
	for l in levels.slice(0, playable):
		if not GameProgress.model.is_completed(l.id):
			return str(chapters.chapter_for(l.id).get("id", ""))
	return str(chapters.chapters[-1].get("id", "")) if not chapters.chapters.is_empty() else ""


## Start a level. The first level of a chapter opens with the chapter's
## story intro the first time round (with_intro = false skips it).
func play(index: int, with_intro := true) -> void:
	if index >= playable:
		show_menu()  # coming soon
		return
	var level := levels[index]
	if with_intro and chapters.opens_chapter(level.id):
		var ch := chapters.chapter_for(level.id)
		if not Settings.has_seen(str(ch.get("id", ""))):
			show_intro(ch, index)
			return
	if level.dimensions == 3 and not ClassDB.class_exists("Node3D"):
		_switch_to_3d_engine(level.id)
		return
	Music.play(str(chapters.chapter_for(level.id).get("id", "")))
	var screen = load(LEVEL_3D).new() if level.dimensions == 3 else LevelScreen.new()
	screen.setup(level, index + 1 < playable, index)
	screen.finished.connect(func(next: bool):
		if next and index + 1 < playable:
			_swap(func(): play(index + 1))
		else:
			_swap(func(): show_menu()))
	_set_screen(screen)


## Play a chapter intro, then the level `then_play` (or the menu if -1).
func show_intro(ch: Dictionary, then_play: int) -> void:
	Music.play(str(ch.get("id", "")))
	var intro := StoryIntro.new()
	intro.chapter = ch
	intro.finished.connect(func():
		if then_play >= 0:
			_swap(func(): play(then_play, false))
		else:
			_swap(func(): show_menu()))
	_set_screen(intro)


func _set_screen(screen: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = screen
	add_child(screen)
	if _fade != null:
		move_child(_fade, -1)


## Fade out, run `build` (which sets the next screen), fade back in.
func _swap(build: Callable) -> void:
	if _busy or not is_inside_tree():
		build.call()
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, FADE)
	tw.tween_callback(func():
		build.call()
		_busy = false)
	tw.tween_property(_fade, "color:a", 0.0, FADE * 1.4)
