extends Control
## The contact sheet drawn by tools/costume_sheet.gd (a separate script so
## it compiles after the autoloads exist).

const COSTUMES := ["", "hat", "easter", "valentine", "halloween"]
const SIZES := [48.0, 24.0, 11.0]
const MOODS := ["normal", "happy", "wow"]
## Close-up mode: one big Bob per costume, side by side.
var zoom := false
## Growth mode: Bob from dot (1D) through disc (2D) to head and body (3D).
var forms := false
const FORM_STEPS := [1.0, 1.35, 1.6, 1.85, 2.0, 2.4, 3.0]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.BACKGROUND)
	if forms:
		_draw_forms()
		return
	if zoom:
		var cell := size.x / (COSTUMES.size() - 1)
		for i in range(1, COSTUMES.size()):
			UiKit.costume = COSTUMES[i]
			UiKit.draw_bob(self, Vector2(cell * (i - 0.5), size.y * 0.62), cell * 0.28, Vector2.ZERO, Vector2.ZERO,
					"happy", 0.6)
		UiKit.costume = ""
		return
	var row_h := size.y / COSTUMES.size()
	for i in COSTUMES.size():
		UiKit.costume = COSTUMES[i]
		var y := row_h * (i + 0.66)
		draw_string(UiKit.font(), Vector2(12, y - row_h * 0.35), COSTUMES[i] if COSTUMES[i] != "" else "none",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.TEXT_DIM)
		var x := 120.0
		for m in MOODS:
			UiKit.draw_bob(self, Vector2(x, y), SIZES[0], Vector2.ZERO, Vector2.ZERO, m, 0.6)
			x += 150.0
		UiKit.draw_bob(self, Vector2(x - 30.0, y), SIZES[1])
		UiKit.draw_bob(self, Vector2(x + 40.0, y), SIZES[2], Vector2(1, 0), Vector2(0.25, 0))
	UiKit.costume = ""


func _draw_forms() -> void:
	var cell := size.x / FORM_STEPS.size()
	var rows := [[cell * 0.3, "normal", Vector2.ZERO, 0.0], [cell * 0.3, "happy", Vector2(0.25, 0), 0.0],
			[13.0, "normal", Vector2.ZERO, 1.0], [13.0, "normal", Vector2(0.25, 0), 1.0]]
	var y := size.y * 0.3
	for row in rows:
		for i in FORM_STEPS.size():
			var f: float = FORM_STEPS[i]
			var x := cell * (i + 0.5)
			var p := Vector2(x, y)
			draw_line(Vector2(x - cell * 0.45, y), Vector2(x + cell * 0.45, y), Color(Palette.FIELD, 0.2), 2.0)
			UiKit.draw_bob(self, p, row[0], Vector2.RIGHT, row[2], row[1], 0.6, f)
			if row[3] == 0.0:
				draw_string(UiKit.font(), Vector2(x - 24, y + cell * 0.55), "%.2f" % f, HORIZONTAL_ALIGNMENT_LEFT, -1,
						16, Palette.TEXT_DIM)
		y += size.y * 0.24
