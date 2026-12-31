extends "res://tests/checks.gd"
# What the keys or a controller are at is easy to see, whatever it is, also if it's picked, in light and dark

# From where on a line stands out from what's next to it
const CLEAR := 2.0

# Counts how often the line for the focus is drawn
class Counted extends StyleBox:
	var count := 0
	func _draw(_on: RID, _room: Rect2) -> void: count += 1

func run() -> void:
	Ui.is_calm = true
	var there := UiRoot.new()
	root.add_child(there)
	for is_dark: bool in [false, true]:
		Ui.is_dark = is_dark
		_buttons(UiTheme.make(), "dark" if is_dark else "light")
	for is_picked: bool in [false, true]: await _round(there, is_picked)
	await _slider(there)
	await _chat(there)
	there.free()

# Lies next to nothing that looks much like it: neither the button, nor what's between them
func _buttons(theme: Theme, what: String) -> void:
	var ring := Ui.color(&"ring")
	var kinds := Array(theme.get_type_variation_list(&"Button"))
	is_true(kinds.size() > 40, "all kinds of buttons are there")
	for kind: StringName in kinds:
		var shown := theme.get_stylebox(&"normal", kind) as StyleBoxFlat
		var back := Ui.color(&"background").blend(shown.bg_color if shown else Color.TRANSPARENT)
		var line := theme.get_stylebox(&"focus", kind)
		var beside: Array = [back]
		if line is FocusRing:
			beside = [line._gap.border_color]
			is_true(UiTheme.contrast(line._gap.border_color, back) >= CLEAR, "%s, %s: the gap can be told from the button" % [what, kind])
			line = line._ring
		is_equal([line.border_color, line.border_width_left], [ring, UiTheme.RING], "%s, %s: it's the same line everywhere" % [what, kind])
		is_true(UiTheme.contrast(beside[0], ring) >= CLEAR, "%s, %s: the line has a contrast of %.2f" % [what, kind, UiTheme.contrast(beside[0], ring)])

# Colors and faces have a line of their own, which doesn't cover it
func _round(there: UiRoot, is_picked: bool) -> void:
	var one := UiRound.new()
	there.add_child(one)
	one.size = Vector2(34, 34)
	one.is_picked = is_picked
	is_true(one.has_line() and one.reach_of_line() - one.line() == 17, "its line is around it")
	var before := one.reach()
	one.grab_focus()
	await process_frame
	is_true(not one.has_line() or one.reach_of_line() < 17, "picked %s: with the focus nothing is drawn over the line for that" % is_picked)
	is_true(before - one.reach() <= UiTheme.RING, "picked %s: and what's in it gets smaller by no more than that is wide, %s of %s" % [is_picked, one.reach(), before])
	is_true(not one.has_line() or one.reach() < one.reach_of_line() - one.line(), "picked %s: with something between it and its own line" % is_picked)
	is_equal(one.has_line(), is_picked, "and what's picked still shows that")
	one.free()

func _slider(there: UiRoot) -> void:
	for kind: Script in [UiSlider, UiColorSlider]:
		var slider: UiSlider = kind.new()
		there.add_child(slider)
		is_equal(await _drawn(slider, &"focus"), [0, 1], "%s has a line around it, but only with the focus" % kind.get_global_name())
		slider.free()

func _chat(there: UiRoot) -> void:
	var field := UiField.new()
	field.theme_type_variation = &"ChatField"
	there.add_child(field)
	is_equal(await _drawn(field, &"waits"), [0, 1], "so has the chat, with a controller")
	var line: Counted = field.get_theme_stylebox(&"waits")
	line.count = 0
	field.edit()
	await process_frame
	await process_frame
	is_equal(line.count, 0, "but not while something is typed")
	field.free()

# Without the focus, and with it
func _drawn(what: Control, line: StringName) -> Array:
	var counts := []
	var counted := Counted.new()
	what.add_theme_stylebox_override(line, counted)
	for has_it: bool in [false, true]:
		if has_it:
			what.grab_focus()
			if what is LineEdit: what.unedit()
		await process_frame
		await process_frame
		counted.count = 0
		what.queue_redraw()
		await process_frame
		await process_frame
		counts.append(counted.count)
	return counts
