extends Node3D
## Bob with a body for the 3D spike: head, torso, two arms and two legs from
## primitives (same cream colour and dark eyes as the 2D Bob, see
## scenes/ui_kit.gd draw_bob). Origin = where his feet touch the floor.
## He faces +z locally; `pose()` turns him towards where he walks and swings
## arms and legs with the distance walked, so the stride matches the speed.

const HEAD_R := 0.62
const TORSO_R := 0.42
## Radians per unit walked: one full stride cycle every ~1.9 units.
const STRIDE := 3.3
const SWING_MAX := 0.75
const TURN_RATE := 14.0

var _yaw := PI * 0.5  # faces +x at the start
var _torso: MeshInstance3D
var _head: Node3D
var _limbs := {}


func build() -> void:
	var skin := _mat(Palette.BOB.lerp(Palette.BOB_GLOW, 0.15))
	skin.emission_enabled = true
	skin.emission = Palette.BOB_GLOW
	skin.emission_energy_multiplier = 0.3
	var limb := _mat(Palette.BOB.lerp(Palette.BOB_GLOW, 0.15).darkened(0.1))
	_torso = _blob(Vector3(0, 0.95, 0), Vector3(TORSO_R, TORSO_R * 1.05, TORSO_R * 0.9), skin)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.62, 0)
	add_child(_head)
	var head := _blob(Vector3.ZERO, Vector3.ONE * HEAD_R, skin, _head)
	head.name = "Head"
	var ink := _mat(Palette.BOB_EYE, true)
	for side in [-1.0, 1.0]:
		var eye := _blob(Vector3(side * 0.22, 0.08, HEAD_R * 0.9), Vector3(0.08, 0.11, 0.05), ink, _head)
		eye.name = "Eye"
	# Legs and arms hang from pivots, so rotating a pivot swings the limb.
	for side in [-1.0, 1.0]:
		var leg := _pivot(Vector3(side * 0.2, 0.55, 0))
		_blob(Vector3(0, -0.22, 0), Vector3(0.14, 0.26, 0.14), limb, leg)
		_blob(Vector3(0, -0.5, 0.07), Vector3(0.17, 0.07, 0.24), limb, leg)  # foot
		_limbs["leg%d" % int(side)] = leg
		var arm := _pivot(Vector3(side * 0.5, 1.2, 0))
		_blob(Vector3(0, -0.24, 0), Vector3(0.1, 0.27, 0.1), limb, arm)
		_limbs["arm%d" % int(side)] = arm


## `walked` = total distance walked, `speed` = floor speed, `facing` = (x, z)
## unit direction, `air` = true while hopping, `squash` = body squash 0..0.35.
func pose(delta: float, walked: float, speed: float, facing: Vector2, air: bool, squash: float) -> void:
	var target := atan2(facing.x, facing.y)
	_yaw = lerp_angle(_yaw, target, clampf(delta * TURN_RATE, 0.0, 1.0))
	rotation.y = _yaw
	var amp := clampf(speed / 4.5, 0.0, 1.0) * SWING_MAX
	var phase := walked * STRIDE
	if air:
		# Arms up, legs tucked a little: he is hopping, not walking.
		_swing(_limbs["arm-1"], -2.1)
		_swing(_limbs["arm1"], -2.1)
		_swing(_limbs["leg-1"], 0.35)
		_swing(_limbs["leg1"], -0.25)
	else:
		_swing(_limbs["leg-1"], sin(phase) * amp)
		_swing(_limbs["leg1"], -sin(phase) * amp)
		_swing(_limbs["arm-1"], -sin(phase) * amp * 0.9)
		_swing(_limbs["arm1"], sin(phase) * amp * 0.9)
	# Bob bobs: lifts twice per stride, squashes on landing.
	var bounce := absf(sin(phase)) * 0.07 * clampf(speed / 4.5, 0.0, 1.0)
	_torso.position.y = 0.95 + bounce
	_head.position.y = 1.62 + bounce + squash * -0.5
	var s := 1.0 + squash
	scale = Vector3(s, 1.0 / s, s)
	_head.rotation.z = sin(phase * 0.5) * 0.06 * clampf(speed / 4.5, 0.0, 1.0)


func _swing(pivot: Node3D, angle: float) -> void:
	pivot.rotation.x = angle


func _pivot(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	return n


func _blob(at: Vector3, radii: Vector3, material: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	mi.mesh = sphere
	mi.scale = radii
	mi.position = at
	mi.material_override = material
	(parent if parent != null else self).add_child(mi)
	return mi


func _mat(color: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
