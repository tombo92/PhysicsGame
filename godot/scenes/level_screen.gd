class_name LevelScreen
extends Control
## One level: world view, HUD, Bob's speech bubble and the result card.
## Owns a LevelSession and feeds it the abstracted push each frame.
##
## Touch first: drag anywhere that is not a button to push Bob; every
## button is at least thumb-sized; the layout works in portrait and
## landscape.

signal finished(next: bool)

const FAIL_RESET_DELAY := 1.3
const HINT_AFTER_FAILS := 2
const RESULT_DELAY := 0.7
## Juice warnings: the tank turns red below LOW, ticks at LOW and LOWER.
const JUICE_LOW := 0.25
const JUICE_LOWER := 0.10
## Pushing on an empty tank answers with a dull bonk, at most this often.
const EMPTY_NUDGE_EVERY := 0.5
## Empty tank, Bob not moving and nothing pulling him for this long:
## offer a one-tap retry.
const STRANDED_AFTER := 1.2
const STRANDED_SPEED := 0.05
## Empty for this long and still not won (bouncing or circling forever):
## offer the retry as well.
const EMPTY_OFFER_AFTER := 6.0

var level: LevelData
var has_next := false
var number := 0
var session: LevelSession

var _view: WorldView
var _title: Label
var _fuel_box: Control
var _fuel_bar: ProgressBar
var _fuel_fill: StyleBoxFlat
var _fuel_label: Label
var _brief_lines: Control
var _brief_split: BoxContainer
var _v_chip: Label
var _a_chip: Label
var _speech: Label
var _speech_more: Control
var _bubble: PanelContainer
var _top: HBoxContainer
var _stats: HBoxContainer
var _restart_button: Control
var _ability_button: IconButton
var _fx: TrophyFx
var _root: VBoxContainer
var _rotate_tip: Label
var _hint: Control
var _overlay: Control
var _card: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_next: Button
var _overlay_menu: Button
var _overlay_star: Control
var _card_form := UiKit.FORM_DISC  # the form Bob shows on the result card: the one he has now
var _overlay_col: VBoxContainer
var _overlay_buttons: HBoxContainer

var _lines := PackedStringArray()
var _line_index := 0
var _fails := 0
var _fail_timer := 0.0
var _result_timer := -1.0
var _resolved := false
var _clock := 0.0
var _had_fuel := true
## The level waits behind its briefing card until the player taps "Let's go",
## and again whenever they reopen it with the "?" button.
var paused := false
var briefing_open := false
var _brief_tween: Tween
var _briefing: Control
var _brief_card: PanelContainer
var _brief_go: Button
var _help_button: Control
var _juice_warned := 0  # 0 none, 1 low, 2 lower
var _was_pushing := false
var _empty_nudge := 0.0
var _still_for := 0.0
var _empty_for := 0.0
var _stranded: Button
var _fuel_shake := 0.0
var _knob_clock := 0.0
## The time limit ticks for its last few seconds.


func setup(p_level: LevelData, p_has_next: bool, p_index := 0) -> void:
	level = p_level
	has_next = p_has_next
	number = p_index + 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	EnginePrefetch.maybe_start(level.id)
	session = LevelSession.new(level)
	_card_form = level.dimensions
	var replay := GameProgress.model.is_completed(level.id)
	session.abilities = Abilities.for_play(level, GameProgress.model.physics_known, replay)
	_build_ui()
	_view.add_child(ClockBar.new(session))
	_fx = TrophyFx.new(_view)
	_fx.watcher = TrophyWatcher.new(GameProgress.model, session, replay)
	_view.add_child(_fx)
	_view.set_session(session)
	_view.bonked.connect(func(strength: float):
		Sfx.play("bonk", lerpf(1.2, 0.8, strength))
		Sfx.haptic(int(8 + 14 * strength)))
	_view.hopped.connect(func():
		Sfx.play("whoosh", 1.3)
		Sfx.haptic(12))
	_view.looped.connect(func():
		_fx.feed(_fx.watcher.looped())
		Sfx.play("whoosh", 0.8)
		Sfx.haptic(20))
	_view.ticked.connect(_on_ticked)
	_view.seated.connect(func():
		Sfx.play("blip", 1.25)
		Sfx.haptic(10))
	_view.aimed.connect(func(): Sfx.play("tick", 1.35))
	_view.mirror_turned.connect(func():
		Sfx.play("tick", 0.75)
		Sfx.haptic(14))
	_view.lamp_woke.connect(func(i: int):
		Sfx.play("chime", [1.0, 1.26, 1.5, 2.0][i % 4])
		Sfx.haptic(20))
	_view.momentum_event.connect(_on_momentum)
	_view.thermo_event.connect(_on_thermo)
	_view.em_event.connect(_on_em)
	_view.nuclear_event.connect(_on_nuclear)
	_view.boinged.connect(func(strength: float):
		Sfx.play("boing", lerpf(0.9, 1.15, strength))
		Sfx.haptic(int(10 + 10 * strength)))
	# The story lines live on the briefing card; the bubble keeps the goal
	# in view during play and later carries the fail lines and hints.
	_lines = PackedStringArray([goal_line()])
	_show_line(0)
	resized.connect(_relayout)
	_relayout()
	open_briefing(true)


func _process(delta: float) -> void:
	_clock += delta
	if paused:
		Sfx.stop_push()
	elif session.state == LevelSession.State.PLAYING:
		session.set_push(BobInput.get_push())
		session.advance(delta)
		_play_running_sounds()
		_watch_juice(delta)
		_fx.feed(_fx.watcher.tick())
		if session.state == LevelSession.State.WON:
			_on_won()
		elif session.state == LevelSession.State.LOST:
			_on_lost()
	elif session.state == LevelSession.State.LOST:
		_fail_timer -= delta
		if _fail_timer <= 0.0:
			_restart()
	if _result_timer > 0.0:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_show_result()
	_update_hud()
	_hint.queue_redraw()
	_speech_more.queue_redraw()
	if _briefing.visible:
		for c in _briefing.get_meta("faces"):
			c.queue_redraw()
		# The top bar stays usable above the card: back, ? and restart.
		_briefing.offset_top = _top.get_global_rect().end.y + 6.0 - global_position.y


func _gui_input(event: InputEvent) -> void:
	if paused:
		return
	if BobInput.handle_pointer(event):
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if briefing_open:
		if event.is_action_pressed("confirm") or event.is_action_pressed("ui_accept"):
			close_briefing()
		elif event.is_action_pressed("back_to_menu"):
			finished.emit(false)
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ability") and session.active_ability() != "":
		_use_ability()
	elif event.is_action_pressed("reset_level"):
		_restart()
	elif event.is_action_pressed("back_to_menu"):
		finished.emit(false)
	elif event.is_action_pressed("confirm") and _overlay.visible and has_next:
		finished.emit(true)
	else:
		return
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	BobInput.release_pointer()
	Sfx.stop_push()


## Sounds that follow the level as it runs: the push hiss, the juice
## running dry, and a tick for the last seconds on the clock.
func _play_running_sounds() -> void:
	if session.state != LevelSession.State.PLAYING:
		Sfx.stop_push()
		return
	Sfx.set_push(0.0 if session.throws_pebbles() else session.current_push().length())
	var has_fuel := session.fuel_left > 0.0
	if _had_fuel and not has_fuel:
		_on_out_of_juice()
	_had_fuel = has_fuel


func goal_line() -> String:
	return "Goal: %s." % ", ".join(level.objectives)


# ── Briefing card ──────────────────────────────────────────────────────

## Show the briefing and hold the level until the player taps "Let's go".
## `first`: entering the level (short version if it is already solved);
## otherwise the player reopened it with the "?" button.
func open_briefing(first := false) -> void:
	if not first and (_resolved or session.state != LevelSession.State.PLAYING):
		return  # the result card is on its way; it has its own buttons
	paused = true
	briefing_open = true
	BobInput.release_pointer()
	Sfx.stop_push()
	var short := first and GameProgress.model.is_completed(level.id)
	_brief_lines.visible = not short
	if _brief_tween != null:
		_brief_tween.kill()
	_briefing.visible = true
	_briefing.mouse_filter = Control.MOUSE_FILTER_STOP
	_briefing.modulate.a = 0.0
	_brief_card.scale = Vector2(0.92, 0.92)
	_brief_card.pivot_offset = _brief_card.size * 0.5
	var tw := create_tween().set_parallel(true)
	_brief_tween = tw
	tw.tween_property(_briefing, "modulate:a", 1.0, 0.2)
	tw.tween_property(_brief_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	UiKit.focus_if_keyboard(_brief_go)


func close_briefing() -> void:
	if not briefing_open:
		return
	briefing_open = false
	paused = false
	Sfx.play("rise")
	if _brief_tween != null:
		_brief_tween.kill()
	# Playable at once: the fade is only cosmetic and lets touches through.
	_briefing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brief_go.release_focus()
	_brief_tween = create_tween()
	_brief_tween.tween_property(_briefing, "modulate:a", 0.0, 0.15)
	_brief_tween.tween_callback(func(): _briefing.visible = false)


# ── Juice ──────────────────────────────────────────────────────────────

## Warnings while the tank drains, a nudge for pushing an empty tank, and
## the retry offer once Bob is stuck for good.
func _watch_juice(delta: float) -> void:
	if not level.has_limited_fuel():
		return
	var f := session.fuel_fraction()
	if f > 0.0:
		var stage := 2 if f <= JUICE_LOWER else (1 if f <= JUICE_LOW else 0)
		if stage > _juice_warned:
			Sfx.play("tick", 0.8 if stage == 1 else 0.65)
			Sfx.haptic(12)
		_juice_warned = maxi(_juice_warned, stage)
	_view.juice_low = f <= JUICE_LOW
	# Trying to push with an empty tank: answer every attempt at once.
	var wants := BobInput.get_push() != Vector2.ZERO
	_empty_nudge -= delta
	if f <= 0.0 and wants and (not _was_pushing or _empty_nudge <= 0.0):
		# Every new press flashes at once; sound and buzz at most twice a second.
		_view.flash_empty()
		_fuel_shake = 0.3
		if _empty_nudge <= 0.0:
			Sfx.play("bonk", 0.6)
			Sfx.haptic(15)
			_empty_nudge = EMPTY_NUDGE_EVERY
	_was_pushing = wants
	# Stranded: no juice, not moving, nothing pulling.
	var bob := session.bob
	var still := bob.velocity.length() < STRANDED_SPEED and bob.acceleration.length() < STRANDED_SPEED
	if f <= 0.0 and not session.in_lamp() and still:
		_still_for += delta
	else:
		_still_for = 0.0
	_empty_for = _empty_for + delta if f <= 0.0 else 0.0
	if not _stranded.visible and (_still_for >= STRANDED_AFTER or _empty_for >= EMPTY_OFFER_AFTER):
		_show_stranded(_still_for >= STRANDED_AFTER)


func _on_out_of_juice() -> void:
	Sfx.play("sputter")
	Sfx.haptic(30)
	_fuel_shake = 0.3
	_view.out_of_juice = true
	_view.sputter()
	_empty_nudge = EMPTY_NUDGE_EVERY


func is_stranded() -> bool:
	return _stranded.visible


func _show_stranded(stuck := true) -> void:
	_stranded.visible = true
	_stranded.modulate.a = 0.0
	create_tween().tween_property(_stranded, "modulate:a", 1.0, 0.25)
	Sfx.play("blip", 0.8)
	var what := "pebbles" if session.throws_pebbles() else "juice"
	_speech.text = "Bob is out of %s and going nowhere. Tap Retry." % what if stuck \
		else "Bob is out of %s. If this is going nowhere, tap Retry." % what
	_speech_more.visible = false
	_pop_bubble()


## Chapter 8: pool-ball clacks pitched by mass (heavy = low), a soft
## thud when Bob gets stuck, a flick per pebble, a clunk for a plate.
func _on_momentum(kind: String, value: float) -> void:
	match kind:
		"clack":
			Sfx.play("clack", clampf(1.25 / sqrt(maxf(value, 0.1)), 0.5, 1.6))
			Sfx.haptic(int(10 + 4 * value))
		"stick":
			Sfx.play("squelch")
			Sfx.haptic(25)
		"throw":
			Sfx.play("toss", randf_range(0.95, 1.1))
			Sfx.haptic(8)
		"press":
			Sfx.play("clunk")
			Sfx.haptic(30)


## Chapter 9: the stove knob clicks (higher while heating, lower while
## cooling), ice melts with a fizz.
func _on_thermo(kind: String, value: float) -> void:
	match kind:
		"knob":
			_knob_clock += get_process_delta_time()
			if _knob_clock >= 0.12:
				_knob_clock = 0.0
				Sfx.play("tick", 1.3 if value > 0.0 else 0.8)
		"melt":
			Sfx.play("fizz")
			Sfx.haptic(30)


## Chapters 5-6: a zap when Bob's charge changes, a hum when a wire loop
## lights up, a clunk when its door opens.
func _on_em(kind: String, value: float) -> void:
	match kind:
		"charge":
			Sfx.play("zap", 1.2 if value > 0.0 else (0.85 if value < 0.0 else 0.6))
			Sfx.haptic(15)
		"coil":
			Sfx.play("hum")
			Sfx.haptic(30)
		"door":
			Sfx.play("clunk")


## Chapter 7: the Geiger counter clicks for every nucleus that goes (a few
## per frame at most), a lump giving way rumbles.
func _on_nuclear(kind: String, _value: float) -> void:
	match kind:
		"click":
			Sfx.play("geiger", randf_range(0.9, 1.2))
		"crumble":
			Sfx.play("rumble")
			Sfx.haptic(40)


## The clock pendulum ticks low, Bob's own swing ticks high: when they
## line up the player hears the beat (chapter 5).
func _on_ticked(clock: bool) -> void:
	Sfx.play("tick", 0.62 if clock else 0.95)


## The ability button: fire, with a puff and a sound; a dull tick if it
## did nothing (no speed to brake, no charge to flip).
func _use_ability() -> void:
	if paused or briefing_open or session.state != LevelSession.State.PLAYING:
		return
	if session.use_ability():
		Sfx.play("zap" if session.active_ability() == "flip" else "clunk", 1.3)
		Sfx.haptic(25)
		_view.add_ring(_view.to_screen(session.bob.position), 60.0, 0.35, Palette.ACCENT)
		_fx.feed(_fx.watcher.ability_used(session.active_ability()))
		if _ability_button != null:
			_ability_button.pips = session.ability_uses_left
	else:
		Sfx.play("tick", 0.7)
		if _ability_button != null:
			# Nothing to do (no speed, no charge, none left): a little "no" shake.
			var tw := _ability_button.create_tween()
			var x := _ability_button.position.x
			for k in 4:
				tw.tween_property(_ability_button, "position:x", x + (6.0 if k % 2 == 0 else -6.0), 0.035)
			tw.tween_property(_ability_button, "position:x", x, 0.035)


## The settings card; the level waits behind it.
func _open_settings() -> void:
	var was := paused
	paused = true
	BobInput.release_pointer()
	SettingsPanel.open(self).closed.connect(func(): paused = was or briefing_open)


func _restart() -> void:
	_fx.watcher.restart()
	session.reset()
	if _ability_button != null:
		_ability_button.pips = session.ability_uses_left
	_had_fuel = true
	_juice_warned = 0
	_still_for = 0.0
	_empty_for = 0.0
	_stranded.visible = false
	_view.out_of_juice = false
	_view.clear_trail()
	_overlay.visible = false
	_resolved = false
	_result_timer = -1.0


func _on_won() -> void:
	if _resolved:
		return
	_resolved = true
	BobInput.release_pointer()
	_view.celebrate()
	Sfx.stop_push()
	Sfx.play("win")
	Sfx.haptic(40)
	Music.duck(1.4)
	_fx.feed(_fx.watcher.won())
	var result: Dictionary = GameProgress.complete(level, session.beat_par())
	ArcadeScore.submit(Trophies.score(GameProgress.model))
	var body := PackedStringArray([level.line("win", "Bob made it. Bob is as surprised as you are.")])
	if not result.new_physics.is_empty():
		body.append("New idea: %s." % ", ".join(_pretty(result.new_physics)))
	if level.par_time > 0.0:
		if session.beat_par():
			body.append("Clock star! %s s, under %s s.%s" % [_num(snappedf(session.elapsed, 0.1)), _num(level.par_time),
					"" if result.new_clock_star else " (Already yours.)"])
		else:
			body.append("Done in %s s. Under %s s earns the clock star, if Bob feels like it." % [
					_num(snappedf(session.elapsed, 0.1)), _num(level.par_time)])
	var evolved: Dictionary = result.evolved_to
	_card_form = maxf(level.dimensions, BobForms.form_value(str(evolved.get("id", "point_bob"))))
	if not evolved.is_empty():
		body.append("Bob evolved into %s! %s" % [evolved.get("name", "?"), evolved.get("blurb", "")])
	_overlay_title.text = "Bob evolved!" if not evolved.is_empty() else "Bob made it!"
	_overlay_body.text = "\n\n".join(body)
	_overlay_next.visible = has_next
	_overlay_menu.theme_type_variation = "" if has_next else "PrimaryButton"
	_result_timer = RESULT_DELAY


func _show_result() -> void:
	_overlay.visible = true
	_overlay.modulate.a = 0.0
	_card.scale = Vector2(0.85, 0.85)
	_card.pivot_offset = _card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_overlay, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _overlay_title.text == "Bob evolved!":
		Sfx.play("sparkle")
		Music.duck(1.0)
	UiKit.focus_if_keyboard(_overlay_next if has_next else _overlay_menu)


func _on_lost() -> void:
	_fx.feed(_fx.watcher.lost())
	_fails += 1
	_fail_timer = FAIL_RESET_DELAY
	BobInput.release_pointer()
	Sfx.stop_push()
	if session.fail_reason == "hazard":
		_view.pop()
		Sfx.play("fail")
		Sfx.haptic(70)
	else:
		_view.mood = "sleep"
		_view.shake(5.0)
		Sfx.play("fail", 0.7)
	var key := "fail_hazard" if session.fail_reason == "hazard" else "fail_time"
	var fallback := "Bob has been gently un-existed. Trying again." if session.fail_reason == "hazard" \
		else "Bob took too long and got bored. Trying again."
	var text := level.line(key, fallback)
	if _fails >= HINT_AFTER_FAILS and level.line("hint") != "":
		text += "\n" + level.line("hint")
	_speech.text = text
	_speech_more.visible = false
	_pop_bubble()


func _show_line(i: int) -> void:
	_line_index = clampi(i, 0, _lines.size() - 1)
	_speech.text = _lines[_line_index]
	_speech_more.visible = _line_index < _lines.size() - 1
	_pop_bubble()


func _pop_bubble() -> void:
	if _bubble == null or not is_inside_tree():
		return
	_bubble.pivot_offset = _bubble.size * Vector2(0.1, 1.0)
	_bubble.scale = Vector2(0.97, 0.97)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_bubble, "scale", Vector2.ONE, 0.25)


func _update_hud() -> void:
	_fuel_bar.value = session.fuel_fraction() * 100.0
	var v := session.bob.velocity
	var a := session.bob.acceleration
	if level.dimensions == 1:
		_v_chip.text = "v %+.1f m/s" % v.x
		_a_chip.text = "a %+.1f m/s²" % a.x
	else:
		_v_chip.text = "|v| %.1f m/s" % v.length()
		_a_chip.text = "|a| %.1f m/s²" % a.length()
	# The juice bar turns red and pulses when it runs low, and wobbles when
	# it hits empty or the player pushes an empty tank.
	var f := session.fuel_fraction()
	var low := f <= JUICE_LOW
	_fuel_fill.bg_color = Palette.HAZARD if low else Palette.ACCELERATION
	_fuel_fill.shadow_color = Color(_fuel_fill.bg_color, 0.45)
	_fuel_bar.modulate.a = 0.55 + 0.45 * absf(sin(_clock * TAU * 2.0)) if low and f > 0.0 else 1.0
	_fuel_label.text = "empty" if f <= 0.0 else ("pebbles" if session.throws_pebbles() else "juice")
	_fuel_label.add_theme_color_override("font_color", Palette.HAZARD if low else Palette.TEXT_DIM)
	_fuel_shake = maxf(0.0, _fuel_shake - get_process_delta_time())
	_fuel_box.pivot_offset = _fuel_box.size * 0.5
	_fuel_box.rotation = sin(_fuel_shake * 60.0) * 0.05 * (_fuel_shake / 0.3)


## Long titles shrink (a little below the small size) before they get an ellipsis:
## on a portrait phone "Gravity Is Bullying Bob" lost its last word.
func _fit_title() -> void:
	var f := _title.get_theme_font("font")
	var want := UiKit.SIZE_BODY + 2
	var width := _title.size.x
	while want > UiKit.SIZE_SMALL - 3 and f.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x > width:
		want -= 1
	if _title.get_theme_font_size("font_size") != want:
		_title.add_theme_font_size_override("font_size", want)


func _relayout() -> void:
	var portrait := size.y > size.x
	# Short landscape screens: the stats ride along in the top bar so the
	# world gets the height.
	var want_parent: Control = _root if portrait else _top
	if _stats.get_parent() != want_parent:
		_stats.get_parent().remove_child(_stats)
		want_parent.add_child(_stats)
		if portrait:
			_root.move_child(_stats, 1)
			_stats.size_flags_horizontal = Control.SIZE_FILL
		else:
			_top.move_child(_stats, _restart_button.get_index())
			_stats.size_flags_horizontal = Control.SIZE_SHRINK_END
			_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rotate_tip.visible = portrait and level.dimensions == 2
	# On short screens the result card goes compact: no mascot, one row of buttons.
	var short := size.y < 640.0
	_card.custom_minimum_size.x = minf(640.0 if short else 560.0, size.x - 32.0)
	var split := short and not portrait
	_brief_split.vertical = not split
	_brief_card.custom_minimum_size.x = minf(820.0 if split else 560.0, size.x - 40.0)
	_overlay_body.custom_minimum_size.x = _card.custom_minimum_size.x - 48.0
	_overlay_star.visible = not short
	_overlay_body.add_theme_font_size_override("font_size", UiKit.SIZE_SMALL if short else UiKit.SIZE_BODY)
	var want: Control = _overlay_buttons if short else _overlay_col
	if _overlay_next.get_parent() != want:
		_overlay_next.get_parent().remove_child(_overlay_next)
		want.add_child(_overlay_next)
		if short:
			_overlay_buttons.move_child(_overlay_next, 0)
			_overlay_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_overlay_next.size_flags_stretch_ratio = 1.4
		else:
			_overlay_col.move_child(_overlay_next, _overlay_buttons.get_index())


static func _pretty(ids: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		out.append(id.replace("_", " "))
	return out


# ── UI construction ────────────────────────────────────────────────────

func _build_ui() -> void:
	var back := Backdrop.new()
	back.focus = Vector2(0.5, 0.45)
	add_child(back)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.apply_safe_margins(margin, 12)
	add_child(margin)
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	_root = root

	# Top bar: back, level name, restart.
	var top := HBoxContainer.new()
	_top = top
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	top.add_child(IconButton.make("back", func(): finished.emit(false), "Menu"))
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", -4)
	top.add_child(names)
	var kicker := UiKit.label("LEVEL %d · %dD" % [number, level.dimensions], UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600)
	names.add_child(kicker)
	_title = UiKit.label(level.title, UiKit.SIZE_BODY + 2, Palette.TEXT, 600)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.resized.connect(_fit_title)
	names.add_child(_title)
	_help_button = IconButton.make("help", func(): open_briefing(), "What was the goal?")
	top.add_child(_help_button)
	top.add_child(IconButton.make("gear", _open_settings, "Settings"))
	_restart_button = IconButton.make("restart", _restart, "Restart")
	top.add_child(_restart_button)

	# Stats: the numbers behind the arrows, in the arrows' colours.
	var stats := HBoxContainer.new()
	_stats = stats
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_theme_constant_override("separation", 8)
	root.add_child(stats)
	_v_chip = _chip(stats, Palette.VELOCITY)
	_a_chip = _chip(stats, Palette.ACCELERATION)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(spacer)
	_fuel_box = HBoxContainer.new()
	_fuel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_box.add_theme_constant_override("separation", 8)
	_fuel_box.visible = level.has_limited_fuel()
	stats.add_child(_fuel_box)
	_fuel_label = UiKit.label("juice", UiKit.SIZE_SMALL, Palette.TEXT_DIM, 600)
	_fuel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fuel_label.custom_minimum_size.x = 52
	_fuel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fuel_box.add_child(_fuel_label)
	_fuel_bar = ProgressBar.new()
	_fuel_bar.custom_minimum_size = Vector2(120, 16)
	_fuel_bar.show_percentage = false
	_fuel_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_bar.add_theme_stylebox_override("background", UiKit.box(Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.12), 1, 0))
	_fuel_fill = UiKit.box(Palette.ACCELERATION, 8, Color(0, 0, 0, 0), 0, 0)
	_fuel_fill.shadow_color = Color(Palette.ACCELERATION, 0.45)
	_fuel_fill.shadow_size = 8
	_fuel_bar.add_theme_stylebox_override("fill", _fuel_fill)
	_fuel_box.add_child(_fuel_bar)

	# World.
	_view = WorldView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_view)
	_hint = Control.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint.draw.connect(_draw_drag_hint)
	_view.add_child(_hint)
	# Offered when Bob is out of juice and stuck for good.
	_stranded = UiKit.button("Out of juice · Retry", _restart, true)
	_stranded.custom_minimum_size = Vector2(0, 64)
	_stranded.visible = false
	_stranded.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)
	_stranded.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stranded.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_view.add_child(_stranded)
	# The ability button (docs/design/abilities.md): bottom right of the
	# world, only in levels where Bob may use one.
	if session.active_ability() != "":
		_ability_button = IconButton.make("ability_" + session.active_ability(), _use_ability,
			str(Abilities.ALL[session.active_ability()].name))
		_ability_button.custom_minimum_size = Vector2(UiKit.TOUCH + 12, UiKit.TOUCH + 12)
		_ability_button.pips = session.ability_uses_left
		_ability_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
		_ability_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_ability_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_view.add_child(_ability_button)

	_rotate_tip = UiKit.label("Tip: turn your phone sideways for a bigger view.", UiKit.SIZE_SMALL, Palette.TEXT_FAINT)
	_rotate_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_rotate_tip)

	# Bob's speech bubble. Tap it for the next line.
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	var bb := UiKit.box(Color(Palette.PANEL, 0.92), 20, Palette.PANEL_EDGE, 2, 14)
	bb.shadow_color = Color(0, 0, 0, 0.35)
	bb.shadow_size = 10
	_bubble.add_theme_stylebox_override("panel", bb)
	_bubble.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if _speech_more.visible:
				Sfx.play("blip")
				_show_line(_line_index + 1)
			_bubble.accept_event())
	root.add_child(_bubble)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_bubble.add_child(row)
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = Vector2(44, 44)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.draw.connect(func():
		var mood := "normal"
		if session.state == LevelSession.State.LOST:
			mood = "dead" if session.fail_reason == "hazard" else "sleep"
		elif session.state == LevelSession.State.WON:
			mood = "happy"
		elif fmod(_clock, 3.3) < 0.12:
			mood = "blink"
		UiKit.draw_bob(face, face.size * 0.5, 15.0, Vector2(1, 0.2), Vector2.ZERO, mood, 0.6, level.dimensions))
	row.add_child(face)
	_speech = UiKit.label("", UiKit.SIZE_BODY)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speech.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speech.custom_minimum_size.y = 56
	row.add_child(_speech)
	_speech_more = Control.new()
	_speech_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_more.custom_minimum_size = Vector2(28, 28)
	_speech_more.size_flags_vertical = Control.SIZE_SHRINK_END
	_speech_more.draw.connect(func():
		# A bouncing "more" chevron.
		var c := _speech_more.size * 0.5 + Vector2(sin(_clock * 6.0) * 3.0, 0)
		_speech_more.draw_polyline(PackedVector2Array([c + Vector2(-4, -8), c + Vector2(4, 0), c + Vector2(-4, 8)]),
				Palette.ACCENT, 3.0, true)
		face.queue_redraw())
	row.add_child(_speech_more)

	_build_result_card()
	_build_briefing()


func _chip(parent: Control, color: Color) -> Label:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := UiKit.box(Color(color, 0.10), 12, Color(color, 0.35), 1, 6)
	b.content_margin_left = 12
	b.content_margin_right = 12
	p.add_theme_stylebox_override("panel", b)
	parent.add_child(p)
	var l := UiKit.label("", UiKit.SIZE_SMALL, color, 600)
	l.custom_minimum_size.x = 112
	p.add_child(l)
	return l


func _build_result_card() -> void:
	_overlay = Control.new()
	_overlay.visible = false
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_BOTTOM, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	_card = PanelContainer.new()
	var cb := UiKit.box(Palette.PANEL, 28, Color(Palette.GOAL, 0.6), 2, 24)
	cb.shadow_color = Color(Palette.GOAL, 0.18)
	cb.shadow_size = 30
	_card.add_theme_stylebox_override("panel", cb)
	center.add_child(_card)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 16)
	_card.add_child(ov)
	_overlay_col = ov
	var star := Control.new()
	_overlay_star = star
	star.custom_minimum_size = Vector2(0, 70)
	star.draw.connect(func():
		var c := star.size * 0.5
		UiKit.draw_glow(star, c, 70.0, Color(Palette.GOAL, 0.35))
		UiKit.draw_bob(star, c, 24.0, Vector2(0, -1), Vector2.ZERO, "happy", 1.0, _card_form))
	ov.add_child(star)
	_overlay_title = UiKit.label("", UiKit.SIZE_TITLE + 4, Palette.TEXT, 700)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_overlay_title)
	_overlay_body = UiKit.label("", UiKit.SIZE_BODY, Palette.TEXT_DIM)
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_overlay_body)
	_overlay_next = UiKit.button("Next level", func(): finished.emit(true), true)
	_overlay_next.custom_minimum_size.y = 68
	ov.add_child(_overlay_next)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	ov.add_child(buttons)
	_overlay_buttons = buttons
	var again := UiKit.button("Again", _restart)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(again)
	_overlay_menu = UiKit.button("Menu", func(): finished.emit(false))
	_overlay_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_overlay_menu)


## The card in front of every level: who, what for, with what. Read, then
## dismissed with one big button. Tapping the dimmed level does nothing,
## so it cannot be skipped by accident.
func _build_briefing() -> void:
	_briefing = Control.new()
	_briefing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_briefing.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_briefing)
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_BOTTOM, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_briefing.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.apply_safe_margins(margin, 12)
	_briefing.add_child(margin)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)
	_brief_card = PanelContainer.new()
	var cb := UiKit.box(Palette.PANEL, 28, Color(Palette.ACCENT, 0.45), 2, 22)
	cb.shadow_color = Color(0, 0, 0, 0.5)
	cb.shadow_size = 30
	_brief_card.add_theme_stylebox_override("panel", cb)
	center.add_child(_brief_card)
	# Portrait: one column. Short landscape: story left, goal and button right.
	_brief_split = BoxContainer.new()
	_brief_split.vertical = true
	_brief_split.add_theme_constant_override("separation", 18)
	_brief_card.add_child(_brief_split)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brief_split.add_child(col)

	var kicker := UiKit.label("LEVEL %d · %dD" % [number, level.dimensions], UiKit.SIZE_SMALL - 2, Palette.ACCENT, 600)
	col.add_child(kicker)
	var title := UiKit.label(level.title, UiKit.SIZE_TITLE - 4, Palette.TEXT, 700)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)

	# Bob's two lines of story, next to his face.
	var story := HBoxContainer.new()
	story.add_theme_constant_override("separation", 12)
	_brief_lines = story
	col.add_child(story)
	var face := Control.new()
	face.custom_minimum_size = Vector2(44, 44)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	face.draw.connect(func():
		var mood := "blink" if fmod(_clock, 3.3) < 0.12 else "normal"
		UiKit.draw_bob(face, face.size * 0.5, 18.0, Vector2(1, 0.2), Vector2.ZERO, mood, 0.6, level.dimensions))
	story.add_child(face)
	var lines := level.intro_lines()
	var text := UiKit.label("\n".join(lines.slice(0, 2)), UiKit.SIZE_BODY - 2, Palette.TEXT_DIM)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_child(text)

	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_brief_split.add_child(col)

	# The goal: the one line that must be read.
	var goal := PanelContainer.new()
	var gb := UiKit.box(Color(Palette.GOAL, 0.08), 16, Color(Palette.GOAL, 0.5), 2, 12)
	goal.add_theme_stylebox_override("panel", gb)
	col.add_child(goal)
	var goal_row := HBoxContainer.new()
	goal_row.add_theme_constant_override("separation", 10)
	goal.add_child(goal_row)
	var flag := Control.new()
	flag.custom_minimum_size = Vector2(26, 34)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flag.draw.connect(func(): UiKit.draw_flag(flag, Vector2(6, flag.size.y - 2.0), 30.0, Palette.GOAL, _clock))
	goal_row.add_child(flag)
	var goal_text := UiKit.label(goal_line(), UiKit.SIZE_BODY, Palette.TEXT, 600)
	goal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_row.add_child(goal_text)

	# The rules that bite: limited juice, a clock, gravity.
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	col.add_child(chips)
	_brief_chip(chips, "Push: " + BobInput.push_hint(), Palette.TEXT_DIM)
	if session.throws_pebbles():
		_brief_chip(chips, "No juice: %d pebbles to throw" % session.momentum().pebbles_total, Palette.ACCELERATION)
	elif level.has_limited_fuel():
		_brief_chip(chips, "Juice: %s s of pushing" % _num(level.fuel), Palette.ACCELERATION)
	if level.par_time > 0.0:
		_brief_chip(chips, "Bonus star: under %s s" % _num(level.par_time), Palette.GOAL)
	if session.kernel.world.gravity != Vector2.ZERO:
		_brief_chip(chips, "Gravity: on", Palette.FIELD)
	if session.active_ability() != "":
		_brief_chip(chips, str(Abilities.ALL[session.active_ability()].chip), Palette.ACCENT)

	_brief_go = UiKit.button("Let's go", close_briefing, true)
	_brief_go.custom_minimum_size.y = 68
	col.add_child(_brief_go)
	_briefing.set_meta("faces", [face, flag])


func _brief_chip(parent: Control, text: String, color: Color) -> void:
	var p := PanelContainer.new()
	var b := UiKit.box(Color(color, 0.10), 12, Color(color, 0.35), 1, 6)
	b.content_margin_left = 12
	b.content_margin_right = 12
	p.add_theme_stylebox_override("panel", b)
	parent.add_child(p)
	p.add_child(UiKit.label(text, UiKit.SIZE_SMALL, color, 600))


static func _num(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x


## Until the player first pushes, a ghost finger shows the drag gesture.
func _draw_drag_hint() -> void:
	if paused or session.has_pushed or session.state != LevelSession.State.PLAYING or BobInput.pointer_active \
			or BobInput.last_device != BobInput.Device.POINTER or _clock < 1.2:
		return
	var s := _hint.size
	var t := fmod(_clock - 1.2, 2.0)
	var a := clampf((_clock - 1.2) / 0.5, 0.0, 1.0)
	var start := Vector2(s.x * 0.5 - 50.0, s.y * 0.72)
	var k := ease(clampf((t - 0.3) / 0.9, 0.0, 1.0), -2.0)
	var dir := Vector2(1, -0.35 if level.dimensions == 2 else 0.0).normalized()
	var p := start + dir * 110.0 * k
	var fade := a * clampf((2.0 - t) / 0.3, 0.0, 1.0)
	_hint.draw_arc(start, BobInput.stick_radius() * 0.6, 0, TAU, 48, Color(1, 1, 1, 0.12 * fade), 2.0, true)
	if k > 0.05:
		UiKit.draw_arrow(_hint, start, p, Color(Palette.ACCELERATION, 0.6 * fade), 4.0)
	_hint.draw_circle(p, 20.0, Color(1, 1, 1, 0.22 * fade))
	_hint.draw_circle(p, 13.0, Color(1, 1, 1, 0.65 * fade))
	var f := UiKit.font(600)
	var txt := "drag to push"
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL).x
	_hint.draw_string(f, start + Vector2(55.0 - w * 0.5, 54), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL,
			Color(Palette.TEXT, 0.7 * fade))
