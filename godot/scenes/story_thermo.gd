class_name StoryThermo
extends RefCounted
## The chapter 9 intro scenes (heat), drawn on a StoryIntro's stage. Kept
## apart from story_intro.gd, like StoryLight. Bob's radius is 0.55 u.

const SCENES := ["cold", "jiggle", "lid", "spread", "warm"]


static func draw(o: StoryIntro, scene: String, c: Vector2, u: float, t: float) -> void:
	match scene:
		"cold":
			_scene_cold(o, c, u, t)
		"jiggle":
			_scene_jiggle(o, c, u, t)
		"lid":
			_scene_lid(o, c, u, t)
		"spread":
			_scene_spread(o, c, u, t)
		"warm":
			_scene_warm(o, c, u, t)


## Particles in `r` at temperature `temp`, like ThermoView's gas.
static func _gas(o: StoryIntro, r: Rect2, temp: float, t: float, n := 18) -> void:
	var col := ThermoView.temp_colour(temp)
	o._stage.draw_rect(r, Color(col, 0.08 + 0.1 * temp))
	o._stage.draw_rect(r, Color(col, 0.5), false, 2.0)
	var speed := 0.15 + 2.2 * sqrt(temp)
	for k in n:
		var h1 := fposmod(k * 0.618034, 1.0)
		var h2 := fposmod(k * 0.414214 + 0.3, 1.0)
		var ph := t * speed * (0.6 + 0.8 * h1)
		var x := 0.5 + 0.45 * sin(ph * 1.3 + k * 2.1) * (0.5 + 0.5 * h2) + (h1 - 0.5) * 0.4
		var y := 0.5 + 0.45 * cos(ph * 1.7 + k * 1.3) * (0.5 + 0.5 * h1) + (h2 - 0.5) * 0.4
		o._stage.draw_circle(r.position + Vector2(clampf(x, 0.03, 0.97), clampf(y, 0.03, 0.97)) * r.size, 3.0,
			Color(col, 0.8))


## Cold: Bob shivers, a few particles crawl, frost in the corners.
static func _scene_cold(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	_gas(o, Rect2(c - Vector2(u * 4.0, u * 1.6), Vector2(u * 8.0, u * 3.2)), 0.02, t, 10)
	var shiver := Vector2(sin(t * 40.0) * u * 0.03, 0)
	o._bob(c + shiver, u, Vector2(0, 0.3), "sleep" if fmod(t, 3.0) > 2.2 else "normal")


## A flame below a box: the particles speed up and turn warm.
static func _scene_jiggle(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var temp := clampf(t / 2.5, 0.05, 1.0)
	var box := Rect2(c - Vector2(u * 2.0, u * 1.8), Vector2(u * 4.0, u * 2.8))
	_gas(o, box, temp, t)
	_flame(o, Vector2(c.x, box.end.y + u * 0.9), u, temp, t)
	o._bob(c + Vector2(-u * 3.4, u * 0.6), u, Vector2(1, -0.2), "wow" if temp > 0.7 else "normal")


static func _flame(o: StoryIntro, base: Vector2, u: float, temp: float, t: float) -> void:
	var col := ThermoView.temp_colour(maxf(temp, 0.6))
	var size := u * (0.4 + 0.8 * temp) * (1.0 + 0.08 * sin(t * 13.0))
	UiKit.draw_glow(o._stage, base, u * (1.0 + temp), Color(col, 0.3))
	o._stage.draw_colored_polygon(PackedVector2Array([base + Vector2(-u * 0.35, 0),
		base + Vector2(0.15 * size * sin(t * 9.0), -size), base + Vector2(u * 0.35, 0)]), Color(col, 0.9))


## Hot gas under a lid pushes it up, with Bob on top.
static func _scene_lid(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var temp := clampf(t / 2.5, 0.1, 1.0)
	var floor_y := c.y + u * 2.0
	var lid_y := floor_y - u * (0.8 + 2.4 * temp)
	var w := u * 3.0
	_gas(o, Rect2(Vector2(c.x - w * 0.5, lid_y), Vector2(w, floor_y - lid_y)), temp, t)
	o._stage.draw_rect(Rect2(Vector2(c.x - w * 0.5 - 4, lid_y - u * 0.3), Vector2(w + 8, u * 0.3)), Palette.WALL_TOP)
	_flame(o, Vector2(c.x, floor_y + u * 0.8), u, temp, t)
	o._bob(Vector2(c.x, lid_y - u * 0.3 - u * 0.55), u, Vector2(0, 0.4), "happy" if temp > 0.8 else "normal")


## Three rooms in a row: the left one is hot, the warmth walks right.
static func _scene_spread(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var temps := [1.0, 0.0, 0.0]
	var k := 1.0 - exp(-t * 0.6)
	temps[0] = 1.0 - 0.6 * k
	temps[1] = 0.45 * k * (1.0 + 0.3 * (1.0 - k))
	temps[2] = 0.3 * k * k
	for i in 3:
		var r := Rect2(c + Vector2(u * (-4.2 + 2.9 * i), -u * 1.3), Vector2(u * 2.6, u * 2.6))
		_gas(o, r, temps[i], t, 12)
	for i in 2:
		var a := c + Vector2(u * (-1.45 + 2.9 * i) - u * 0.25, u * 1.8)
		UiKit.draw_arrow(o._stage, a, a + Vector2(u * 0.8, 0), Color(ThermoView.HOT, 0.4 + 0.5 * k), 3.0)
	o._bob(c + Vector2(u * 4.6, u * 1.0), u, Vector2(-1, -0.2), "normal")


## Warm Bob: a soft orange aura, and he jiggles a bit.
static func _scene_warm(o: StoryIntro, c: Vector2, u: float, t: float) -> void:
	var k := clampf(t / 2.0, 0.0, 1.0)
	UiKit.draw_glow(o._stage, c, u * (2.0 + 1.5 * k), Color(ThermoView.HOT, 0.12 + 0.2 * k))
	var jig := Vector2(sin(t * 31.0), cos(t * 27.0)) * u * 0.04 * k
	o._bob(c + jig, u, Vector2(0.3, 0.1), "happy" if k >= 1.0 else "normal")
