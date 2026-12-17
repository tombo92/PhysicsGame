extends RefCounted
## Turns Bob's costumes (scenes/costumes.gd) into the SVG the web loading
## screen shows (tools/web_shell.html), so the page before the engine has
## the very same hats as the menu and the levels. Costumes.draw only calls
## CanvasItem's draw_* methods; this "pen" has the same methods and writes
## SVG instead of pixels.
##
## Regenerate the block in the shell after changing a costume:
##   godot --headless --path godot -s tools/costume_svg_write.gd
## tests/test_web_shell.gd fails while the shell is out of date.
##
## The SVG uses Bob's radius as its unit (viewBox -1 -1 2 2). Costumes are
## drawn at R px, the loading screen's size (r 16-26), so the full-detail
## level is used, with no sway and no lean (the page adds its own sway).

const R := 24.0
## Animation clock for the pose (the hearts' place on their way up).
const POSE_T := 0.8
const KINDS := ["hat", "easter", "valentine", "halloween"]
## The loading screen's <g class="dress"> sets these for every costume.
const INK := "1a1d2b"
const DRESS := '<g class="dress" stroke="#1a1d2b" stroke-width="0" stroke-linecap="round" stroke-linejoin="round">'
const BEGIN := "<!--costumes:begin (tools/costume_svg.gd)-->"
const END := "<!--costumes:end-->"

var _xf := Transform2D.IDENTITY
var _out := PackedStringArray()
## Filled polygons so far (in SVG units), to spot the shading copy (the
## same polygon scaled towards a point) and the ink outline (the same
## polygon again): those become <use> of the first one.
var _polys: Array[PackedVector2Array] = []
var _poly_at: Array[int] = []
var _id := ""


## The whole block between BEGIN and END: one hidden <g> per costume.
static func markup() -> String:
	var kit: GDScript = load("res://scenes/ui_kit.gd")
	var clock: float = kit.get("anim_clock")
	kit.set("anim_clock", POSE_T)
	var parts := PackedStringArray([BEGIN])
	for kind in KINDS:
		var pen: RefCounted = load("res://tools/costume_svg.gd").new()
		pen._id = "c%d_" % KINDS.find(kind)
		Costumes.draw(pen, Vector2.ZERO, R, kind, Transform2D.IDENTITY, Vector2.ZERO)
		parts.append('<g class="%s" display="none">%s</g>' % [kind, "".join(pen._out)])
	parts.append(END)
	kit.set("anim_clock", clock)
	return "".join(parts)


## `html` with its costume block replaced by a fresh one.
static func patch(html: String) -> String:
	var a := html.find(BEGIN)
	var b := html.find(END)
	if a < 0 or b < a:
		return html
	return html.substr(0, a) + markup() + html.substr(b + END.length())


# --- CanvasItem's drawing calls -------------------------------------------

func draw_set_transform_matrix(m: Transform2D) -> void:
	_xf = m


func draw_set_transform(pos: Vector2, rot := 0.0, scl := Vector2.ONE) -> void:
	_xf = Transform2D(rot, scl, 0.0, pos)


func draw_colored_polygon(pts: PackedVector2Array, col: Color, _uvs := PackedVector2Array(),
		_tex: Texture2D = null) -> void:
	var v := _svg(pts)
	for i in _polys.size():
		var m := _scaled_copy(_polys[i], v)
		if m.size() == 3:
			_out.append('<use href="#%s"%s transform="matrix(%s 0 0 %s %s %s)"/>' % [_ref(i), _fill(col),
				_num(m[0]), _num(m[0]), _num(m[1]), _num(m[2])])
			return
	_polys.append(v)
	_poly_at.append(_out.size())
	_out.append('<path d="%sz"%s/>' % [_d(v), _fill(col)])


func draw_polyline(pts: PackedVector2Array, col: Color, width := -1.0, _aa := false) -> void:
	var v := _svg(pts)
	if v.size() > 3 and v[0].is_equal_approx(v[-1]):
		var ring := v.slice(0, v.size() - 1)
		for i in _polys.size():
			if _polys[i] == ring:
				_out.append('<use href="#%s" fill="none"%s/>' % [_ref(i), _stroke(col, width)])
				return
	_out.append('<path d="%s" fill="none"%s/>' % [_d(v), _stroke(col, width)])


## Give polygon i an id (once): its fill moves to a wrapping <g>, so a <use>
## of it can set its own fill.
func _ref(i: int) -> String:
	var name := "%s%d" % [_id, i]
	var at := _poly_at[i]
	if not _out[at].begins_with("<g"):
		var p := _out[at]
		var f := p.find(" fill=")
		_out[at] = "<g%s><path id=\"%s\"%s/></g>" % [p.substr(f, p.length() - 2 - f), name, p.substr(5, f - 5)]
	return name


## [k, tx, ty] when b = k * a + t for every point (a shading copy), else [].
static func _scaled_copy(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	if a.size() != b.size() or a.size() < 3 or a[0].is_equal_approx(a[1]):
		return []
	var far := 0
	for i in a.size():
		if a[i].distance_to(a[0]) > a[far].distance_to(a[0]):
			far = i
	var k := (b[far] - b[0]).length() / (a[far] - a[0]).length()
	var t := b[0] - a[0] * k
	for i in a.size():
		if (a[i] * k + t).distance_to(b[i]) > 0.02:
			return []
	return [snappedf(k, 0.001), t.x, t.y]


func draw_circle(c: Vector2, rad: float, col: Color, filled := true, width := -1.0, _aa := false) -> void:
	var sc := _xf.get_scale()
	if filled and is_equal_approx(sc.x, sc.y) and is_zero_approx(_xf.get_skew()):
		var p := _xf * c / R
		_out.append('<circle cx="%s" cy="%s" r="%s"%s/>' % [_num(p.x), _num(p.y), _num(rad * sc.x / R), _fill(col)])
		return
	var pts := _ring(c, rad, 0.0, TAU, 24)
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, width)


func draw_arc(c: Vector2, rad: float, a0: float, a1: float, n: int, col: Color, width := -1.0,
		_aa := false) -> void:
	draw_polyline(_ring(c, rad, a0, a1, n, true), col, width)


# --- Helpers ---------------------------------------------------------------

static func _ring(c: Vector2, rad: float, a0: float, a1: float, n: int, ends := false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + (1 if ends else 0):
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * rad)
	return pts


## Points in SVG units: Bob's radius is 1, 2 decimals.
func _svg(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append((_xf * p / R).snapped(Vector2(0.01, 0.01)))
	return out


## Path data in Bob-radius units: an absolute move, then relative steps
## between the rounded points (so rounding never drifts), 2 decimals.
static func _d(pts: PackedVector2Array) -> String:
	var nums := PackedStringArray()
	var prev := Vector2.ZERO
	for i in pts.size():
		var v: Vector2 = pts[i]
		var step := v if i == 0 else v - prev
		if i > 0 and step.is_zero_approx():
			continue
		nums.append(_num(step.x))
		nums.append(_num(step.y))
		prev = v
	return "M" + _join(nums.slice(0, 2)) + ("l" + _join(nums.slice(2)) if nums.size() > 2 else "")


## Numbers with as few separators as SVG allows: none before a minus sign,
## none before ".5" when the previous number already has a point.
static func _join(nums: PackedStringArray) -> String:
	var s := ""
	for i in nums.size():
		var n := nums[i]
		if i > 0 and not n.begins_with("-") and not (n.begins_with(".") and nums[i - 1].contains(".")):
			s += " "
		s += n
	return s


static func _num(x: float) -> String:
	var s := ("%.2f" % absf(x)).rstrip("0").rstrip(".")
	if s.begins_with("0."):
		s = s.substr(1)
	if s == "0" or s == "":
		return "0"
	return ("-" if x < 0.0 else "") + s


static func _fill(col: Color) -> String:
	return ' fill="#%s"%s' % [col.to_html(false), _alpha("fill-opacity", col.a)]


func _stroke(col: Color, width: float) -> String:
	var w := maxf(width, 1.0) * _xf.get_scale().x / R
	var ink := "" if col.to_html(false) == INK else ' stroke="#%s"' % col.to_html(false)
	return '%s stroke-width="%s"%s' % [ink, _num(w) if w >= 0.005 else ".01", _alpha("stroke-opacity", col.a)]


static func _alpha(attr: String, a: float) -> String:
	return "" if a >= 0.995 else ' %s="%s"' % [attr, _num(a)]
