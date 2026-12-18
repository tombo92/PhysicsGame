class_name AbilityButton
extends IconButton
## The ability button (docs/design/abilities.md), made hard to miss (Tom,
## 2026-12-18: "the abilities get lost"): gold, bigger than the other
## buttons, its name and key over it, uses left as dots. It glows while
## firing would do something (AbilityPower.ready) and pulses hard while
## Bob is in the level's cue spot (rules.ability_cue).

const GOLD := Palette.ACCENT

var ability := ""
## 0 = idle, 1 = firing would help now, 2 = the level's cue: now!
var urge := 0:
	set(value):
		if value != urge:
			urge = value
			queue_redraw()

var _clock := 0.0


static func create(id: String, on_press: Callable) -> AbilityButton:
	var b := AbilityButton.new()
	b.ability = id
	b.icon_name = "ability_" + id
	b.icon_color = GOLD
	b.tooltip_text = str(Abilities.ALL[id].name)
	b.custom_minimum_size = Vector2(UiKit.TOUCH + 16, UiKit.TOUCH + 16)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	UiKit.juice(b, "tap")
	return b


## The name over the button, with the key on keyboards ("Brake · E").
static func caption(id: String, keyboard: bool) -> String:
	var n := str(Abilities.ALL[id].name)
	return n + "  E" if keyboard else n


func _ready() -> void:
	var round_box := UiKit.box(Color(Palette.ACCENT_DARK, 0.95), 99, GOLD, 3, 0)
	round_box.shadow_color = Color(GOLD, 0.25)
	round_box.shadow_size = 10
	var pressed_box := round_box.duplicate()
	pressed_box.bg_color = Palette.ACCENT_DARK.lightened(0.15)
	for state in ["normal", "hover", "focus"]:
		add_theme_stylebox_override(state, round_box)
	add_theme_stylebox_override("pressed", pressed_box)
	add_theme_stylebox_override("hover_pressed", pressed_box)


func _process(delta: float) -> void:
	_clock += delta
	if urge > 0:
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	if urge > 0:
		var beat := 0.5 + 0.5 * sin(_clock * (9.0 if urge == 2 else 4.0))
		UiKit.draw_glow(self, c, r * (1.9 + 0.5 * beat), Color(GOLD, (0.35 if urge == 2 else 0.18) + 0.25 * beat))
		if urge == 2:
			draw_arc(c, r + 6.0 + 8.0 * fmod(_clock * 1.6, 1.0), 0, TAU, 40,
					Color(GOLD, 1.0 - fmod(_clock * 1.6, 1.0)), 3.0, true)
	super._draw()
	var f := UiKit.font(700)
	var text := caption(ability, not DisplayServer.is_touchscreen_available())
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL - 2).x
	var at := Vector2(c.x - w * 0.5, -10.0)
	draw_rect(Rect2(at + Vector2(-8, -UiKit.SIZE_SMALL - 1), Vector2(w + 16, UiKit.SIZE_SMALL + 8)),
			Color(Palette.ACCENT_DARK, 0.9))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SIZE_SMALL - 2, GOLD)


## The gold box on the briefing card: icon, name, how to fire it, and
## whether this level needs it or only offers a shortcut.
static func brief_box(level: LevelData, id: String) -> Control:
	var p := PanelContainer.new()
	var b := UiKit.box(Color(GOLD, 0.12), 14, Color(GOLD, 0.9), 2, 8)
	b.shadow_color = Color(GOLD, 0.2)
	b.shadow_size = 8
	p.add_theme_stylebox_override("panel", b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.draw.connect(func():
		var c := icon.size * 0.5
		icon.draw_circle(c, 19.0, Palette.ACCENT_DARK)
		icon.draw_arc(c, 19.0, 0, TAU, 32, GOLD, 2.0, true)
		AbilityIcons.draw(icon, id, c, 9.0, GOLD, 2.5))
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var how := "E or the gold button" if not DisplayServer.is_touchscreen_available() else "the gold button"
	col.add_child(UiKit.label("%s  ·  %s" % [Abilities.ALL[id].name, how], UiKit.SIZE_SMALL, GOLD, 700))
	var line := UiKit.label(Abilities.brief_line(level), UiKit.SIZE_SMALL - 1, Palette.TEXT, 500)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(line)
	return p
