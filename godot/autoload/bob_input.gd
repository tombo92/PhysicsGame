extends Node
## Input abstraction layer (spec §3): keyboard, gamepad, mouse and touch all
## become one "push" vector of length <= 1, in physics orientation (y up).
##
## Pointer control is a floating joystick: press anywhere that is not a
## button, drag away from that point, and Bob is pushed in the drag
## direction, harder the further you drag. Touch arrives as emulated mouse
## events (Godot's default), so one code path serves both and the GUI keeps
## working on phones.
##
## Actions are registered here in code rather than in project.godot so the
## whole mapping lives in one readable place.

enum Device { KEYBOARD, POINTER, GAMEPAD }

## Drag distance for a full push, in logical pixels. The window keeps its
## short side at 520-800 logical pixels (see Main), so this is roughly a
## thumb's comfortable reach on any screen.
const STICK_RADIUS := 90.0
const DEADZONE := 0.12

var last_device := Device.POINTER
var pointer_active := false
## Screen-space anchor and current point of the floating stick.
var pointer_anchor := Vector2.ZERO
var pointer_current := Vector2.ZERO

var _pointer_push := Vector2.ZERO


func _ready() -> void:
	_register_actions()


func get_push() -> Vector2:
	var keys := Input.get_vector("push_left", "push_right", "push_down", "push_up", DEADZONE)
	if keys != Vector2.ZERO:
		return keys.limit_length(1.0)
	if pointer_active:
		return _pointer_push
	return Vector2.ZERO


## Hint text that matches whatever the player last touched.
func push_hint() -> String:
	match last_device:
		Device.KEYBOARD:
			return "arrow keys or WASD"
		Device.GAMEPAD:
			return "the left stick"
	return "drag anywhere"


## Feed a pointer event. Called from the level screen's _gui_input /
## _unhandled_input, so presses on buttons never reach it.
func handle_pointer(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pointer_active = true
			pointer_anchor = event.position
			pointer_current = event.position
			_pointer_push = Vector2.ZERO
			last_device = Device.POINTER
		else:
			release_pointer()
		return true
	if event is InputEventMouseMotion and pointer_active:
		pointer_current = event.position
		_update_pointer_push()
		return true
	return false


func release_pointer() -> void:
	pointer_active = false
	_pointer_push = Vector2.ZERO


func stick_radius() -> float:
	return STICK_RADIUS


func _update_pointer_push() -> void:
	var d := (pointer_current - pointer_anchor) / stick_radius()
	d.y = -d.y  # screen y is down, physics y is up
	_pointer_push = d.limit_length(1.0) if d.length() > DEADZONE else Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		last_device = Device.KEYBOARD
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3):
		last_device = Device.GAMEPAD


func _register_actions() -> void:
	_add_action("push_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("push_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("push_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("push_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_action("reset_level", [KEY_R], [JOY_BUTTON_Y], [])
	_add_action("back_to_menu", [KEY_ESCAPE], [JOY_BUTTON_BACK], [])
	_add_action("confirm", [KEY_ENTER, KEY_SPACE], [JOY_BUTTON_A], [])
	_add_action("ability", [KEY_E, KEY_SHIFT], [JOY_BUTTON_X], [])


func _add_action(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
