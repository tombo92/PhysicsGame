class_name WaveView
extends RefCounted
## Draws the wave layer's ropes and ponds (chapter 6) for a WorldView.
## Pure view: it only reads the WaveModule and the world.


static func draw_ropes(v: WorldView, wave: WaveModule) -> void:
	for i in wave.ropes.size():
		var r: Dictionary = wave.ropes[i]
		var pts := PackedVector2Array()
		var n := int((r.x1 - r.x0) / 0.15) + 1
		for k in n + 1:
			var x: float = lerpf(r.x0, r.x1, float(k) / n)
			pts.append(v.to_screen(Vector2(x, wave.rope_height(i, x))))
		v.draw_polyline(pts, Color(Palette.TRAIL, 0.18), 9.0, true)
		v.draw_polyline(pts, Color(Palette.TEXT_DIM, 0.95), 3.0, true)
		for x in [r.x0, r.x1]:
			var foot := v.to_screen(Vector2(x, r.y))
			v.draw_line(foot, foot + Vector2(0, 26), Palette.WALL_TOP, 6.0)
			v.draw_circle(foot, 5.0, Palette.WALL_EDGE)


static func _pond_entry(v: WorldView, i: int, pond: Dictionary) -> Dictionary:
	while v.pond_cache.size() <= i:
		v.pond_cache.append({})
	if not v.pond_cache[i].is_empty():
		return v.pond_cache[i]
	var rect: Rect2 = pond.rect
	var cols := 72
	var rows := maxi(8, int(round(cols * rect.size.y / rect.size.x)))
	var d1 := PackedFloat32Array()
	var d2 := PackedFloat32Array()
	var deadly := PackedByteArray()
	for y in rows:
		for x in cols:
			var p := rect.position + Vector2((x + 0.5) / cols * rect.size.x, (1.0 - (y + 0.5) / rows) * rect.size.y)
			d1.append(p.distance_to(pond.sources[0]))
			d2.append(p.distance_to(pond.sources[1]))
			deadly.append(1 if WorldGeometry.pond_intensity(pond, p) > float(pond.deadly_above) else 0)
	var img := Image.create_empty(cols, rows, false, Image.FORMAT_RGBA8)
	var entry := {"cols": cols, "rows": rows, "d1": d1, "d2": d2, "deadly": deadly,
		"img": img, "tex": ImageTexture.create_from_image(img)}
	v.pond_cache[i] = entry
	return entry


static func draw_pond(v: WorldView, i: int, pond: Dictionary) -> void:
	var e := _pond_entry(v, i, pond)
	var k := TAU / float(pond.wavelength)
	var wt := k * float(pond.speed) * v.session.elapsed
	var img: Image = e.img
	var cols: int = e.cols
	var d1: PackedFloat32Array = e.d1
	var d2: PackedFloat32Array = e.d2
	var deadly: PackedByteArray = e.deadly
	for idx in d1.size():
		var u := (cos(k * d1[idx] - wt) + cos(k * d2[idx] - wt)) * 0.5
		var c: Color
		if deadly[idx] == 1:
			c = Color(Palette.HAZARD, 0.30 + 0.12 * absf(u))
		else:
			c = Color(Palette.FIELD, 0.10 * absf(u))
		img.set_pixel(idx % cols, idx / cols, c)
	(e.tex as ImageTexture).update(img)
	v.draw_texture_rect(e.tex, v.rect_to_screen(pond.rect), false)
	for src in pond.sources:
		var p := v.to_screen(src) + Vector2(0, sin(wt) * 3.0)
		UiKit.draw_glow(v, p, 22.0, Color(Palette.FIELD, 0.35))
		v.draw_circle(p, 7.0, Palette.FIELD)


## A timed gate (chapter 5): open, or closed with a light that fills up
## as its next opening gets close.
static func draw_gate(v: WorldView, wave: WaveModule, i: int) -> void:
	var g: Dictionary = wave.gates[i]
	var rr := v.rect_to_screen(g.rect)
	if wave.gate_open(i):
		v.draw_rect(rr, Color(Palette.GOAL, 0.08))
		v.draw_rect(rr, Color(Palette.GOAL, 0.5), false, 2.0)
		return
	v._wall_box.draw(v.get_canvas_item(), rr)
	var k := 1.0 - wave.gate_wait(i) / float(g.period)
	var bar := Rect2(rr.position + Vector2(rr.size.x * 0.25, rr.size.y * (1.0 - k)),
		Vector2(rr.size.x * 0.5, rr.size.y * k))
	v.draw_rect(bar, Color(Palette.FIELD, 0.25 + 0.35 * k))


## Pendulum rods go on top of the perception arrows, which point along
## them, so a swing always reads as a swing. They stop at the cup's rim.
static func draw_rods(v: WorldView, wave: WaveModule) -> void:
	var r := v._bob_radius() * 1.45
	for cup in wave.cups:
		if cup.type == "pendulum":
			var pv := v.to_screen(cup.pivot)
			var p := v.to_screen(cup.pos)
			UiKit.draw_rod(v, pv, p + (pv - p).normalized() * r * 1.1, Color(Palette.TEXT_DIM, 0.9), 3.0)


## Cups, clocks and gates (chapter 5), drawn for a WorldView.
static func draw_oscillators(v: WorldView, wave: WaveModule) -> void:
	var ci: CanvasItem = v
	for i in wave.gates.size():
		draw_gate(v, wave, i)
	for i in wave.clocks.size():
		var c: Dictionary = wave.clocks[i]
		var ang := wave.clock_angle(i)
		var pv := v.to_screen(c.pivot)
		var end := v.to_screen(c.pivot + Vector2(sin(ang), -cos(ang)) * c.length)
		UiKit.draw_rod(ci, pv, end, Color(Palette.FIELD, 0.55), 2.0)
		UiKit.draw_glow(ci, end, 26.0 + 30.0 * v._clock_flash, Color(Palette.FIELD, 0.25 + 0.4 * v._clock_flash))
		v.draw_circle(end, 7.0, Palette.FIELD)
		v._label(pv + Vector2(-20, -12), "clock", Color(Palette.FIELD, 0.8))
	var r := v._bob_radius() * 1.45
	for i in wave.cups.size():
		var cup: Dictionary = wave.cups[i]
		var p := v.to_screen(cup.pos)
		var col := Color(Palette.BOB_GLOW, 0.85 if i == wave.bob_cup else 0.35)
		if i == wave.bob_cup and v._cup_flash > 0.0:
			UiKit.draw_glow(ci, p, r * (2.0 + 1.5 * v._cup_flash), Color(Palette.BOB_GLOW, 0.45 * v._cup_flash))
		if cup.type != "pendulum":
			var base := v.to_screen(cup.base)
			UiKit.draw_spring(ci, base, p - (p - base).normalized() * r, r * 0.9, Color(Palette.TEXT_DIM, 0.8))
		var up := Vector2(cup.opening.x, -cup.opening.y)
		UiKit.draw_cup(ci, p + up * -r * 0.25, r, up, col)
