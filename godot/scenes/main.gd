extends Control
## Entry point: swaps between the menu and level screens.

var levels: Array[LevelData] = []
var _screen: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	levels = LevelCatalog.load_all()
	show_menu()


func show_menu() -> void:
	var menu := MainMenu.new()
	menu.levels = levels
	menu.level_chosen.connect(func(i: int):
		if i < 0:
			show_menu()  # progress was reset; rebuild with locks
		else:
			play(i))
	_swap(menu)


func play(index: int) -> void:
	var screen := LevelScreen.new()
	screen.setup(levels[index], index + 1 < levels.size())
	screen.finished.connect(func(next: bool):
		if next and index + 1 < levels.size():
			play(index + 1)
		else:
			show_menu())
	_swap(screen)


func _swap(screen: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = screen
	add_child(screen)


static func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	t.set_color("font_color", "Label", Palette.TEXT)
	return t
