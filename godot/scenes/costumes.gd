class_name Costumes
extends RefCounted
## Bob's seasonal costumes (see EasterEggs.costume), drawn in code like
## everything else. Rules (docs/art-style.md):
##   * drawn in Bob's own frame, so they squash and stretch with him;
##   * sizes in multiples of his radius r, light from the top left: one
##     base tone, one shadow tone, one highlight, and a thin ink outline
##     (Bob's eye colour) that also smooths the polygon edges;
##   * they sit on arcs around his centre and never cover his eyes;
##   * only secondary motion: a slow idle sway plus a lean against his
##     motion (taken from the stretch vector);
##   * below r 20 the small details go, below r 12 only the silhouette is
##     left, 15 % bigger, so it still reads at 11 px.

const INK := Color("1a1d2b")
const FUR := Color("f2ead9")
const FUR_SHADE := Color("cfc4b0")
const SANTA := Color("c94a55")
const SANTA_SHADE := Color("8e2f3c")
const SANTA_HI := Color("e27a80")
const BUNNY_PINK := Color("e3a1ae")
const HEADBAND := Color("7d6bb0")
const HEART := Color("e0607a")
const HEART_SHADE := Color("a8405a")
const HEART_HI := Color("f4a0b0")
const WITCH := Color("5e4a96")
const WITCH_SHADE := Color("3c2f66")
const WITCH_RIM := Color("8b78c4")
const WITCH_BAND := Color("2a2140")
const BUCKLE := Color("c9b27a")

## Detail levels by Bob's on-screen radius.
const FULL_R := 20.0
const SILHOUETTE_R := 12.0


## Draw `kind` on a Bob of radius `r` at `p`. `frame` is his squash and
## stretch (rotation already undone), `stretch` the same vector draw_bob got.
static func draw(ci: CanvasItem, p: Vector2, r: float, kind: String, frame: Transform2D, stretch: Vector2) -> void:
	var t := UiKit.anim_clock if UiKit.anim_clock >= 0.0 else Time.get_ticks_msec() / 1000.0
	var tiny := r < SILHOUETTE_R
	var base := Transform2D(0.0, p) * frame
	if tiny:  # grow 15 % around the top of his head
		base = base * Transform2D(0.0, Vector2(1.15, 1.15), 0.0, Vector2(0, -r * 0.15))
		t = 0.0
	var lean := clampf(-stretch.x * 0.8, -0.3, 0.3)
	match kind:
		"hat":
			_santa(ci, base, r, t, lean)
		"easter":
			_bunny(ci, base, r, t)
		"valentine":
			_valentine(ci, base, r, t)
		"halloween":
			_witch(ci, base, r, t, lean)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Santa hat -------------------------------------------------------------

static func _santa(ci: CanvasItem, base: Transform2D, r: float, t: float, lean: float) -> void:
	ci.draw_set_transform_matrix(base * Transform2D(0.17, Vector2.ZERO))
	var apex := Vector2(0.15, -1.72) * r
	var sway := 0.1 * sin(TAU * t / 2.2) + lean
	var tip := _turn(Vector2(1.05, -1.2) * r, apex, sway)
	var cone := PackedVector2Array()
	cone.append_array(_bez(Vector2(-0.74, -0.67) * r, Vector2(-0.55, -1.65) * r, apex, 12))
	cone.append_array(_bez(apex, _turn(Vector2(0.85, -1.75) * r, apex, sway * 0.5), tip, 10).slice(1))
	cone.append_array(_bez(tip, _turn(Vector2(0.55, -1.25) * r, apex, sway * 0.5), Vector2(0.74, -0.67) * r, 10)
			.slice(1))
	for i in range(1, 8):  # close along his head, under the brim
		cone.append(Vector2.from_angle(lerpf(-0.74, -PI + 0.74, i / 8.0)) * r * 0.95)
	var w := _ink_width(r)
	if r >= SILHOUETTE_R:
		ci.draw_colored_polygon(cone, SANTA_SHADE)
		ci.draw_colored_polygon(_shrink(cone, Vector2(-0.12, -1.5) * r, 0.88), SANTA)
	else:
		ci.draw_colored_polygon(cone, SANTA)
	_outline(ci, cone, w)
	if r >= FULL_R:  # a soft fold of light down the left side
		ci.draw_polyline(_bez(Vector2(-0.52, -0.85) * r, Vector2(-0.4, -1.5) * r, Vector2(0.08, -1.6) * r, 8),
				SANTA_HI, r * 0.06, true)
	_fur_brim(ci, r, w, r >= FULL_R)
	_pompom(ci, tip + Vector2(0.05, 0.12) * r, r * (0.26 if r < SILHOUETTE_R else 0.2), w)


## The white fur brim: a band on Bob's head between 0.86 r and 1.08 r.
static func _fur_brim(ci: CanvasItem, r: float, w: float, fluffy: bool) -> void:
	var a0 := deg_to_rad(-148.0)
	var a1 := deg_to_rad(-32.0)
	var n := 28
	var band := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		var bump := 0.05 * absf(sin(a * 13.0)) if fluffy else 0.0
		band.append(Vector2.from_angle(a) * r * (1.07 + bump))
	for i in range(n, -1, -1):
		band.append(Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r * 0.84)
	ci.draw_colored_polygon(band, FUR)
	if r >= SILHOUETTE_R:  # shade along the lower edge, where it meets his face
		var shade := PackedVector2Array()
		for i in n + 1:
			shade.append(Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r * 0.93)
		for i in range(n, -1, -1):
			shade.append(Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r * 0.84)
		ci.draw_colored_polygon(shade, FUR_SHADE)
	for a in [a0, a1]:  # rounded ends
		ci.draw_circle(Vector2.from_angle(a) * r * 0.97, r * 0.13, FUR)
		ci.draw_arc(Vector2.from_angle(a) * r * 0.97, r * 0.13, a + PI * 0.5, a + PI * 1.5, 8, INK, w, true)
	ci.draw_polyline(band.slice(0, n + 1), INK, w, true)
	ci.draw_polyline(band.slice(n + 1), INK, w, true)


static func _pompom(ci: CanvasItem, c: Vector2, pr: float, w: float) -> void:
	pr = maxf(pr, 2.5)
	ci.draw_circle(c, pr, FUR_SHADE)
	ci.draw_circle(c + Vector2(-0.18, -0.18) * pr, pr * 0.78, FUR)
	ci.draw_arc(c, pr, 0.0, TAU, 20, INK, w, true)


# --- Bunny ears --------------------------------------------------------------

static func _bunny(ci: CanvasItem, base: Transform2D, r: float, t: float) -> void:
	var w := _ink_width(r)
	for side in [-1.0, 1.0]:
		var phase := 0.0 if side < 0.0 else 0.6
		var swing := 0.05 * sin(TAU * (t + phase) / 2.2)
		var fold := 0.0 if side < 0.0 else 0.75 + 0.12 * sin(TAU * (t + phase) / 2.2)
		ci.draw_set_transform_matrix(base * Transform2D(side * 0.22 + swing, Vector2(side * 0.37, -0.9) * r))
		var outer := _ear(r, 1.1, 0.21, side * fold, 0.0, 1.0)
		ci.draw_colored_polygon(outer, FUR_SHADE if r >= SILHOUETTE_R else FUR)
		if r >= SILHOUETTE_R:
			ci.draw_colored_polygon(_shrink(outer, Vector2(-0.1, -0.6) * r, 0.86), FUR)
		if r >= SILHOUETTE_R:
			ci.draw_colored_polygon(_ear(r, 1.1, 0.11, side * fold, 0.15, 0.85), BUNNY_PINK)
		_outline(ci, outer, w)
	# The headband holds them on, along his head.
	ci.draw_set_transform_matrix(base)
	var arc := PackedVector2Array()
	for i in 25:
		arc.append(Vector2.from_angle(deg_to_rad(lerpf(-160.0, -20.0, i / 24.0))) * r * 0.97)
	ci.draw_polyline(arc, INK, r * 0.12 + w * 2.0, true)
	ci.draw_polyline(arc, HEADBAND, r * 0.12, true)
	for end in [arc[0], arc[arc.size() - 1]]:  # rounded ends
		ci.draw_circle(end, r * 0.06, HEADBAND)
	if r >= FULL_R:
		ci.draw_polyline(arc.slice(3, 11), HEADBAND.lightened(0.35), r * 0.035, true)


## One ear as a polygon: a spine of `length` r going up, bending by `fold`
## radians over its top third; half width peaks at 60 % of the length.
## `from`/`to` cut a part of it (the pink inner ear).
static func _ear(r: float, length: float, half: float, fold: float, from: float, to: float) -> PackedVector2Array:
	var n := 14
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var pos := Vector2.ZERO
	var step := length * r / n
	for i in n + 1:
		var s := float(i) / n
		var dir := Vector2.from_angle(-PI * 0.5 + fold * smoothstep(0.5, 0.8, s))
		if i > 0:
			pos += dir * step
		if s < from or s > to:
			continue
		var u := s / 0.6 * 0.5 if s < 0.6 else 0.5 + (s - 0.6) / 0.4 * 0.5
		var h := maxf(half * pow(sin(PI * u), 0.75), half * 0.55 * (1.0 - s)) * r
		if from > 0.0:  # the inner ear tapers to a point at both ends
			h *= sin(PI * clampf((s - from) / (to - from), 0.0, 1.0)) * 0.6 + 0.4
		var nrm := Vector2(-dir.y, dir.x)
		left.append(pos - nrm * h)
		right.append(pos + nrm * h)
	right.reverse()
	left.append_array(right)
	return left


# --- Valentine ---------------------------------------------------------------

static func _valentine(ci: CanvasItem, base: Transform2D, r: float, t: float) -> void:
	ci.draw_set_transform_matrix(base)
	var w := _ink_width(r)
	if r < SILHOUETTE_R:  # one heart just above him, so it reads small
		heart(ci, Vector2(0.3, -1.3) * r, r * 0.45, w, false)
		return
	for side in [-1.0, 1.0]:  # a blush
		ci.draw_set_transform_matrix(base * Transform2D(0.0, Vector2(1.0, 0.57), 0.0, Vector2(side * 0.5, 0.12) * r))
		ci.draw_circle(Vector2.ZERO, r * 0.14, Color(HEART, 0.35))
	ci.draw_set_transform_matrix(base)
	for i in 2:
		var k := fmod(t / 2.4 + i * 0.5, 1.0)
		var rise := 1.0 - pow(1.0 - k, 2.0)
		var grow := lerpf(0.6, 1.0, clampf(k / 0.2, 0.0, 1.0)) * (1.0 - smoothstep(0.7, 1.0, k))
		var q := Vector2(0.55, -0.9).lerp(Vector2(0.9, -2.1), rise) * r + Vector2(0.12 * r * sin(TAU * t / 1.2 + i), 0)
		if grow > 0.05:
			heart(ci, q, r * (0.32 if i == 0 else 0.22) * grow, w, r >= FULL_R)


## A heart of size `s` (half its width) centred at `q`: one polygon from the
## classic heart curve, shaded, outlined. No overlapping alpha, so no seams.
static func heart(ci: CanvasItem, q: Vector2, s: float, w: float, shine := true) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * (i + 0.5) / 28.0
		var x := 16.0 * pow(sin(a), 3.0)
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		pts.append(q + Vector2(x, -y - 2.0) * s / 16.0)
	ci.draw_colored_polygon(pts, HEART_SHADE)
	ci.draw_colored_polygon(_shrink(pts, q + Vector2(-0.25, -0.35) * s, 0.84), HEART)
	if shine:
		ci.draw_arc(q + Vector2(-0.5, -0.45) * s, s * 0.28, PI * 1.05, PI * 1.6, 6, HEART_HI, s * 0.14, true)
	_outline(ci, pts, minf(w, s * 0.18))


# --- Witch hat ---------------------------------------------------------------

static func _witch(ci: CanvasItem, base: Transform2D, r: float, t: float, lean: float) -> void:
	ci.draw_set_transform_matrix(base * Transform2D(-0.15, Vector2.ZERO))
	var w := _ink_width(r)
	# Brim: an ellipse, lighter on top.
	var brim := PackedVector2Array()
	for i in 32:
		brim.append(Vector2(0, -0.78) * r + Vector2.from_angle(TAU * i / 32.0) * Vector2(1.02, 0.21) * r)
	ci.draw_colored_polygon(brim, WITCH_SHADE)
	ci.draw_colored_polygon(_shrink(brim, Vector2(-0.2, -0.95) * r, 0.86), WITCH)
	_outline(ci, brim, w)
	# Cone, its tip crooked and swaying.
	var pivot := Vector2(0.1, -1.7) * r
	var sway := 0.06 * sin(TAU * t / 3.0) + lean * 0.6
	var tip := _turn(Vector2(0.62, -2.05) * r, pivot, sway)
	var cone := PackedVector2Array()
	cone.append_array(_bez(Vector2(-0.55, -0.82) * r, Vector2(-0.38, -1.45) * r, Vector2(-0.02, -1.78) * r, 10))
	cone.append_array(_bez(Vector2(-0.02, -1.78) * r, _turn(Vector2(0.25, -2.0) * r, pivot, sway), tip, 6).slice(1))
	cone.append_array(_bez(tip, _turn(Vector2(0.3, -1.82) * r, pivot, sway), Vector2(0.22, -1.62) * r, 6).slice(1))
	cone.append_array(_bez(Vector2(0.22, -1.62) * r, Vector2(0.38, -1.3) * r, Vector2(0.55, -0.82) * r, 8).slice(1))
	ci.draw_colored_polygon(cone, WITCH_SHADE if r >= SILHOUETTE_R else WITCH)
	if r >= SILHOUETTE_R:
		ci.draw_colored_polygon(_shrink(cone, Vector2(-0.2, -1.4) * r, 0.84), WITCH)
	# Moonlight on the left edge: what makes purple read on black.
	ci.draw_polyline(_bez(Vector2(-0.47, -0.86) * r, Vector2(-0.31, -1.42) * r, Vector2(-0.04, -1.7) * r, 8),
			WITCH_RIM, maxf(1.0, r * 0.06), true)
	_outline(ci, cone, w)
	# Band, sagging a little, and a buckle.
	var band := PackedVector2Array()
	band.append_array(_bez(Vector2(-0.53, -0.88) * r, Vector2(0, -0.84) * r, Vector2(0.53, -0.88) * r, 8))
	band.append_array(_bez(Vector2(0.49, -1.02) * r, Vector2(0, -0.98) * r, Vector2(-0.49, -1.02) * r, 8))
	ci.draw_colored_polygon(band, WITCH_BAND)
	if r >= FULL_R:
		var b := Rect2(Vector2(-0.07, -1.03) * r, Vector2(0.24, 0.2) * r)
		ci.draw_polyline(_rounded(b, r * 0.05), BUCKLE, r * 0.05, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Helpers -----------------------------------------------------------------

static func _ink_width(r: float) -> float:
	return 1.0 if r < FULL_R else clampf(r * 0.05, 1.0, 2.5)


static func _outline(ci: CanvasItem, pts: PackedVector2Array, w: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, INK, w, true)


## Quadratic Bezier from a to b with control c, n segments (n + 1 points).
static func _bez(a: Vector2, c: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var s := float(i) / n
		pts.append(a.lerp(c, s).lerp(c.lerp(b, s), s))
	return pts


static func _turn(v: Vector2, pivot: Vector2, angle: float) -> Vector2:
	return pivot + (v - pivot).rotated(angle)


## The polygon scaled by k towards `toward`: drawn over a shadow-coloured
## copy it leaves a shadow crescent on the far (lower right) side.
static func _shrink(pts: PackedVector2Array, toward: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in pts:
		out.append(toward + (v - toward) * k)
	return out


static func _rounded(b: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [b.position + Vector2(b.size.x - rad, rad), b.end - Vector2(rad, rad),
		b.position + Vector2(rad, b.size.y - rad), b.position + Vector2(rad, rad)]
	for i in 4:
		for j in 4:
			pts.append(corners[i] + Vector2.from_angle(-PI * 0.5 + (i + j / 3.0) * PI * 0.5) * rad)
	pts.append(pts[0])
	return pts
