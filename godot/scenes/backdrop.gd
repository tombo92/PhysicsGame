class_name Backdrop
extends Control
## The space Bob lives in: a deep gradient, a faint nebula, slowly drifting
## dust motes and a vignette. Shared by every screen so moving between them
## feels like one place.

const MOTES := 46

var focus := Vector2(0.5, 0.42)  ## where the nebula glows, in 0..1 of the size

var _gradient: GradientTexture2D
var _motes: Array[Vector3] = []  # x, y (0..1), depth (0.3..1)
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new()
	g.colors = PackedColorArray([Palette.BACKGROUND_TOP, Palette.BACKGROUND_BOTTOM])
	_gradient = GradientTexture2D.new()
	_gradient.gradient = g
	_gradient.width = 4
	_gradient.height = 128
	_gradient.fill_from = Vector2(0, 0)
	_gradient.fill_to = Vector2(0, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in MOTES:
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0)))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_texture_rect(_gradient, r, false)
	var c := size * focus
	var big := size.length()
	UiKit.draw_glow(self, c, big * 0.55, Color(Palette.NEBULA, 0.22))
	UiKit.draw_glow(self, c + Vector2(size.x * 0.25, size.y * 0.2), big * 0.3, Color(Palette.FIELD, 0.06))
	for m in _motes:
		var y := fposmod(m.y - _t * 0.008 * m.z, 1.0)
		var x := m.x + sin(_t * 0.3 + m.y * 9.0) * 0.004
		var p := Vector2(x * size.x, y * size.y)
		var tw := 0.5 + 0.5 * sin(_t * (0.8 + m.z) + m.x * 20.0)
		var rad := 1.0 + m.z * 1.6
		draw_circle(p, rad, Color(0.8, 0.86, 1.0, 0.10 + 0.28 * m.z * tw))
	draw_texture_rect(UiKit.vignette_texture(), r, false)
