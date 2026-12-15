extends TestCase
## The input abstraction: every device ends up as one push vector.


func _input_node() -> Node:
	var n: Node = load("res://autoload/bob_input.gd").new()
	tree.root.add_child(n)
	return n


func _mouse(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	return e


func _motion(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	return e


func test_actions_are_registered() -> void:
	var n := _input_node()
	for a in ["push_left", "push_right", "push_up", "push_down", "reset_level", "back_to_menu", "confirm"]:
		check(InputMap.has_action(a), "%s registered" % a)
	n.free()


func test_drag_becomes_push_with_y_up() -> void:
	var n := _input_node()
	n.handle_pointer(_mouse(true, Vector2(400, 300)))
	check(n.get_push() == Vector2.ZERO, "pressing alone does not push")
	n.handle_pointer(_motion(Vector2(400, 0)))  # drag far up the screen
	var p: Vector2 = n.get_push()
	near(p.length(), 1.0, 1e-4, "clamped to full strength")
	check(p.y > 0.99, "screen-up is physics-up (got %s)" % p)
	n.handle_pointer(_mouse(false, Vector2(400, 0)))
	check(n.get_push() == Vector2.ZERO, "release stops pushing")
	n.free()


func test_small_drags_are_dead_zone() -> void:
	var n := _input_node()
	n.handle_pointer(_mouse(true, Vector2(100, 100)))
	n.handle_pointer(_motion(Vector2(103, 101)))
	check(n.get_push() == Vector2.ZERO, "jitter is ignored")
	n.free()


func test_one_d_session_drops_vertical_push() -> void:
	var l: LevelData = LevelCatalog.load_all()[0]
	check(l.dimensions == 1, "first level is 1D")
	var s := LevelSession.new(l)
	s.set_push(Vector2(0.6, 0.8))
	check(s.current_push() == Vector2(0.6, 0), "1D keeps only x")
