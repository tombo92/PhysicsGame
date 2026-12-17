extends SceneTree
# Contact sheet of the 3D spike's Bob in four poses (stand, walk, hop, walk away):
#   xvfb-run godot --path godot --resolution 1400x520 --fixed-fps 60 -s tools/bob3d_sheet.gd -- out.png [zoom]
# A second argument takes a close-up of the body and its joints.
# Needs the 3D engine classes, so it runs in the editor binary only.
var frame := 0
var bobs: Array = []
func _initialize() -> void:
	var script = load("res://spike3d/spike_bob.gd")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.BACKGROUND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.8)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.9
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	var zoom := OS.get_cmdline_user_args().size() > 1
	cam.position = Vector3(5.0, 1.3, 5.2) if zoom else Vector3(5.0, 2.4, 10.5)
	cam.look_at(Vector3(5.0, 0.45, 0) if zoom else Vector3(5.0, 0.9, 0))
	for i in 4:
		var b = script.new()
		root.add_child(b)
		b.build()
		b.position = Vector3(i * 3.4 - 0.2, 0, 0)
		bobs.append(b)
func _process(_d: float) -> bool:
	frame += 1
	var poses := [
		[0.0, 0.0, Vector2(0, 1), false, 0.0],      # standing, facing the camera
		[3.7, 4.5, Vector2(1, 0), false, 0.0],     # walking sideways mid-stride
		[2.0, 0.0, Vector2(1, 0), true, 0.0],      # hopping
		[1.3, 4.5, Vector2(0, -1), false, 0.0],    # walking away
	]
	for i in 4:
		var p: Array = poses[i]
		bobs[i].pose(1.0 / 60.0, p[0], p[1], p[2], p[3], p[4])
	if frame == 40:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
		return true
	return false
