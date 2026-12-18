extends Node3D
## The 3D world of one level of "Another Direction" (docs/design/3d-entry.md):
## builds meshes from a Sim3D (floor, boxes, goal, view rings, fields,
## launcher, Bob) and points the camera for the current view. Only the 3D
## engine has Node3D, so nothing in the 2D game may preload this file:
## Level3DScreen is loaded by path (main.gd) and preloads it.
##
## Views (Sim3D.views, the level picks): "lane" side-on (stick walks x, up
## hops), "floor" from above and tilted (stick walks anywhere), "along" down
## the field (a helix looks like a circle), "across" from the side (the helix
## looks like a wave). A view ring swings the camera in SWING s; the screen
## pauses the sim meanwhile.
##
## Depth cues instead of shadow maps (phones): a blob shadow under Bob and
## under every floating box, drop lines down to whatever is below, a floor
## grid and fog.

const BobBody := preload("res://scenes3d/bob_3d.gd")

const SWING := 0.6
const FOV := 30.0
## In views from above, boxes taller than this are drawn FLOOR_WALL_HEIGHT
## high, so their tops do not hide the way round (the sim keeps them full height).
const TALL := 3.0
const FLOOR_WALL_HEIGHT := 1.2
## Portrait phones: a wide world would make Bob tiny. The camera then shows
## a window this many units wide and follows Bob along x.
const FOLLOW_SPAN := 11.0
const FOLLOW_RATE := 6.0
const TRAIL_POINTS := 360
## Share of the screen height kept free at the top for the HUD's top bar.
const TOP_BAND := 0.16
## Camera directions (from the scene's middle towards the camera) and up.
const DIRS := {
	"lane": Vector3(0, 0.21, 1),  # ~12° above the floor
	"floor": Vector3(0, 1, 0.4),  # ~22° from straight down
	"along": Vector3(-1, 0.18, 0.3),  # behind the launcher, down the field
	"across": Vector3(0.12, 0.22, 1),
}

var sim: Sim3D
var camera: Camera3D

var _bob: Node3D
var _ball: Node3D
var _shadow: MeshInstance3D
var _drop: MeshInstance3D
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_points: PackedVector3Array = []
var _rings: Array[MeshInstance3D] = []
var _tall: Array[Dictionary] = []  # {mesh, box}
var _launcher: Node3D
var _focus_x := 0.0
var _swing_left := 0.0
var _swing_from := Transform3D()
var _squash := 0.0
var _wall_k := 1.0


func setup(p_sim: Sim3D) -> void:
	sim = p_sim
	_build_environment()
	_build_level()
	camera = Camera3D.new()
	camera.fov = FOV
	add_child(camera)
	camera.make_current()
	_focus_x = _wanted_focus()
	_set_wall_height(_wall_target(sim.view_name()))
	fit_camera()


func is_swinging() -> bool:
	return _swing_left > 0.0


## Start the camera swing to the sim's current view (after a view ring).
func swing() -> void:
	_swing_from = camera.global_transform
	_swing_left = SWING
	_focus_x = _wanted_focus()
	create_tween().tween_method(_set_wall_height, _wall_k, _wall_target(sim.view_name()), SWING)
	if sim.just_gated >= 0 and sim.just_gated < _rings.size():
		var m := _rings[sim.just_gated].material_override as StandardMaterial3D
		m.emission_energy_multiplier = 3.0
		create_tween().tween_property(m, "emission_energy_multiplier", 0.25, 0.5)
		create_tween().tween_property(m, "albedo_color:a", 0.25, 0.8)


## Jump to the current view without the swing (tools, tests).
func snap_view() -> void:
	_swing_left = 0.0
	_set_wall_height(_wall_target(sim.view_name()))
	fit_camera()


## Back to the start (the screen has reset the sim).
func restart() -> void:
	_swing_left = 0.0
	_trail_points.clear()
	_trail_mesh.clear_surfaces()
	for r in _rings:
		var m := r.material_override as StandardMaterial3D
		m.albedo_color.a = 1.0
		m.emission_energy_multiplier = 0.6
	_set_wall_height(_wall_target(sim.view_name()))
	_focus_x = _wanted_focus()
	fit_camera()


func land(strength: float) -> void:
	_squash = clampf(strength / 30.0, 0.1, 0.3)


func _process(delta: float) -> void:
	if _swing_left > 0.0:
		_swing_left -= delta
		var t := 1.0 - maxf(_swing_left, 0.0) / SWING
		t = 1.0 - pow(1.0 - t, 3.0)  # ease-out
		camera.global_transform = _swing_from.interpolate_with(_target_transform(sim.view_name()), t)
	elif is_following():
		_focus_x = lerpf(_focus_x, _wanted_focus(), 1.0 - exp(-FOLLOW_RATE * delta))
		camera.global_transform = _target_transform(sim.view_name())
	_update_bob(delta)


func _update_bob(delta: float) -> void:
	var body := sim.mode == "body"
	_bob.visible = body
	_ball.visible = not body
	_squash = move_toward(_squash, 0.0, delta * 2.5)
	if body:
		_bob.position = sim.pos
		var speed := Vector2(sim.vel.x, sim.vel.z).length()
		_bob.pose(delta, sim.walked, speed, sim.facing, not sim.grounded, _squash)
	else:
		_ball.position = sim.pos
		_ball.rotate_x(-delta * sim.vel.length() * 2.0)
		_launcher.visible = sim.in_launcher
		if not sim.in_launcher:
			_add_trail(sim.pos)
	var ground := support_y(sim.pos)
	var h := maxf(sim.pos.y - ground, 0.0)
	_shadow.position = Vector3(sim.pos.x, ground + 0.02, sim.pos.z)
	var k := 1.0 / (1.0 + 0.18 * h)
	_shadow.scale = Vector3(k, 1, k) * (1.0 if body else 0.6)
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = 0.55 * k
	_drop.visible = h > 0.05
	_drop.position = Vector3(sim.pos.x, ground + h * 0.5, sim.pos.z)
	_drop.scale = Vector3(1, maxf(h, 0.01), 1)


## The highest floor or box top under point p (at or below it).
func support_y(p: Vector3) -> float:
	var top := sim.bounds.position.y
	for b in sim.boxes:
		var t := b.end.y
		if t > top and t <= p.y + 0.05 and p.x >= b.position.x and p.x <= b.end.x \
				and p.z >= b.position.z and p.z <= b.end.z:
			top = t
	return top


func _add_trail(p: Vector3) -> void:
	if not _trail_points.is_empty() and _trail_points[-1].distance_to(p) < 0.05:
		return
	_trail_points.append(p)
	if _trail_points.size() > TRAIL_POINTS:
		_trail_points.remove_at(0)
	_trail_mesh.clear_surfaces()
	if _trail_points.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for q in _trail_points:
		_trail_mesh.surface_add_vertex(q)
	_trail_mesh.surface_end()


# ── camera ──────────────────────────────────────────────────────────────

func fit_camera() -> void:
	if camera == null:
		return
	var size := get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_WIDTH if size.y > size.x else Camera3D.KEEP_HEIGHT
	_focus_x = _wanted_focus()
	if _swing_left <= 0.0:
		camera.global_transform = _target_transform(sim.view_name())


func is_following() -> bool:
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x and sim.bounds.size.x > FOLLOW_SPAN and sim.view_name() != "along"


func _wanted_focus() -> float:
	if not is_following():
		return sim.bounds.get_center().x
	var lo := sim.bounds.position.x + FOLLOW_SPAN * 0.5
	var hi := sim.bounds.end.x - FOLLOW_SPAN * 0.5
	return clampf(sim.pos.x, lo, hi)


func _target_transform(view: String) -> Transform3D:
	var dir: Vector3 = DIRS.get(view, DIRS.lane).normalized()
	var center := sim.bounds.get_center()
	if view == "lane":
		center.y = minf(center.y, 2.6)
	if is_following():
		center.x = _focus_x
	var up := Vector3.FORWARD if view == "floor" else Vector3.UP
	var d := _follow_distance() if is_following() else _fit_distance(center, dir, up)
	var basis := Basis.looking_at(-dir, up)
	# The world was fitted into the screen minus the top bar: move the camera
	# up by that band, so the world sits below the bar.
	var size := get_viewport().get_visible_rect().size
	var tan_v := tan(deg_to_rad(FOV) * 0.5)
	if camera.keep_aspect == Camera3D.KEEP_WIDTH:
		tan_v /= size.x / maxf(size.y, 1.0)
	return Transform3D(basis, center + dir * d + basis.y * d * tan_v * TOP_BAND)


## Distance at which a window FOLLOW_SPAN units wide fills the screen width
## (portrait keeps the width, so FOV is the horizontal angle).
func _follow_distance() -> float:
	return FOLLOW_SPAN / (2.0 * tan(deg_to_rad(FOV) * 0.5)) + sim.bounds.size.z * 0.5


## Smallest distance at which every corner of the world box is on screen,
## with a margin (binary search, cheap enough to run on resize).
func _fit_distance(center: Vector3, dir: Vector3, up: Vector3) -> float:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var t := tan(deg_to_rad(FOV) * 0.5) * 0.86
	var tan_v := t if camera.keep_aspect == Camera3D.KEEP_HEIGHT else t / aspect
	var tan_h := tan_v * aspect
	var basis := Basis.looking_at(-dir, up)
	var box := sim.bounds
	if sim.view_name() != "lane" and sim.view_name() != "across":
		box.size.y = minf(box.size.y, TALL)  # tall walls are drawn low from above
	var lo := 1.0
	var hi := 300.0
	for i in 40:
		var d := (lo + hi) * 0.5
		if _fits(box, center + dir * d, basis, tan_h, tan_v * (1.0 - TOP_BAND)):
			hi = d
		else:
			lo = d
	return hi


static func _fits(box: AABB, cam: Vector3, basis: Basis, tan_h: float, tan_v: float) -> bool:
	for i in 8:
		var c := box.get_endpoint(i) - cam
		var depth := -c.dot(basis.z)
		if depth <= 0.1:
			return false
		if absf(c.dot(basis.x)) > depth * tan_h or absf(c.dot(basis.y)) > depth * tan_v:
			return false
	return true


func _wall_target(view: String) -> float:
	return 0.0 if view == "floor" else 1.0


## k = 1: tall boxes at full height; k = 0: FLOOR_WALL_HEIGHT high.
func _set_wall_height(k: float) -> void:
	_wall_k = k
	for t in _tall:
		var b: AABB = t.box
		var h := lerpf(FLOOR_WALL_HEIGHT, b.size.y, k)
		var mi: MeshInstance3D = t.mesh
		mi.scale = Vector3(1, h / b.size.y, 1)
		mi.position.y = b.position.y + h * 0.5


# ── scene ───────────────────────────────────────────────────────────────

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.BACKGROUND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.8)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Palette.BACKGROUND
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = false
	add_child(sun)


func _build_level() -> void:
	var w := sim.bounds
	_box(AABB(Vector3(w.position.x, w.position.y - 0.2, w.position.z), Vector3(w.size.x, 0.2, w.size.z)),
		Palette.WORLD)
	_grid(w)
	_lid(w)
	for b in sim.boxes:
		var mi := _box(b, Palette.WALL_TOP)
		if b.size.y > TALL:
			_tall.append({"mesh": mi, "box": b})
		if b.position.y > w.position.y + 0.05:
			_box_shadow(b)
	for f in sim.fields:
		_field(f.box, f.b)
	for g in sim.gates:
		_ring(g)
	_goal()
	_bob_nodes()
	_launcher_node()


## A floating box: its shadow on whatever is below it, and a drop line.
func _box_shadow(b: AABB) -> void:
	var c := b.get_center()
	var ground := support_y(Vector3(c.x, b.position.y - 0.01, c.z))
	var quad := _box(AABB(Vector3(b.position.x, ground + 0.015, b.position.z), Vector3(b.size.x, 0.01, b.size.z)),
		Color(0, 0, 0, 0.45), true)
	quad.name = "BoxShadow"
	var h := b.position.y - ground
	if h > 0.3 and b.size.x < 2.0 and b.size.z < 2.5:
		_line(Vector3(c.x, ground, c.z), Vector3(c.x, b.position.y, c.z), Color(Palette.TEXT_DIM, 0.7))


func _field(box: AABB, b: Vector3) -> void:
	if b.length() < 1e-6:
		return
	var tint := _box(box, Color(Palette.FIELD, 0.05), true)
	tint.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Field lines along B on a 3 x 3 grid across it, with arrow heads.
	var d := b.normalized()
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := d.cross(side).normalized()
	var c := box.get_center()
	var reach := _half_extent(box, d)
	var span := minf(_half_extent(box, side), _half_extent(box, other)) * 0.6
	for i in [-1, 0, 1]:
		for j in [-1, 0, 1]:
			var o: Vector3 = c + side * span * i + other * span * j
			_line(o - d * reach, o + d * reach, Color(Palette.FIELD, 0.35))
			for s in [-0.5, 0.0, 0.5]:
				var cone := MeshInstance3D.new()
				var m := CylinderMesh.new()
				m.top_radius = 0.0
				m.bottom_radius = 0.12
				m.height = 0.3
				m.radial_segments = 8
				cone.mesh = m
				cone.material_override = _mat(Color(Palette.FIELD, 0.6), true)
				add_child(cone)
				cone.position = o + d * reach * s
				cone.basis = _basis_along(d)


static func _half_extent(box: AABB, d: Vector3) -> float:
	return absf(d.x) * box.size.x * 0.5 + absf(d.y) * box.size.y * 0.5 + absf(d.z) * box.size.z * 0.5


## A basis whose y axis points along d (cylinders and tori stand on y).
static func _basis_along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y)).orthonormalized()


func _ring(g: Dictionary) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	var r := float(g.radius)
	torus.inner_radius = r - 0.12
	torus.outer_radius = r + 0.12
	torus.rings = 48
	ring.mesh = torus
	var axis := {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}.get(g.axis, Vector3.RIGHT) as Vector3
	ring.basis = _basis_along(axis)
	ring.position = g.center
	var m := _mat(Palette.FIELD)
	m.emission_enabled = true
	m.emission = Palette.FIELD
	m.emission_energy_multiplier = 0.6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = m
	add_child(ring)
	_rings.append(ring)


func _goal() -> void:
	var g := sim.goal
	var zone := _box(g, Color(Palette.GOAL, 0.14), true)
	zone.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	if sim.mode == "point":
		var edge := _box(g.grow(0.04), Color(Palette.GOAL, 0.35), true)
		edge.material_override.cull_mode = BaseMaterial3D.CULL_FRONT
		return
	var foot := Vector3(g.get_center().x, g.position.y, g.get_center().z)
	_box(AABB(foot - Vector3(0.05, 0, 0.05), Vector3(0.1, 2.6, 0.1)), Palette.TEXT_DIM)
	_box(AABB(foot + Vector3(0.05, 1.9, -0.04), Vector3(1.0, 0.65, 0.08)), Palette.GOAL, false, true)


func _bob_nodes() -> void:
	_bob = BobBody.new()
	add_child(_bob)
	_bob.build()
	# Curled up (point mode): a ball with his face, so it is still Bob.
	_ball = Node3D.new()
	add_child(_ball)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = Sim3D.BALL_RADIUS
	sphere.height = Sim3D.BALL_RADIUS * 2.0
	ball.mesh = sphere
	var skin := _mat(Palette.BOB.lerp(Palette.BOB_GLOW, 0.15))
	skin.emission_enabled = true
	skin.emission = Palette.BOB_GLOW
	skin.emission_energy_multiplier = 0.6
	ball.material_override = skin
	_ball.add_child(ball)
	for s in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = 0.06
		e.height = 0.16
		eye.mesh = e
		eye.material_override = _mat(Palette.BOB_EYE, true)
		eye.position = Vector3(s * 0.13, 0.05, Sim3D.BALL_RADIUS * 0.92)
		_ball.add_child(eye)
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.material_override = _mat(Color(Palette.TRAIL, 0.8), true)
	add_child(_trail)
	_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.6
	disc.bottom_radius = 0.6
	disc.height = 0.01
	disc.radial_segments = 24
	_shadow.mesh = disc
	_shadow.material_override = _mat(Color(0, 0, 0, 0.55), true)
	add_child(_shadow)
	_drop = MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.03
	line.bottom_radius = 0.03
	line.height = 1.0
	line.radial_segments = 6
	_drop.mesh = line
	_drop.material_override = _mat(Color(Palette.TEXT_DIM, 0.7), true)
	add_child(_drop)


## The launcher (point mode): a short tube Bob sits in, pointing where he flies.
func _launcher_node() -> void:
	_launcher = Node3D.new()
	add_child(_launcher)
	_launcher.visible = false
	if sim.launcher.is_empty():
		return
	var tube := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.6
	cyl.height = 1.0
	tube.mesh = cyl
	var m := _mat(Color(Palette.ACCENT, 0.45))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	tube.material_override = m
	var dir := Sim3D._v3(sim.launcher.get("direction"), Vector3.RIGHT).normalized()
	tube.basis = _basis_along(dir)
	tube.position = Sim3D._v3(sim.launcher.get("position")) - dir * 0.3
	_launcher.add_child(tube)


## The world box's top edges and corner posts, so its size reads in depth.
func _lid(w: AABB) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var p := w.position
	var top := [p, p + Vector3(w.size.x, 0, 0), p + Vector3(w.size.x, 0, w.size.z), p + Vector3(0, 0, w.size.z)]
	for i in 4:
		var a: Vector3 = top[i] + Vector3(0, w.size.y, 0)
		var b: Vector3 = top[(i + 1) % 4] + Vector3(0, w.size.y, 0)
		mesh.surface_add_vertex(a)
		mesh.surface_add_vertex(b)
		mesh.surface_add_vertex(top[i])
		mesh.surface_add_vertex(a)
	mesh.surface_end()
	var lid := MeshInstance3D.new()
	lid.mesh = mesh
	lid.material_override = _mat(Color(0.62, 0.7, 1.0, 0.25), true)
	add_child(lid)


func _grid(w: AABB) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var y := w.position.y + 0.01
	for x in range(ceili(w.position.x), floori(w.end.x) + 1):
		mesh.surface_add_vertex(Vector3(x, y, w.position.z))
		mesh.surface_add_vertex(Vector3(x, y, w.end.z))
	for z in range(ceili(w.position.z), floori(w.end.z) + 1):
		mesh.surface_add_vertex(Vector3(w.position.x, y, z))
		mesh.surface_add_vertex(Vector3(w.end.x, y, z))
	mesh.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = mesh
	grid.material_override = _mat(Color(0.62, 0.7, 1.0, 0.2), true)
	add_child(grid)


func _line(a: Vector3, b: Vector3, color: Color) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)
	mesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, true)
	add_child(mi)


func _box(b: AABB, color: Color, transparent := false, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = b.size
	mi.mesh = mesh
	mi.position = b.get_center()
	var m := _mat(color, transparent)
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.8
	mi.material_override = m
	add_child(mi)
	return mi


static func _mat(color: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
