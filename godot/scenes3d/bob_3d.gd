extends Node3D
## Bob with a body in 3D (chapter "Another Direction" and the spike).
## Deliberately out of proportion (Tom, 2026-12-17): a huge head on a tiny
## body, and the body itself is properly proportioned (torso, short legs
## with feet, stubby arms). Same cream colour and dark oval eyes as the
## 2D Bob (scenes/ui_kit.gd draw_bob), plus a glint in the eyes and a
## small smile so he reads as cute (no blush: Tom).
## Origin = where his feet touch the floor. He faces +z locally; `pose()`
## turns the body to where he walks, swings arms and legs with the distance
## walked (short legs: quick little steps), leans into the walk and lets the
## heavy head lag behind the body. The head turns towards the camera so the
## face stays visible while he walks sideways.

const HEAD_R := 0.85
const HEAD_Y := 1.5
const TORSO_Y := 0.5
const TORSO_RADII := Vector3(0.22, 0.25, 0.19)
## Joints sit just inside the torso's skin, so a limb's rounded end is hidden in
## the body and nothing floats or shows a gap, whatever the pose.
const SHOULDER := Vector3(0.15, 0.64, 0.0)
const HIP := Vector3(0.1, 0.32, 0.0)
const ARM_R := 0.065
const ARM_LEN := 0.34   # capsule: joint to fingertip
const LEG_R := 0.075
const LEG_LEN := 0.3    # capsule: joint to sole
const ARM_OUT := 0.3    # arms hang a little away from the body (radians)
## Radians per unit walked: short legs take quick steps.
const STRIDE := 4.6
const SWING_MAX := 0.95
const TURN_RATE := 14.0
const BLINK_EVERY := 3.2
const BLINK_TIME := 0.13

var _yaw := PI * 0.5  # faces +x at the start
var _clock := 0.0
var _lag := 0.0
var _torso: MeshInstance3D
var _head: Node3D
var _eyes: Array[MeshInstance3D] = []
var _limbs := {}


func build() -> void:
	var skin := _mat(Palette.BOB.lerp(Palette.BOB_GLOW, 0.15))
	skin.emission_enabled = true
	skin.emission = Palette.BOB_GLOW
	skin.emission_energy_multiplier = 0.3
	var limb := _mat(Palette.BOB.lerp(Palette.BOB_GLOW, 0.15).darkened(0.1))
	_torso = _blob(Vector3(0, TORSO_Y, 0), TORSO_RADII, skin)
	_head = Node3D.new()
	_head.position = Vector3(0, HEAD_Y, 0)
	add_child(_head)
	_blob(Vector3.ZERO, Vector3(HEAD_R, HEAD_R * 0.94, HEAD_R * 0.96), skin, _head)
	_build_face(_head)
	# Legs and arms hang from pivots at the joints, so rotating a pivot swings
	# the limb around its joint and it stays attached in every pose.
	for side in [-1.0, 1.0]:
		var leg := _pivot(Vector3(side * HIP.x, HIP.y, HIP.z))
		_capsule(Vector3(0, -LEG_LEN * 0.5 + LEG_R, 0), LEG_R, LEG_LEN, limb, leg)
		_blob(Vector3(0, -LEG_LEN + 0.035, 0.05), Vector3(0.115, 0.055, 0.16), limb, leg)  # foot, soles on the floor
		_limbs["leg%d" % int(side)] = leg
		var arm := _pivot(Vector3(side * SHOULDER.x, SHOULDER.y, SHOULDER.z))
		_capsule(Vector3(0, -ARM_LEN * 0.5 + ARM_R, 0), ARM_R, ARM_LEN, limb, arm)
		_limbs["arm%d" % int(side)] = arm


func _build_face(head: Node3D) -> void:
	var ink := _mat(Palette.BOB_EYE, true)
	var white := _mat(Color.WHITE, true)
	for side in [-1.0, 1.0]:
		var e := Vector3(side * 0.31, -0.03, HEAD_R * 0.9)
		var eye := _blob(e, Vector3(0.125, 0.19, 0.06), ink, head)
		_eyes.append(eye)
		_blob(e + Vector3(-0.04, 0.08, 0.045), Vector3(0.045, 0.05, 0.02), white, head)  # glint
	# A small smile: seven dots on an arc, lowest in the middle.
	for i in 7:
		var t := float(i) / 6.0 * 2.0 - 1.0  # -1 .. 1
		var at := Vector3(t * 0.15, -0.2 - (1.0 - t * t) * 0.05, HEAD_R * 0.93)
		var dot := _blob(at, Vector3.ONE * 0.03, ink, head)
		dot.name = "Smile%d" % i


## `walked` = total distance walked, `speed` = floor speed, `facing` = (x, z)
## unit direction, `air` = true while hopping, `squash` = body squash 0..0.35.
func pose(delta: float, walked: float, speed: float, facing: Vector2, air: bool, squash: float) -> void:
	_clock += delta
	var target := atan2(facing.x, facing.y)
	_yaw = lerp_angle(_yaw, target, clampf(delta * TURN_RATE, 0.0, 1.0))
	rotation.y = _yaw
	var run := clampf(speed / 4.5, 0.0, 1.0)
	var amp := run * SWING_MAX
	var phase := walked * STRIDE
	if air:
		# Arms thrown forward and out, legs tucked a little: he is hopping, not walking.
		_arm("arm-1", -1.5, -0.6)
		_arm("arm1", -1.5, 0.6)
		_swing(_limbs["leg-1"], 0.4)
		_swing(_limbs["leg1"], -0.3)
	else:
		_swing(_limbs["leg-1"], sin(phase) * amp)
		_swing(_limbs["leg1"], -sin(phase) * amp)
		_arm("arm-1", -sin(phase) * amp * 0.9, -ARM_OUT)
		_arm("arm1", sin(phase) * amp * 0.9, ARM_OUT)
	# He bobs: up twice per stride. The heavy head follows a beat later, tilts
	# with the steps, leans into the walk and squashes on landing.
	var bounce := absf(sin(phase)) * 0.06 * run
	var lag := absf(sin(phase - 0.7)) * 0.1 * run
	_lag = lerpf(_lag, lag, clampf(delta * 20.0, 0.0, 1.0))
	_torso.position.y = TORSO_Y + bounce
	_head.position.y = HEAD_Y + _lag - squash * 0.9
	_head.rotation.z = sin(phase) * 0.09 * run
	_head.rotation.x = 0.1 * run  # chin forward
	# Turn the face to the camera (it looks along -z): at most 1.1 rad off.
	var off := clampf(wrapf(0.0 - _yaw, -PI, PI), -1.1, 1.1) * 0.65
	_head.rotation.y = lerpf(_head.rotation.y, off, clampf(delta * 10.0, 0.0, 1.0))
	var blink := fmod(_clock, BLINK_EVERY) < BLINK_TIME
	for eye in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 0.03 if blink else 0.19, clampf(delta * 40.0, 0.0, 1.0))
	var s := 1.0 + squash
	scale = Vector3(s, 1.0 / s, s)


func _swing(pivot: Node3D, angle: float) -> void:
	pivot.rotation.x = angle


## Arms swing forward and back (x) and out to the side (z).
func _arm(key: String, swing: float, out: float) -> void:
	_limbs[key].rotation = Vector3(swing, 0.0, out)


## The pivot a limb hangs from ("arm-1", "arm1", "leg-1", "leg1").
func limb_pivot(key: String) -> Node3D:
	return _limbs[key]


func _pivot(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	return n


## A limb: a capsule, so both ends are round. `length` is the whole length.
func _capsule(at: Vector3, radius: float, length: float, material: Material, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = length
	capsule.radial_segments = 12
	capsule.rings = 4
	mi.mesh = capsule
	mi.position = at
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _blob(at: Vector3, radii: Vector3, material: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24 if radii.x > 0.5 else 12
	sphere.rings = 12 if radii.x > 0.5 else 6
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
