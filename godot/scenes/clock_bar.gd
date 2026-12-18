class_name ClockBar
extends Control
## The level's clock, drawn along the top of the world (Tom, 2026-12-17: a
## time goal must be visible). Time is only a bonus (LevelData.par_time):
## the bar drains towards the par; while there is time left a star waits at
## its end, beating it keeps the star, running past it greys the star out
## (nothing is lost, the level just goes on). Pure view of the session.

const HEIGHT := 26.0
## Height WorldView keeps free at the top for the bar (and the labels and
## flags drawn just above the world's top edge).
const BAND := 8.0 + HEIGHT + 14.0
const LOW_SECONDS := 5.0

var session: LevelSession
var _warned := -1


func _init(p_session: LevelSession) -> void:
	session = p_session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_left = 10.0
	offset_right = -10.0
	offset_top = 8.0
	offset_bottom = 8.0 + HEIGHT


## Whole seconds left for the star (rounded up), or -1 once it is gone.
func seconds_left() -> int:
	var left := session.level.par_time - session.par_clock()
	return int(ceilf(left)) if left > 0.0 else -1


func _process(_delta: float) -> void:
	visible = session.level.par_time > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var par := session.level.par_time
	if par <= 0.0:
		return
	var left := par - session.par_clock()
	var frac := clampf(left / par, 0.0, 1.0)
	var alive := left > 0.0
	var won := session.state == LevelSession.State.WON
	var col := Palette.GOAL
	if alive and left <= LOW_SECONDS:
		col = Palette.ACCENT if left > LOW_SECONDS * 0.4 else Palette.HAZARD
	if not alive:
		col = Palette.TEXT_FAINT
	var bar := Rect2(Vector2(30.0, size.y * 0.5 - 4.0), Vector2(size.x - 30.0, 8.0))
	draw_rect(bar, Color(1, 1, 1, 0.08))
	var fill := Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y))
	if frac > 0.0:
		draw_rect(fill, Color(col, 0.85))
		UiKit.draw_glow(self, Vector2(fill.end.x, bar.get_center().y), 10.0, Color(col, 0.35))
	_draw_star(Vector2(14.0, size.y * 0.5), 10.0, col if alive or won else Palette.TEXT_FAINT, alive or won)
	var text := "%d s" % maxi(0, ceili(left)) if alive else "no star"
	draw_string(UiKit.font(600), Vector2(bar.end.x - 60.0, bar.position.y - 1.0), text, HORIZONTAL_ALIGNMENT_RIGHT,
		60.0, UiKit.SIZE_SMALL, Color(col, 0.9))


func _draw_star(c: Vector2, r: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, 2.0, true)
