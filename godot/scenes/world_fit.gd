class_name WorldFit
extends RefCounted
## Where the world goes in the level view, and, on short landscape phones,
## where Bob's speech bubble goes (Tom, 2026-12-18: "in landscape some
## levels are scaled oddly"). Under the world, the bubble took a fifth of a
## 390 px tall screen and a 24 x 13 m world shrank to 40 % of the width.
## There the bubble rides inside the view and the fit tries two layouts:
##   band     the bubble across the bottom, the world above it (good for
##            long flat worlds: a 1D track)
##   column   the bubble bottom left in a side column, the world to its
##            right at the full height (good for tall-ish worlds)
## and keeps the one that draws the world bigger.

const GAP := 10.0
## Width of the side column (share of the view, clamped in px).
const COLUMN := 0.27
const COLUMN_MIN := 210.0
const COLUMN_MAX := 300.0


## view: the view's size. world: the world's size in metres. band: the
## clock bar's height at the top. bubble_height: the bubble's height for a
## width (its text wraps), or an empty Callable for no bubble in the view.
## reserve: room for the ability button at the bottom right (px).
## Returns {scale, origin, bubble: Rect2 (empty without a bubble)}.
static func fit(view: Vector2, world: Vector2, band: float, margin: float, bubble_height := Callable(),
		reserve := 0.0) -> Dictionary:
	if not bubble_height.is_valid():
		return _place(world, Rect2(Vector2(margin, margin + band), view - Vector2(margin, margin) * 2.0
				- Vector2(0, band)), Rect2())
	# Band: the bubble along the bottom, left of the ability button.
	var bw := view.x - margin * 2.0 - reserve
	var bh: float = bubble_height.call(bw)
	var area_a := Rect2(Vector2(margin, margin + band),
			Vector2(view.x - margin * 2.0, view.y - margin * 2.0 - band - bh - GAP))
	var a := _place(world, area_a, Rect2(margin, view.y - margin - bh, bw, bh))
	# Column: the bubble bottom left, the world right of it.
	var cw := clampf(view.x * COLUMN, COLUMN_MIN, COLUMN_MAX)
	var ch: float = bubble_height.call(cw)
	var area_b := Rect2(Vector2(margin + cw + GAP, margin + band),
			Vector2(view.x - margin * 2.0 - cw - GAP - reserve, view.y - margin * 2.0 - band))
	var b := _place(world, area_b, Rect2(margin, view.y - margin - ch, cw, ch))
	return b if float(b.scale) > float(a.scale) * 1.02 else a


static func _place(world: Vector2, area: Rect2, bubble_rect: Rect2) -> Dictionary:
	var scale := maxf(1.0, minf(area.size.x / world.x, area.size.y / world.y))
	var used := world * scale
	return {"scale": scale, "origin": area.position + (area.size - used) * 0.5, "bubble": bubble_rect}

