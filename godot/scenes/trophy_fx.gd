class_name TrophyFx
extends Control
## Drawn over the world: the "Trophy!" toast with a burst of confetti, and
## the little surprise moments (TrophyWatcher.moments) next to Bob:
## zzz (dozed off), look_down (braked in mid-air: a cartoon "!" and a
## glance at the drop), park (a "P" sign), swirl (the curl turns round),
## skid (a puff of dust).

const TOAST_SECONDS := 2.8
const MOMENT_SECONDS := 1.6

var view: WorldView
## Decides the trophies; the level screen passes it the events.
var watcher: TrophyWatcher
var _toasts: Array[String] = []
var _toast_t := 0.0
var _moments: Array[Dictionary] = []
var _confetti: Array[Dictionary] = []
var _clock := 0.0


func _init(p_view: WorldView) -> void:
	view = p_view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Show what the watcher found (new trophies and moments), save them and
## tell the arcade.
func feed(ids: PackedStringArray) -> void:
	for kind in watcher.moments:
		moment(kind)
	watcher.moments.clear()
	if ids.is_empty():
		if watcher.session.state == LevelSession.State.LOST:
			GameProgress.save_progress()  # the streak and the bump counters
		return
	for id in ids:
		trophy(id)
	GameProgress.save_progress()
	ArcadeScore.submit(Trophies.score(GameProgress.model))


func trophy(id: String) -> void:
	_toasts.append(id)
	if _toasts.size() == 1:
		_toast_t = 0.0
		_burst()
	Sfx.play("chime", 1.5)
	Sfx.haptic(25)


func moment(kind: String) -> void:
	_moments.append({"kind": kind, "t": 0.0, "at": view.session.bob.position})


func _burst() -> void:
	var from := Vector2(size.x * 0.5, 30.0)
	for i in 36:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		_confetti.append({"p": from, "v": Vector2.from_angle(a) * randf_range(160, 420) * Vector2(1.2, -0.6),
			"c": [Palette.ACCENT, Palette.GOAL, Palette.VELOCITY, Color("ff7ab6")][i % 4], "t": 0.0,
			"r": randf() * TAU})


func _process(delta: float) -> void:
	_clock += delta
	if not _toasts.is_empty():
		_toast_t += delta
		if _toast_t >= TOAST_SECONDS:
			_toasts.pop_front()
			_toast_t = 0.0
			if not _toasts.is_empty():
				_burst()
	for m in _moments:
		m.t += delta
	_moments = _moments.filter(func(m: Dictionary) -> bool: return m.t < MOMENT_SECONDS)
	for c in _confetti:
		c.t += delta
		c.v.y += 520.0 * delta
		c.p += c.v * delta
		c.r += delta * 6.0
	_confetti = _confetti.filter(func(c: Dictionary) -> bool: return c.t < 2.2)
	if not _toasts.is_empty() or not _moments.is_empty() or not _confetti.is_empty():
		queue_redraw()


func _draw() -> void:
	for c in _confetti:
		var d := Vector2.from_angle(c.r) * 5.0
		draw_line(c.p - d, c.p + d, Color(c.c, 1.0 - c.t / 2.2), 4.0)
	for m in _moments:
		_draw_moment(m)
	if not _toasts.is_empty():
		_draw_toast(_toasts[0], _toast_t)


func _draw_toast(id: String, t: float) -> void:
	var tr: Dictionary = Trophies.ALL[id]
	var col: Color = Trophies.TIER_COLOR[str(tr.tier)]
	var slide := clampf(t / 0.25, 0.0, 1.0) * clampf((TOAST_SECONDS - t) / 0.3, 0.0, 1.0)
	var font := UiKit.font(600)
	var text := "Trophy: " + str(tr.name)
	var fs := UiKit.SIZE_BODY
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 76.0
	var r := Rect2(Vector2((size.x - w) * 0.5, -60.0 + 74.0 * ease(slide, -2.0)), Vector2(w, 50))
	draw_style_box(UiKit.box(Color(Palette.PANEL, 0.95), 25, col, 2, 0), r)
	IconButton.draw_icon(self, "trophy", r.position + Vector2(30, 25), 10.0, col, 3.5)
	draw_string(font, r.position + Vector2(52, 33), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.TEXT)


func _draw_moment(m: Dictionary) -> void:
	var k: float = m.t / MOMENT_SECONDS
	var fade := 1.0 - k * k
	var p := view.to_screen(view.session.bob.position)
	var r := maxf(10.0, view.px_per_m() * 0.35)
	var font := UiKit.font(700)
	match str(m.kind):
		"zzz":
			for i in 3:
				var u := fmod(k * 1.5 + i * 0.33, 1.0)
				var q := p + Vector2(r * (1.0 + u * 1.6), -r * (1.2 + u * 2.4))
				draw_string(font, q, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 + u * 12), Color(Palette.TEXT, (1.0 - u)
						* fade))
		"look_down":
			var hop := sin(minf(k * 4.0, 1.0) * PI) * r * 0.5
			draw_string(font, p + Vector2(r * 0.8, -r * 1.6 - hop), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 44,
					Color(Palette.ACCENT, fade))
			for i in 3:
				var y := r * (1.6 + i * 0.7) + fmod(_clock * 60.0, r * 0.7)
				draw_line(p + Vector2(-r * 0.3, y), p + Vector2(r * 0.3, y), Color(Palette.TEXT_DIM, 0.5 * fade), 2.0)
		"park":
			var q := p + Vector2(r * 1.8, -r * 2.0)
			draw_rect(Rect2(q - Vector2(14, 14), Vector2(28, 28)), Color(Color("3d7bff"), fade))
			draw_string(font, q + Vector2(-8, 9), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, fade))
			draw_line(q + Vector2(0, 14), q + Vector2(0, 40), Color(Palette.TEXT_DIM, fade), 3.0)
		"swirl":
			for i in 2:
				var a0 := -k * TAU * 1.5 + i * PI
				draw_arc(p, r * (1.6 + i * 0.5), a0, a0 + PI * 0.8, 16, Color(Color("b79cff"), fade), 3.0, true)
		"skid":
			var back := -view.session.bob.velocity.normalized() if view.session.bob.velocity.length() > 0.1 \
					else Vector2(-1, 0)
			for i in 5:
				var q := p + Vector2(back.x, -back.y) * r * (1.0 + k * 2.0) + Vector2(0, (i - 2) * r * 0.35)
				draw_circle(q, (3.0 + i % 2 * 2.0) * (1.0 + k), Color(Palette.TEXT_DIM, 0.6 * fade))
