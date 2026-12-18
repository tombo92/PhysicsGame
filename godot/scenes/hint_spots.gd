class_name HintSpots
extends RefCounted
## Where on-screen hints (the gravity arrow) may go without covering the level.


## Where the gravity arrow goes: the first corner of the world (screen
## rect sb) where it and its label cover nothing. Walls, glass, lamps and the
## goal all used to end up under it.
static func gravity_spot(v: WorldView, sb: Rect2, goal: Rect2) -> Vector2:
	var corners := [Vector2(sb.size.x - 24, 30), Vector2(98, 30),
			Vector2(sb.size.x - 24, sb.size.y - 24), Vector2(98, sb.size.y - 24)]
	var busy := blockers(v, goal)
	var best: Vector2 = corners[0]
	var least := INF
	for c in corners:
		var box := Rect2(sb.position + c - Vector2(84, 20), Vector2(104, 34))
		# Covering the goal is worst, a wall only hides wall.
		var cost := 0.0
		for i in busy.size():
			if busy[i].intersects(box):
				cost += busy[i].intersection(box).get_area() * (50.0 if i == 0 else 1.0) + 1.0
		if cost == 0.0:
			return sb.position + c
		if cost < least:
			least = cost
			best = c
	return sb.position + best


## Screen rectangles of everything the gravity hint must not cover: every
## world object with a rect, points or a centre, plus the goal.
static func blockers(v: WorldView, goal: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = [v.rect_to_screen(goal).grow(24)]
	for key in v.session.level.world_def:
		var list: Variant = v.session.level.world_def[key]
		if not list is Array:
			continue
		for item in list:
			if not item is Dictionary:
				continue
			if item.has("rect"):
				out.append(v.rect_to_screen(LevelData._rect(item.rect)).grow(6))
			elif item.has("points"):
				var pts := PackedVector2Array()
				for q in item.points:
					pts.append(v.to_screen(Vector2(q[0], q[1])))
				var r := Rect2(pts[0], Vector2.ZERO)
				for q in pts:
					r = r.expand(q)
				out.append(r.grow(6))
			else:
				for k in ["position", "center", "pivot", "anchor"]:
					if item.has(k):
						var c := v.to_screen(LevelData._vec(item[k]))
						var rad := maxf(float(item.get("radius", item.get("length", 1.0))), 0.6) * v.px_per_m()
						out.append(Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0))
						break
	return out
