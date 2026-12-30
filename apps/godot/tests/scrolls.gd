extends "res://tests/checks.gd"
# What scrolls: the chat stays at the last line until someone scrolls up, and what's dragged in a page doesn't take it along

func run() -> void:
	Ui.is_calm = true
	await at_the_end()
	await from_a_line()
	await sliders()

func _line(i: int) -> Dictionary: return H.text("Line %d, which is long enough to need a second one at this width, or even a third" % i)

func at_the_end() -> void:
	var there := Control.new()
	there.size = Vector2(400, 300)
	root.add_child(there)
	var show := func(count: int) -> void:
		H.fill(there, H.of(UiSheet, { &"most": Vector2(300, 200) }, H.panel(&"ChatPanel", H.column([H.keyed(&"body", H.room(Vector4.ONE, H.keyed(&"lines", UiScroll.at_end(range(count).map(_line))), { &"size_flags_vertical": H.FILL }))]))))
	show.call(20)
	var scroll: UiScroll = there.find_children("*", "UiScroll", true, false)[0]
	var bar := scroll.get_v_scroll_bar()
	for i in 4: await process_frame
	is_near(bar.value, bar.max_value - bar.page, "opens at the last line", 1.0)
	show.call(21)
	for i in 4: await process_frame
	is_near(bar.value, bar.max_value - bar.page, "and goes to the next one", 1.0)
	scroll.scroll_vertical = 40
	show.call(22)
	for i in 4: await process_frame
	is_equal(scroll.scroll_vertical, 40, "but not away from what someone reads")
	there.free()

# What's long is read from its beginning, also once the lines above it know how high they are
func from_a_line() -> void:
	var there := Control.new()
	there.size = Vector2(400, 300)
	root.add_child(there)
	var lines := []
	var show := func(count: int) -> void:
		H.fill(there, H.of(UiSheet, { &"most": Vector2(300, 200) }, H.panel(&"ChatPanel", H.column([H.keyed(&"body", H.room(Vector4.ONE, H.keyed(&"lines", UiScroll.at_end(range(count).map(func(i: int) -> Dictionary: return H.made(_line(i), func(line: Control) -> void: lines.append(line))))), { &"size_flags_vertical": H.FILL }))]))))
	show.call(20)
	var scroll: UiScroll = there.find_children("*", "UiScroll", true, false)[0]
	scroll.start_at(lines[8])
	var off := func(line: Control) -> float: return absf(line.global_position.y - scroll.global_position.y)
	for i in 4: await process_frame
	is_true(off.call(lines[8]) <= 1, "begins with a line in the middle: %.0f pixels off" % off.call(lines[8]))
	lines[2].text += " and so much more than before that it takes a few lines more than it did, which moves all that's below it further down"
	show.call(21)
	for i in 4: await process_frame
	is_true(off.call(lines[8]) <= 1, "and stays there: %.0f pixels off" % off.call(lines[8]))
	scroll.scroll_vertical += 30
	var at := scroll.scroll_vertical
	show.call(22)
	for i in 4: await process_frame
	is_equal(scroll.scroll_vertical, at, "until someone scrolls")
	scroll.start_at(lines[-1])
	for i in 4: await process_frame
	is_near(scroll.scroll_vertical, scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page, "the last one is at the end", 1.0)
	there.free()

# A page with a slider and a line in it, on a screen that takes fingers
func sliders() -> void:
	Input.emulate_touch_from_mouse = true
	var there := Control.new()
	there.size = Vector2(400, 300)
	root.add_child(there)
	var slider := H.of(UiSlider, { &"shown": 50.0 })
	H.fill(there, H.of(UiSheet, { &"most": Vector2(300, 200) }, H.panel(&"ChatPanel", H.column([H.keyed(&"body", H.room(Vector4.ONE, UiScroll.around([_line(0), slider, range(20).map(_line)]), { &"size_flags_vertical": H.FILL }))]))))
	for i in 4: await process_frame
	var scroll: UiScroll = there.find_children("*", "UiScroll", true, false)[0]
	var made: UiSlider = there.find_children("*", "UiSlider", true, false)[0]
	var drag := func(from: Vector2) -> void:
		for step in 12:
			var event: InputEvent
			if step in [0, 11]:
				event = InputEventScreenTouch.new()
				event.pressed = step == 0
			else:
				event = InputEventScreenDrag.new()
				event.relative = Vector2(0, -8)
			event.position = from - Vector2(0, 8 * mini(step, 10))
			root.push_input(event)
	drag.call(made.get_global_rect().get_center())
	is_equal(scroll.scroll_vertical, 0, "a finger on a slider doesn't scroll the page")
	drag.call(made.get_global_rect().get_center() + Vector2(0, 60))
	is_true(scroll.scroll_vertical > 40, "but one below it does: %d" % scroll.scroll_vertical)
	Input.emulate_touch_from_mouse = false
	there.free()
	is_true(not ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse"), "a mouse isn't a finger")
