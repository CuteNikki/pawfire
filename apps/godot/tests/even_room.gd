extends "res://tests/checks.gd"
# Whether what's in the chat is equally far from all sides of its panel, and menus are as high as what's in them needs and no higher

const SIZES: Array[Vector2i] = [Vector2i(1280, 900), Vector2i(320, 640)]
# Sizes are whole numbers, and a panel may have a border
const OFF := 1.01

func run() -> void:
	Ui.is_calm = true
	await _bar_and_fade()
	await _small_lists()
	for size in SIZES:
		root.size = size
		var example := UiExample.new()
		Ui.game = example
		example.fill("signed-in", "playing")
		var ui := GameUi.new()
		root.add_child(ui)
		await _settle()
		ui.set_device(&"touch" if size.x < 500 else &"keys")
		await _type(ui, "/w @Bis")
		var form: Control = ui.chat._panel.find_children("*", "PanelContainer", true, false).filter(func(one: Control) -> bool: return one.theme_type_variation == &"ChatForm")[0]
		var row := _of_kind(ui, "UiButton", &"SuggestionOn")
		_is_even(row, _room_beside(ui.chat._panel, form), "%d: the suggestion" % size.x)
		_is_even(_of_kind(ui, "UiButton", &"Send"), form.get_global_rect(), "%d: sending" % size.x, [SIDE_LEFT])
		_is_even(_of_kind(ui, "PanelContainer", &"Reader"), form.get_global_rect(), "%d: whom it's for" % size.x, [SIDE_RIGHT])
		await _type(ui, "/")
		_is_even(_of_kind(ui, "UiButton", &"SuggestionOn"), _room_beside(ui.chat._panel, form), "%d: one of all commands" % size.x, [SIDE_BOTTOM])
		if size.x > 500: await _whole_rows(ui, size)
		ui.chat.close()
		for page: StringName in [&"list", &"camps", &"friends", &"party", &"account"]:
			ui.show_page(page)
			await _settle()
			for scroll: UiScroll in ui.menu.find_children("*", "UiScroll", true, false):
				if not scroll.is_visible_in_tree() or scroll._room() > 0: continue
				var needs: float = (scroll.get_child(0) as Control).get_combined_minimum_size().y
				is_true(scroll.size.y - needs <= OFF, "%d: %s is as high as it needs, and %d more" % [size.x, page, scroll.size.y - needs])
		ui.free()

func _type(ui: GameUi, text: String) -> void:
	ui.chat.open()
	ui.chat._type(text)
	if is_instance_valid(ui.chat._field): ui.chat._field.shown = text
	await _settle()
	if is_instance_valid(ui.chat._field): ui.chat._field.caret_column = text.length()
	ui.chat.rerender()
	await _settle()

func _settle() -> void: for i in 5: await process_frame

func _of_kind(ui: GameUi, type: String, kind: StringName) -> Control:
	for one: Control in ui.chat._panel.find_children("*", type, true, false): if one.theme_type_variation == kind and one.is_visible_in_tree(): return one
	return null

# What the panel has above or below the field to write in
func _room_beside(panel: Control, form: Control) -> Rect2:
	var all := panel.get_global_rect()
	var field := form.get_global_rect()
	if field.position.y - all.position.y > 3: all.end.y = field.position.y
	else: all = Rect2(all.position.x, field.end.y, all.size.x, all.end.y - field.end.y)
	return all

func _is_even(what: Control, room: Rect2, name: String, but: Array = []) -> void:
	if not what: return is_true(false, name + " is there")
	var rect := what.get_global_rect()
	var gaps := { SIDE_LEFT: rect.position.x - room.position.x, SIDE_TOP: rect.position.y - room.position.y, SIDE_RIGHT: room.end.x - rect.end.x, SIDE_BOTTOM: room.end.y - rect.end.y }
	for side: Side in but: gaps.erase(side)
	is_true(gaps.values().max() - gaps.values().min() <= OFF, "%s is as far from every side: %s" % [name, gaps.values()])

# The bar comes with scrolling and goes again, and words fade out where there's more of them
func _bar_and_fade() -> void:
	var there := Control.new()
	there.size = Vector2(300, 300)
	root.add_child(there)
	var show := func(lines: int) -> void: H.fill(there, H.panel(&"ChatPanel", H.room(Vector4.ONE * 10, UiScroll.around(range(lines).map(func(i: int) -> Dictionary: return H.text("Line %d" % i)))), { &"custom_minimum_size": Vector2(300, 300) }))
	show.call(40)
	await _settle()
	var scroll: UiScroll = there.find_children("*", "UiScroll", true, false)[0]
	var fade: ScrollFade = there.find_children("*", "ScrollFade", true, false)[0]
	var bar := scroll.get_v_scroll_bar()
	is_equal(bar.self_modulate.a, 0.0, "no bar before anyone scrolls")
	is_equal(fade.heights(), Vector2(0, ScrollFade.height_in(fade.size.y)), "more below than can be seen")
	scroll.scroll_vertical = 3
	await _settle()
	is_equal(bar.self_modulate.a, 1.0, "a bar while someone scrolls")
	is_equal(fade.heights().x, 3.0, "a little is hidden at the top, and as little fades")
	scroll.scroll_vertical = 100000
	await _settle()
	is_equal(fade.heights(), Vector2(ScrollFade.height_in(fade.size.y), 0), "nothing more below the last line")
	await create_timer(UiScroll.STAYS + UiScroll.FADES + 0.2).timeout
	is_equal(bar.self_modulate.a, 0.0, "and gone a while later")
	show.call(2)
	await _settle()
	is_equal(fade.heights(), Vector2.ZERO, "nothing fades if all of it can be seen")
	H.fill(there, H.panel(&"ChatPanel", H.room(Vector4.ONE * 6, UiScroll.at_end(range(40).map(func(i: int) -> Dictionary: return H.text("Line %d" % i)), 16, true)), { &"custom_minimum_size": Vector2(300, 300) }))
	await _settle()
	scroll = there.find_children("*", "UiScroll", true, false)[0]
	scroll.scroll_vertical = 40
	await _settle()
	is_equal([scroll.scroll_vertical, scroll.get_v_scroll_bar().self_modulate.a], [40, 0.0], "the chat scrolls without a bar")
	there.free()

# On a PC, those that can be seen without scrolling end with a whole one, and there are more to scroll to
func _whole_rows(ui: GameUi, size: Vector2i) -> void:
	for high: int in [900, 700, 560, 480, 360]:
		root.size = Vector2i(size.x, high)
		await _settle()
		await _type(ui, "/")
		var list: UiScroll = ui.chat._panel.find_children("*", "UiScroll", true, false)[0]
		var rows := list.find_children("*", "UiButton", true, false)
		var edge := list.get_global_rect().end.y
		var seen := rows.filter(func(row: UiButton) -> bool: return row.get_global_rect().end.y <= edge)
		var cut := rows.filter(func(row: UiButton) -> bool: return row.get_global_rect().position.y < edge - OFF - UiTheme.RING and row.get_global_rect().end.y > edge + OFF)
		is_true(list._room() > 0 and seen.size() > 1 and not cut, "%d high: %d of %d can be seen, and %d in part" % [high, seen.size(), rows.size(), cut.size()])
	root.size = size
	await _settle()

# The line around what has the focus is never cut off by a list, nor behind its fade, and begins with what's picked
func _small_lists() -> void:
	const PICKED := 9
	root.size = Vector2i(600, 420)
	var ui := UiRoot.new()
	root.add_child(ui)
	var button := UiButton.new()
	button.size = Vector2(300, 36)
	ui.add_child(button)
	await _settle()
	var before := Ui.device
	Ui.device = &"pad"
	var popover := UiPopover.open(button, func() -> Variant: return range(16).map(func(i: int) -> Dictionary: return H.button("Item %d" % i, &"Item", Callable(), { &"seen": i == PICKED })), 300)
	await _settle()
	var buttons := popover.find_children("*", "UiButton", true, false)
	var list := popover._scroll
	is_equal(root.gui_get_focus_owner(), buttons[PICKED], "begins with what's picked")
	for i: int in [PICKED, 12, 15, 8, 3, 0]:
		var from := float(list.scroll_vertical)
		buttons[i].grab_focus()
		await _settle()
		var clear := ScrollFade.height_in(list.size.y)
		var room := list.get_global_rect().grow_individual(0, 0 if i == 0 else -clear, 0, 0 if i == 15 else -clear)
		var line: Rect2 = buttons[i].get_global_rect().grow(UiTheme.RING)
		is_true(room.grow(OFF).encloses(line), "the line around item %d can be seen: %s in %s" % [i, line, room])
		var place := list._place_of(buttons[i])
		var beside := clear + UiTheme.RING
		var least := clampf(minf(maxf(from, place + buttons[i].size.y + beside - list.size.y), place - beside), 0, list._room())
		is_near(list.scroll_vertical, least, "and no more is scrolled than has to be for item %d" % i, OFF)
	is_equal(list.scroll_vertical, 0, "all the way up at the first one")
	is_true(popover._panel.get_global_rect().grow(-1).encloses(list.get_global_rect()), "and nothing in it is drawn over the line around it")
	is_true(not list.has_bar and popover.find_children("*", "ScrollFade", true, false).size() == 1, "a small list fades and has no bar")
	_is_even(buttons[0], popover._panel.get_global_rect(), "an item of a small list", [SIDE_BOTTOM])
	popover.close()
	Ui.device = before
	ui.free()
	await _settle()
