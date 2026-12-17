extends Node3D
## 3D spike, view layer: greybox deep_01 "Sideways Into Depth" on the 3D
## engine (/game/bob?engine=3d&spike=3d, locally `-- --spike3d`). See
## docs/design/3d-entry.md §3 and §7 step 1. Only the 3D engine has Node3D,
## so nothing in the 2D game may preload this file: main.gd loads it by path.
##
## What it tries out:
## - the stick pushes in the screen plane; a view ring swings the camera
##   from the front view to the tilted floor view in 600 ms;
## - the sim pauses during the swing, and a held push keeps its world
##   direction until the finger lifts or the stick falls into the dead zone;
## - depth cues: blob shadow, drop line, floor grid, fog; no shadow maps.

const Sim := preload("res://spike3d/spike_sim.gd")
const Hud := preload("res://spike3d/spike_hud.gd")
const BobBody := preload("res://spike3d/spike_bob.gd")

const SWING := 0.6
const HINT_SECONDS := 2.0
## A wall bump in the floor view shows the glyph again (at most every 3 s).
const BUMP_HINT_SECONDS := 1.5
const BUMP_HINT_EVERY := 3.0
## In the floor view walls are drawn this high, so their tops do not hide
## the way round (the sim keeps them full height; Bob cannot fly there).
const FLOOR_WALL_HEIGHT := 1.2
const WIN_CARD_DELAY := 0.3
const FOV := 30.0
## Portrait phones: the whole world would make Bob ~22 px tall (< the 24 px
## floor). There the camera shows a window this many units wide and follows
## Bob along x instead; landscape keeps the whole world in view.
const FOLLOW_SPAN := 11.0
const FOLLOW_RATE := 6.0
## Camera directions (from the scene's middle towards the camera).
const FRONT_DIR := Vector3(0, 0.21, 1)  # ~12° above the floor
const FLOOR_DIR := Vector3(0, 1, 0.4)  # ~22° from straight down

var sim := Sim.new()
var camera: Camera3D
var _focus_x := 0.0
var hud: Control
var hint_left := 0.0
## Seconds since the win (the HUD shows the card after WIN_CARD_DELAY), or -1.
var won_for := -1.0

var _bob: Node3D  # BobBody
var _shadow: MeshInstance3D
var _drop: MeshInstance3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _arrow: MeshInstance3D
var _swing_left := 0.0
var _swing_from := Transform3D()
## World push held over from before a swing (exit-gap rule), or ZERO, and
## the stick direction it came from.
var _held_push := Vector3.ZERO
var _held_stick := Vector2.ZERO
var _acc := 0.0
var _squash := 0.0
var _walls: Array[MeshInstance3D] = []
var _hint_cooldown := 0.0
var _warm_frames := 3


func _ready() -> void:
	_build_environment()
	_build_level()
	camera = Camera3D.new()
	camera.fov = FOV
	add_child(camera)
	camera.make_current()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.spike = self
	layer.add_child(hud)


func restart() -> void:
	sim = Sim.new()
	_held_push = Vector3.ZERO
	_swing_left = 0.0
	hint_left = 0.0
	_arrow.visible = false
	won_for = -1.0
	_set_wall_height(1.0)
	_fit_camera()


func is_swinging() -> bool:
	return _swing_left > 0.0


func _process(delta: float) -> void:
	if _swing_left > 0.0:
		_swing_left -= delta
		var t := 1.0 - maxf(_swing_left, 0.0) / SWING
		t = 1.0 - pow(1.0 - t, 3.0)  # ease-out
		camera.global_transform = _swing_from.interpolate_with(_target_transform(sim.view), t)
	else:
		_step_sim(delta)
		_follow(delta)
	hint_left = maxf(0.0, hint_left - delta)
	_hint_cooldown = maxf(0.0, _hint_cooldown - delta)
	if won_for >= 0.0:
		won_for += delta
	_arrow.visible = hint_left > 0.0 and sim.view == Sim.View.FLOOR
	if _warm_frames > 0:
		# Draw the arrow once at load so its material is compiled before play.
		_warm_frames -= 1
		_arrow.visible = true
	_update_visuals(delta)


func _step_sim(delta: float) -> void:
	_acc = minf(_acc + delta, 0.1)
	var stick: Vector2 = BobInput.get_push()
	# The held push ends when the finger lifts, the stick falls into the dead
	# zone, or the player clearly changes direction (> 45°, e.g. switching
	# arrow keys without a gap in between).
	if _held_push != Vector3.ZERO and (stick.length() <= BobInput.DEADZONE
			or absf(stick.angle_to(_held_stick)) > PI / 4.0):
		_held_push = Vector3.ZERO
	var push := Sim.map_push(stick, sim.view)
	if _held_push != Vector3.ZERO:
		push = _held_push * stick.length()
	var hop := Sim.wants_hop(stick, sim.view)
	while _acc >= Sim.DT:
		_acc -= Sim.DT
		sim.step(push, hop)
		if sim.just_landed > 0.0:
			_squash = clampf(sim.just_landed / 30.0, 0.1, 0.3)
		if sim.just_bumped > 0.5:
			if sim.view == Sim.View.FLOOR and _hint_cooldown <= 0.0:
				hint_left = maxf(hint_left, BUMP_HINT_SECONDS)
				_hint_cooldown = BUMP_HINT_EVERY
		if sim.won and won_for < 0.0:
			won_for = 0.0
			_squash = 0.3
		if sim.just_ringed:
			_start_swing(stick)
			break


func _start_swing(stick: Vector2) -> void:
	_focus_x = _wanted_focus()
	var held := stick.length() > BobInput.DEADZONE
	# Keep x (and z) of the held push, never y: the floor view cannot lift Bob.
	var world := Sim.map_push(stick, Sim.View.FRONT) * Vector3(1, 0, 1)
	held = held and world.length() > 0.2
	_held_push = world.normalized() if held else Vector3.ZERO
	_held_stick = stick if held else Vector2.ZERO
	_swing_from = camera.global_transform
	_swing_left = SWING
	create_tween().tween_method(_set_wall_height, 1.0, FLOOR_WALL_HEIGHT / Sim.WORLD.size.y, SWING)
	hint_left = HINT_SECONDS + SWING
	_acc = 0.0
	_ring_mat.emission_energy_multiplier = 3.0
	create_tween().tween_property(_ring_mat, "emission_energy_multiplier", 0.6, 0.5)


func _update_visuals(delta: float) -> void:
	_bob.position = sim.pos
	_squash = move_toward(_squash, 0.0, delta * 2.5)
	var speed := Vector2(sim.vel.x, sim.vel.z).length()
	_bob.pose(delta, sim.walked, speed, sim.facing, not sim.grounded, _squash)
	var h := sim.pos.y
	_shadow.position = Vector3(sim.pos.x, 0.02, sim.pos.z)
	var k := 1.0 / (1.0 + 0.18 * h)
	_shadow.scale = Vector3(k, 1, k)
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = 0.55 * k
	_drop.visible = h > 0.05
	_drop.position = Vector3(sim.pos.x, h * 0.5, sim.pos.z)
	_drop.scale = Vector3(1, maxf(h, 0.01), 1)
	_arrow.position = Vector3(sim.pos.x, 0.03, sim.pos.z - 1.5)


func _set_wall_height(k: float) -> void:
	for i in _walls.size():
		var w := Sim.WALLS[i]
		_walls[i].scale = Vector3(1, k, 1)
		_walls[i].position.y = w.position.y + w.size.y * k * 0.5


# ── camera ──────────────────────────────────────────────────────────────

func _fit_camera() -> void:
	if camera == null:
		return
	var size := get_viewport().get_visible_rect().size
	var portrait := size.y > size.x
	camera.keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT
	_focus_x = _wanted_focus()
	if _swing_left <= 0.0:
		camera.global_transform = _target_transform(sim.view)


func is_following() -> bool:
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x and Sim.WORLD.size.x > FOLLOW_SPAN


func _wanted_focus() -> float:
	return Sim.follow_focus_x(sim.pos.x, FOLLOW_SPAN) if is_following() else Sim.WORLD.get_center().x


func _follow(delta: float) -> void:
	if not is_following():
		return
	_focus_x = lerpf(_focus_x, _wanted_focus(), 1.0 - exp(-FOLLOW_RATE * delta))
	camera.global_transform = _target_transform(sim.view)


func _target_transform(v: int) -> Transform3D:
	var dir := (FLOOR_DIR if v == Sim.View.FLOOR else FRONT_DIR).normalized()
	var center := Sim.WORLD.get_center()
	if is_following():
		center.x = _focus_x
	if v == Sim.View.FRONT:
		center.y = 2.6
	var up := Vector3.FORWARD if v == Sim.View.FLOOR else Vector3.UP
	var d := _follow_distance() if is_following() else _fit_distance(center, dir, up)
	return Transform3D(Basis.looking_at(-dir, up), center + dir * d)


## Distance at which the window FOLLOW_SPAN units wide fills the screen width
## (portrait keeps the width, so FOV is the horizontal angle).
func _follow_distance() -> float:
	return FOLLOW_SPAN / (2.0 * tan(deg_to_rad(FOV) * 0.5))


## Smallest distance at which every corner of the world box is on screen,
## with a margin (binary search, cheap enough to run on resize).
func _fit_distance(center: Vector3, dir: Vector3, up: Vector3) -> float:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var t := tan(deg_to_rad(FOV) * 0.5) * 0.9
	var tan_v := t if camera.keep_aspect == Camera3D.KEEP_HEIGHT else t / aspect
	var tan_h := tan_v * aspect
	var basis := Basis.looking_at(-dir, up)
	var lo := 1.0
	var hi := 200.0
	for i in 40:
		var d := (lo + hi) * 0.5
		if _fits(center + dir * d, basis, tan_h, tan_v):
			hi = d
		else:
			lo = d
	return hi


func _fits(cam: Vector3, basis: Basis, tan_h: float, tan_v: float) -> bool:
	var box := Sim.WORLD
	for i in 8:
		var c := box.get_endpoint(i) - cam
		var depth := -c.dot(basis.z)
		if depth <= 0.1:
			return false
		if absf(c.dot(basis.x)) > depth * tan_h or absf(c.dot(basis.y)) > depth * tan_v:
			return false
	return true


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
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = false
	add_child(sun)


func _build_level() -> void:
	var w := Sim.WORLD
	_box(AABB(Vector3(0, -0.2, 0), Vector3(w.size.x, 0.2, w.size.z)), Palette.WORLD)
	_grid(w)
	_lid(w)
	for wall in Sim.WALLS:
		_walls.append(_box(wall, Palette.WALL_TOP))
	_goal()
	_ring_node()
	_bob_node()
	_arrow = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.45
	cone.height = 1.0
	_arrow.mesh = cone
	_arrow.rotation_degrees = Vector3(-90, 0, 0)  # tip points to -z (away)
	_arrow.material_override = _mat(Palette.FIELD, true)
	_arrow.visible = false
	add_child(_arrow)


func _bob_node() -> void:
	_bob = BobBody.new()
	add_child(_bob)
	_bob.build()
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


func _ring_node() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = Sim.RING_RADIUS - 0.12
	torus.outer_radius = Sim.RING_RADIUS + 0.12
	_ring.mesh = torus
	_ring.rotation_degrees = Vector3(0, 0, 90)  # hoop stands in the plane x = RING_X
	_ring.position = Vector3(Sim.RING_X, Sim.RING_CENTER.x, Sim.RING_CENTER.y)
	_ring_mat = _mat(Palette.FIELD)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Palette.FIELD
	_ring_mat.emission_energy_multiplier = 0.6
	_ring.material_override = _ring_mat
	add_child(_ring)


func _goal() -> void:
	var g := Sim.GOAL
	var zone := _box(g, Color(Palette.GOAL, 0.12), true)
	zone.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pole := _box(AABB(g.get_center() - Vector3(0.05, g.size.y * 0.5, 0.05), Vector3(0.1, 2.6, 0.1)),
		Palette.TEXT_DIM)
	pole.name = "Pole"
	var top := g.get_center() + Vector3(0, 2.6 - g.size.y * 0.5, 0)
	_box(AABB(top - Vector3(-0.05, 0.7, 0.04), Vector3(1.0, 0.65, 0.08)), Palette.GOAL, false, true)


## The world box's top edges and corner posts, so the ceiling the front view
## stops Bob at is visible (and the wall visibly reaches it).
func _lid(w: AABB) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var top := [Vector3(0, 0, 0), Vector3(w.size.x, 0, 0), Vector3(w.size.x, 0, w.size.z), Vector3(0, 0, w.size.z)]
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
	lid.material_override = _mat(Color(0.62, 0.7, 1.0, 0.3), true)
	add_child(lid)


func _grid(w: AABB) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for x in range(0, int(w.size.x) + 1):
		mesh.surface_add_vertex(Vector3(x, 0.01, 0))
		mesh.surface_add_vertex(Vector3(x, 0.01, w.size.z))
	for z in range(0, int(w.size.z) + 1):
		mesh.surface_add_vertex(Vector3(0, 0.01, z))
		mesh.surface_add_vertex(Vector3(w.size.x, 0.01, z))
	mesh.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = mesh
	grid.material_override = _mat(Color(0.62, 0.7, 1.0, 0.22), true)
	add_child(grid)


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


func _mat(color: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
