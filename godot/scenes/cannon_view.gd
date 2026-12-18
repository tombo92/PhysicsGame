class_name CannonView
extends RefCounted
## mech_10 (Tom, 2026-12-18: the chapter intro promised a cannon).


## The cannon Bob is fired from (world key "cannon": muzzle position and
## aim). It goes off as the level starts: a flash, then smoke drifting up.
static func draw(v: WorldView, def: Dictionary, t: float) -> void:
	var sc := v._scale
	var mouth := v.to_screen(LevelData._vec(def.get("position"), Vector2.ZERO))
	var aim := LevelData._vec(def.get("aim"), Vector2.RIGHT).normalized()
	var dir := Vector2(aim.x, -aim.y)
	var back := mouth - dir * 1.4 * sc
	var wheel := back.lerp(mouth, 0.35) + Vector2(0, 0.3 * sc)
	v.draw_line(back, mouth, Palette.WALL_EDGE, 0.75 * sc)
	v.draw_line(back, mouth, Palette.WALL_TOP, 0.45 * sc)
	v.draw_circle(mouth, 0.42 * sc, Palette.WALL_EDGE)
	v.draw_circle(mouth, 0.26 * sc, Palette.BACKGROUND)
	v.draw_circle(wheel, 0.42 * sc, Palette.WALL_EDGE)
	v.draw_arc(wheel, 0.3 * sc, 0.0, TAU, 20, Palette.WALL_TOP, 2.0, true)
	if t > 0.0 and t < 0.3:
		UiKit.draw_glow(v, mouth + dir * 0.4 * sc, (1.8 - t * 4.0) * sc, Color(Palette.ACCENT, 0.7))
	elif t < 2.0:
		for i in 3:
			var k := (t - 0.3) / 1.7
			var puff := mouth + dir * (0.4 + 0.6 * i) * sc + Vector2(0, -k * (1.0 + i * 0.4) * sc)
			v.draw_circle(puff, (0.25 + 0.3 * k + 0.08 * i) * sc, Color(Palette.TEXT_FAINT, 0.35 * (1.0 - k)))
