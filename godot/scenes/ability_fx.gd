class_name AbilityFx
extends Control
## What the abilities look like when they fire, drawn over the world: the
## alpha particle Bob spits out, a pebble flying off (where there is no
## momentum layer to carry a real one), the rings of a hum, Bob's glow
## and the puff of a warmed zone.

const GOLD := Palette.ACCENT
const WARM := Color("ff8a4c")

var view: WorldView
## Each: {id, t, p (world), dir, rect}
var _shots: Array[Dictionary] = []


func _init(p_view: WorldView) -> void:
	view = p_view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func fire(id: String) -> void:
	var s := view.session
	var shot := {"id": id, "t": 0.0, "p": s.bob.position, "dir": s.aim, "rect": Rect2()}
	if id == "warm" and s.thermo() != null:
		var z := s.thermo().zone_at(s.bob.position)
		if z >= 0:
			shot.rect = s.thermo().zones[z].rect
	_shots.append(shot)
	view.add_ring(view.to_screen(s.bob.position), 60.0, 0.35, GOLD)


func clear() -> void:
	_shots.clear()


func _process(delta: float) -> void:
	for shot in _shots:
		shot.t += delta
	_shots = _shots.filter(func(x: Dictionary) -> bool: return x.t < 1.2)
	queue_redraw()


func _draw() -> void:
	if view == null or view.session == null:
		return
	var s := view.session
	var m := view.px_per_m()
	var light := s.optics()
	if light != null and light.glow_left > 0.0:
		var c := view.to_screen(s.bob.position)
		var a := minf(1.0, light.glow_left / 0.4)
		UiKit.draw_glow(self, c, OpticsModule.GLOW_RADIUS * m * 1.3, Color(GOLD, 0.45 * a))
		draw_arc(c, OpticsModule.GLOW_RADIUS * m, 0, TAU, 48, Color(GOLD, 0.35 * a), 2.0, true)
	if s.active_ability() in ["alpha", "pebble"] and s.ability_uses_left != 0 \
			and s.state == LevelSession.State.PLAYING:
		_draw_aim(view.to_screen(s.bob.position), Vector2(s.aim.x, -s.aim.y), m)
	for shot in _shots:
		var t: float = shot.t
		var p := view.to_screen(shot.p)
		var d: Vector2 = shot.dir
		var screen_d := Vector2(d.x, -d.y)
		match str(shot.id):
			"alpha":
				# Two protons and two neutrons, flying off backwards.
				var q := p - screen_d * t * 9.0 * m
				var fade := 1.0 - t / 1.2
				for k in 4:
					var off := Vector2((k % 2) - 0.5, (k / 2) - 0.5) * 7.0
					draw_circle(q + off, 4.5, Color(Palette.HAZARD if k % 2 == 0 else Palette.TEXT_DIM, fade))
			"pebble":
				if s.momentum() == null:
					var q := p + screen_d * t * MomentumModule.THROW_SPEED * m
					draw_circle(q, 4.0, Color(Palette.TEXT_DIM, 1.0 - t / 1.2))
			"hum":
				for k in 3:
					var u := clampf((t - k * 0.15) / 0.8, 0.0, 1.0)
					if u > 0.0 and u < 1.0:
						draw_arc(p, AbilityPower.HUM_RADIUS * m * u, 0, TAU, 56, Color(GOLD, 0.8 * (1.0 - u)), 3.0, true)
			"warm":
				var r: Rect2 = shot.rect
				if r.has_area():
					var sr := view.rect_to_screen(r)
					draw_rect(sr, Color(WARM, 0.35 * (1.0 - t / 1.2)))
					for k in 6:
						var x := sr.position.x + sr.size.x * (k + 0.5) / 6.0
						var y := sr.end.y - sr.size.y * fmod(t * 0.9 + k * 0.17, 1.0)
						draw_circle(Vector2(x, y), 3.0, Color(WARM, 0.8 * (1.0 - t / 1.2)))


## Where a kick or a throw would go: a dotted gold arrow from Bob along
## the last stick direction.
func _draw_aim(p: Vector2, d: Vector2, m: float) -> void:
	for k in range(2, 7):
		draw_circle(p + d * m * 0.45 * k, 2.2, Color(GOLD, 0.9 - k * 0.1))
	var tip := p + d * m * 3.3
	var side := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([tip + d * 9.0, tip + side * 6.0, tip - side * 6.0]), Color(GOLD, 0.7))
