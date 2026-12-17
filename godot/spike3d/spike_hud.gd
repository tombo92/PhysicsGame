extends Control
## 3D spike, HUD: the floating stick (same BobInput as the 2D game), the
## "up means away" glyph on the stick ring after a view swing, a back
## button, a frame-rate readout for the measurement and the win card.
## On the web it publishes window.bobSpike = {fps, view, won, swings} for
## tests/web/spike3d.py.

const SIZE_SMALL := 20
const HINT_COLOR := Color("8aa2ff")

var spike: Node3D

var _fps: Label
var _win: Control
var _publish_left := 0.0
var _frames := 0
var _frame_time := 0.0
var _slow_frames := 0
var _js_state = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A CanvasLayer cuts theme inheritance from Main; without this the web
	# engine (no default font) draws every label as boxes.
	theme = UiKit.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 12
	top.offset_right = -16
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	var back := UiKit.button("‹", _go_back)
	back.custom_minimum_size = Vector2(64, 64)
	top.add_child(back)
	var title := UiKit.label("3D test: Sideways Into Depth", SIZE_SMALL, Palette.TEXT_DIM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)
	_fps = UiKit.label("", SIZE_SMALL, Palette.TEXT_FAINT)
	_fps.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_fps)
	_build_win_card()
	if OS.has_feature("web"):
		var page = JavaScriptBridge.get_interface("window")
		if page != null:
			_js_state = JavaScriptBridge.create_object("Object")
			page.bobSpike = _js_state


func _process(delta: float) -> void:
	_frames += 1
	_frame_time += delta
	if delta > 1.0 / 40.0:
		_slow_frames += 1
	_publish_left -= delta
	if _publish_left <= 0.0:
		_publish_left = 0.5
		var fps := _frames / maxf(_frame_time, 1e-3)
		_fps.text = "%d fps" % roundi(fps)
		if _js_state != null:
			_js_state.fps = fps
			_js_state.slow = _slow_frames
			_js_state.view = "floor" if spike.sim.view == 1 else "front"
			_js_state.won = spike.sim.won
		_frames = 0
		_frame_time = 0.0
	if spike.won_for >= spike.WIN_CARD_DELAY and not _win.visible:
		_win.visible = true
		BobInput.release_pointer()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _win.visible:
		return
	if BobInput.handle_pointer(event):
		accept_event()


func _draw() -> void:
	var hint: bool = spike.hint_left > 0.0 and spike.sim.view == 1
	var r := BobInput.stick_radius()
	if BobInput.pointer_active:
		var a := BobInput.pointer_anchor
		draw_arc(a, r, 0, TAU, 48, Color(Palette.TEXT, 0.25), 3.0, true)
		var knob := a + (BobInput.pointer_current - a).limit_length(r)
		draw_circle(knob, 18, Color(Palette.BOB_GLOW, 0.8))
		if hint:
			_draw_away_glyph(a, r)
	elif hint:
		# No finger down: show the glyph on a ghost ring in the thumb zone.
		var c := Vector2(size.x * 0.5, size.y - r - 40)
		draw_arc(c, r, 0, TAU, 48, Color(Palette.TEXT, 0.12), 2.0, true)
		_draw_away_glyph(c, r)


## "Up = away" on the stick ring: an arrow at the top of the ring that
## leans into the picture, and the word under it.
func _draw_away_glyph(c: Vector2, r: float) -> void:
	var k := clampf(spike.hint_left / 0.4, 0.0, 1.0)
	var col := Color(HINT_COLOR, k)
	var tip := c + Vector2(0, -r - 34)
	var base := c + Vector2(0, -r + 6)
	draw_line(base, tip + Vector2(0, 8), col, 5.0, true)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-14, 18), tip + Vector2(14, 18)]), col)
	var f := UiKit.font(600)
	var text := "away"
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_SMALL).x
	draw_string(f, tip + Vector2(-w * 0.5, -10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_SMALL, col)


func _build_win_card() -> void:
	_win = PanelContainer.new()
	_win.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_win.add_theme_stylebox_override("panel", UiKit.box(Palette.PANEL, 18, Palette.PANEL_EDGE, 2, 24))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_win.add_child(col)
	var line := UiKit.label("There is another direction. Of course there is.")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(line)
	col.add_child(UiKit.button("Again", _again, true))
	_win.visible = false
	add_child(_win)
	resized.connect(_place_win)
	_win.resized.connect(_place_win)


## Centred, at most 0.86 of the short side wide, in the lower third so the
## flag stays visible.
func _place_win() -> void:
	var w := minf(size.x, size.y) * 0.86
	_win.custom_minimum_size.x = w
	_win.size = Vector2(w, 0)
	_win.size.y = _win.get_combined_minimum_size().y
	_win.position = Vector2((size.x - w) * 0.5, size.y * 0.62 - _win.size.y * 0.5)


func _again() -> void:
	_win.visible = false
	spike.restart()


func _go_back() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("location").assign("/game/bob")
	else:
		get_tree().quit()
