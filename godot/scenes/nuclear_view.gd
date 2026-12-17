class_name NuclearView
extends RefCounted
## Draws the radioactivity layer (chapter 7) for a WorldView: lumps of
## unstable nuclei that lose dots one by one (always in the same order) and
## show how many are left and their half-life, rays of alpha, beta and
## gamma up to the sheet that stops them, and the sheets themselves.
## Pure view: it only reads the NuclearModule.

const NUCLEUS := Color("b8f23e")
const RAY := {"alpha": Color("ffcf6b"), "beta": Color("7fe0ff"), "gamma": Color("d59bff")}
const GREEK := {"alpha": "α", "beta": "β", "gamma": "γ"}
const MATERIAL := {"paper": Color("efe6d2"), "aluminium": Color("b9c3d1"), "lead": Color("6e7486")}


static func draw_world(v: WorldView, nuc: NuclearModule, t: float) -> void:
	var s := v.px_per_m()
	for i in nuc.lumps.size():
		_draw_lump(v, nuc, i, s, t)
	for sh in nuc.sheets:
		_draw_sheet(v, sh, s)
	for src in nuc.sources:
		_draw_source(v, src, s, t)


## Rays go on top of everything in the world (they are light-ish).
static func draw_rays(v: WorldView, ci: CanvasItem, nuc: NuclearModule, t: float) -> void:
	for src in nuc.sources:
		var a := v.to_screen(src.pos)
		var b := v.to_screen(src.end)
		var col: Color = RAY.get(src.kind, Color.WHITE)
		var len := a.distance_to(b)
		if len < 1.0:
			continue
		var dir := (b - a) / len
		var nrm := Vector2(-dir.y, dir.x)
		ci.draw_line(a, b, Color(col, 0.18), 10.0)
		# Packets: alpha fat and slow, beta thin and quick, gamma a wiggle.
		var speed := {"alpha": 90.0, "beta": 220.0, "gamma": 360.0}.get(src.kind, 200.0) as float
		var gap := 26.0
		var d := fposmod(t * speed, gap)
		while d < len:
			var p := a + dir * d
			match str(src.kind):
				"alpha":
					ci.draw_circle(p, 4.0, Color(col, 0.9))
				"beta":
					ci.draw_line(p - dir * 5.0, p + dir * 5.0, Color(col, 0.9), 2.0)
				_:
					var q := p + nrm * 4.0 * sin(d * 0.6)
					ci.draw_line(q - dir * 6.0, q + dir * 6.0, Color(col, 0.9), 2.0)
			d += gap
		ci.draw_circle(b, 5.0, Color(col, 0.5))


static func _draw_source(v: WorldView, src: Dictionary, s: float, t: float) -> void:
	var p := v.to_screen(src.pos)
	var col: Color = RAY.get(src.kind, Color.WHITE)
	var k := maxf(12.0, s * 0.4)
	UiKit.draw_glow(v, p, k * 2.5, Color(col, 0.25 + 0.1 * sin(t * 7.0)))
	v.draw_circle(p, k, Palette.PANEL_HI)
	v.draw_arc(p, k, 0, TAU, 24, col, 2.5, true)
	# Three blades of the warning sign.
	for i in 3:
		var a := TAU * i / 3.0 - PI * 0.5
		v.draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a - 0.5) * k * 0.3,
			p + Vector2.from_angle(a - 0.5) * k * 0.85, p + Vector2.from_angle(a + 0.5) * k * 0.85,
			p + Vector2.from_angle(a + 0.5) * k * 0.3]), Color(col, 0.85))
	var font := UiKit.font(700)
	var txt := str(GREEK.get(src.kind, "?"))
	v.draw_string(font, p + Vector2(k + 4.0, 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)


static func _draw_sheet(v: WorldView, sh: Dictionary, s: float) -> void:
	var r := v.rect_to_screen(sh.rect)
	var col: Color = MATERIAL.get(sh.material, Palette.WALL_EDGE)
	v.draw_rect(r, Color(col, 0.75))
	v.draw_rect(r, col.lightened(0.2), false, 1.5)
	var name := {"paper": "paper", "aluminium": "aluminium", "lead": "lead"}.get(sh.material, "?") as String
	MomentumView._label(v, Vector2(r.get_center().x, r.end.y + 15.0), name, clampi(int(s * 0.4), 12, 15),
		Color(col, 0.95))


## A lump: a grid of dots, one per nucleus, that go out in a fixed shuffled
## order as N(t) falls; "N left" and "half-life" on top. Gone: rubble.
static func _draw_lump(v: WorldView, nuc: NuclearModule, i: int, s: float, t: float) -> void:
	var l: Dictionary = nuc.lumps[i]
	var r := v.rect_to_screen(l.rect)
	var total := int(l.nuclei)
	var left := int(ceil(nuc.remaining(i) - 1e-6))
	if l.gone:
		for k in 8:
			var x := r.position.x + r.size.x * fposmod(k * 0.618, 1.0)
			var y := r.end.y + 4.0 + 6.0 * fposmod(k * 0.414, 1.0)
			v.draw_rect(Rect2(Vector2(x, y), Vector2(5, 4)), Color(Palette.WALL_EDGE, 0.6))
		return
	v.draw_rect(r, Color(Palette.WALL, 0.95))
	v.draw_rect(r, Color(NUCLEUS, 0.5), false, 2.0)
	# Grid sized to the lump's shape.
	var cols := maxi(1, int(round(sqrt(total * r.size.x / maxf(r.size.y, 1.0)))))
	var rows := int(ceil(float(total) / cols))
	var cell := Vector2(r.size.x / cols, r.size.y / rows)
	var dot := clampf(minf(cell.x, cell.y) * 0.32, 1.2, 4.0)
	for k in total:
		# Nucleus k decays when the count drops past its rank.
		var rank := int(posmod(k * 37 + 11, total))
		var alive := rank < left
		var c := Vector2(r.position.x + cell.x * (k % cols + 0.5), r.position.y + cell.y * (k / cols + 0.5))
		if alive:
			var jig := Vector2(sin(t * 9.0 + k), cos(t * 7.0 + k * 1.3)) * 0.6
			v.draw_circle(c + jig, dot, Color(NUCLEUS, 0.85))
		else:
			v.draw_circle(c, dot * 0.6, Color(Palette.TEXT_FAINT, 0.35))
	var label := str(l.label)
	var head := "%s  %d left" % [label, left] if label != "" else "%d left" % left
	var size := clampi(int(s * 0.42), 12, 15)
	MomentumView._label(v, Vector2(r.get_center().x, r.position.y - 22.0), head, size, Color(NUCLEUS, 0.95))
	var need := int(ceil(float(l.gone_below) * total))
	MomentumView._label(v, Vector2(r.get_center().x, r.position.y - 6.0),
		"half-life %ss · gives way at %d" % [MomentumView._num(float(l.half_life)), need], size - 2, Palette.TEXT_DIM)


# ── Events (called by WorldView) ────────────────────────────────────────

## Geiger clicks as nuclei go, a rumble when a lump gives way.
static func track(v: WorldView, nuc: NuclearModule) -> void:
	var seen: Dictionary = v.nuc_seen
	var count := 0
	for i in nuc.lumps.size():
		if not nuc.lumps[i].gone:
			count += int(ceil(nuc.remaining(i) - 1e-6))
	if int(seen.get("count", count)) > count:
		v.nuclear_event.emit("click", float(int(seen.get("count", count)) - count))
	seen.count = count
	if int(seen.get("crumble", 0)) != nuc.crumble_serial:
		seen.crumble = nuc.crumble_serial
		var c := v.rect_to_screen(nuc.lumps[nuc.last_crumble].rect).get_center()
		v.add_ring(c, 90.0, 0.6, NUCLEUS)
		v.add_sparks(c, 24, NUCLEUS)
		v.shake(4.0)
		v.nuclear_event.emit("crumble", 1.0)


static func sync(v: WorldView, nuc: NuclearModule) -> void:
	v.nuc_seen = {"crumble": nuc.crumble_serial}
