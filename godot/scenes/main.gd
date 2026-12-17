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
	var menu := _screen as MainMenu
	if page == null or page.bobHere == null or menu == null or not is_instance_valid(menu._hero):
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
	menu.chapters = chapters
	menu.level_chosen.connect(func(i: int):
		if i < 0:
			_swap(func(): show_menu())  # progress was reset; rebuild with locks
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
	Music.play(str(chapters.chapter_for(level.id).get("id", "")))
	var screen := LevelScreen.new()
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
