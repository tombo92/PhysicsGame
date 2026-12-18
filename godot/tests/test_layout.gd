extends TestCase
## Every screen fits the window on phones (portrait and landscape), tablets
## and desktops: no visible control pokes out sideways, nothing outside a
## scroll area runs off the bottom, and every button is thumb-sized.
##
## The menu once overflowed upright phones and nobody noticed until the
## live review (PhysicsGame PR 4/7): this is the check that was missing.

## Window sizes in pixels (headless: 1 pixel = 1 CSS pixel).
const SIZES := {
	"small phone portrait": Vector2i(360, 640),
	"phone portrait": Vector2i(390, 844),
	"big phone portrait": Vector2i(430, 932),
	"phone landscape": Vector2i(844, 390),
	"small phone landscape": Vector2i(640, 360),
	"tablet portrait": Vector2i(820, 1180),
	"desktop": Vector2i(1280, 720),
}
const MAIN_SCENE := "res://scenes/main.tscn"
## Rounding slack in logical pixels.
const SLACK := 1.0


func test_menu_fits_every_screen() -> void:
	await _each_size(func(main: Control, label: String) -> void: _check_fits(main._screen, "menu, " + label))


func test_every_level_screen_fits_every_screen() -> void:
	await _each_size(_check_levels)


func test_intro_fits_every_screen() -> void:
	await _each_size(_check_intro)


## Tom (2026-12-18): "in landscape some levels are scaled oddly". On a
## landscape phone the speech bubble under the world took a fifth of the
## height and 2D worlds drew at about half the screen height (median 0.49).
## Now the bubble rides beside or under the world (WorldFit). Every 2D level
## must use the screen, and neither the bubble nor the ability button may
## cover the world.
func test_landscape_phones_draw_the_world_big() -> void:
	var before := tree.root.size
	for sz: Vector2i in [Vector2i(844, 390), Vector2i(667, 375), Vector2i(932, 430)]:
		tree.root.size = sz
		var main: Control = load(MAIN_SCENE).instantiate()
		tree.root.add_child(main)
		for f in 4:
			await tree.process_frame
		main.playable = main.levels.size()
		var shares := []
		for i in main.levels.size():
			var l: LevelData = main.levels[i]
			if l.dimensions >= 3:
				continue
			main.play(i, false)
			await tree.process_frame
			await tree.process_frame
			var screen = main._screen
			var world: Rect2 = screen._view.world_rect()
			var share := maxf(world.size.y / main.size.y, world.size.x / main.size.x)
			shares.append(share)
			check(share >= 0.52, "%s at %s: the world uses only %d %% of the screen" % [l.id, sz, int(share * 100)])
			var bubble: Control = screen._bubble
			check(bubble.get_parent() == screen._view, "%s at %s: the bubble rides in the view" % [l.id, sz])
			var g: Vector2 = screen._view.get_global_rect().position
			check(not bubble.get_global_rect().grow(-2.0).intersects(Rect2(world.position + g, world.size)),
					"%s at %s: the bubble covers the world" % [l.id, sz])
			if screen._ability_button != null:
				check(not screen._ability_button.get_global_rect().grow(-2.0).intersects(Rect2(world.position + g,
						world.size)), "%s at %s: the ability button covers the world" % [l.id, sz])
		shares.sort()
		check(shares[shares.size() / 2] >= 0.6, "at %s the median world uses %d %% of the screen" % [sz,
				int(shares[shares.size() / 2] * 100)])
		main.queue_free()
		await tree.process_frame
	tree.root.size = before


func test_check_finds_a_control_that_pokes_out() -> void:
	# The check itself must fail on an overflow, or the tests above prove nothing.
	var box := Control.new()
	box.size = Vector2(100, 100)
	tree.root.add_child(box)
	var wide := Button.new()
	wide.position = Vector2(50, 10)
	wide.size = Vector2(5000, 80)
	box.add_child(wide)
	var problems := _overflow(box, Rect2(Vector2.ZERO, Vector2(400, 400)))
	check(problems.size() == 1, "one overflow found, got %s" % [problems])
	box.queue_free()


func _check_levels(main: Control, label: String) -> void:
	main.playable = main.levels.size()  # also the "coming soon" levels (dev view)
	for i in main.levels.size():
		main.play(i, false)
		await tree.process_frame
		await tree.process_frame
		_check_fits(main._screen, "%s, %s" % [main.levels[i].id, label])


func _check_intro(main: Control, label: String) -> void:
	main.show_intro(main.chapters.chapters[0], -1)
	await tree.process_frame
	await tree.process_frame
	_check_fits(main._screen, "intro, " + label)


## Boot the real main scene once per window size and hand it to `body`.
func _each_size(body: Callable) -> void:
	var before := tree.root.size
	for label: String in SIZES:
		tree.root.size = SIZES[label]
		var main: Control = load(MAIN_SCENE).instantiate()
		tree.root.add_child(main)
		# Containers settle over a couple of frames (columns depend on width).
		for f in 4:
			await tree.process_frame
		await body.call(main, label)
		main.queue_free()
		await tree.process_frame
	tree.root.size = before


func _check_fits(screen: Control, label: String) -> void:
	if screen == null:
		check(false, "%s: no screen" % label)
		return
	var view := screen.get_viewport_rect()
	for p in _overflow(screen, view):
		check(false, "%s (view %s): %s" % [label, view.size, p])


## Visible controls under `root` that leave `view`, as readable strings.
## Inside a ScrollContainer only the horizontal direction counts (menus
## scroll vertically). Buttons must be at least UiKit.TOUCH on their short
## side. At most a few per screen, the first ones say enough.
func _overflow(root: Control, view: Rect2) -> PackedStringArray:
	var out := PackedStringArray()
	var stack: Array = [[root, false]]
	while not stack.is_empty() and out.size() < 5:
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var scrolled: bool = item[1]
		if node is CanvasItem and not (node as CanvasItem).visible:
			continue
		if node is Control:
			var r := (node as Control).get_global_rect()
			var sideways := r.position.x < view.position.x - SLACK or r.end.x > view.end.x + SLACK
			var down := not scrolled and r.end.y > view.end.y + SLACK
			if sideways or down:
				out.append("%s '%s' at %s" % [node.get_class(), _name(node), r])
			elif node is Button and _is_touch_target(node) and minf(r.size.x, r.size.y) < UiKit.TOUCH - SLACK:
				out.append("button '%s' is only %s" % [_name(node), r.size])
		var inner := scrolled or node is ScrollContainer
		for c in node.get_children():
			stack.append([c, inner])
	return out


## Buttons a finger has to hit; the off-screen ones are already reported.
static func _is_touch_target(b: Button) -> bool:
	return b.mouse_filter != Control.MOUSE_FILTER_IGNORE and not b.disabled


static func _name(node: Node) -> String:
	if node is Button and (node as Button).text != "":
		return (node as Button).text
	if node is Label:
		return (node as Label).text.left(30)
	return str(node.name)
