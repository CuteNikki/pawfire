extends "res://tests/checks.gd"
# Up and down, with a controller or the arrows, go through all of a page: nothing on it is skipped, whether it's to be picked or only to
# be read, and nothing beyond it is gone to before its end

const PAGES: Array[StringName] = [&"", &"list", &"catches", &"camps", &"own-camp", &"new-camp", &"camp", &"friends", &"party", &"settings", &"account", &"character", &"moderation"]
const SIZES: Array[Vector2i] = [Vector2i(1280, 800), Vector2i(640, 400)]
# More presses than any page needs
const MOST := 150
const READS := 6

var ui: GameUi

func run() -> void:
	Ui.is_calm = true
	root.min_size = Vector2i(200, 200)
	for size in SIZES:
		for phase: StringName in [&"menu", &"playing"]:
			var game := UiExample.new()
			Ui.game = game
			root.size = size
			game.fill("signed-in", phase)
			UiState.the.change({ &"phase": phase, &"account_role": "developer", &"has_pad": true })
			ui = GameUi.new()
			root.add_child(ui)
			for page in PAGES:
				if (page == &"") != (phase == &"menu") and page in [&"", &"list"]: continue
				ui.set_device(&"pad")
				ui.show_page(page)
				await _settle()
				var tabs := _tabs()
				for i in maxi(tabs.size(), 1):
					if tabs: _tabs()[i].pressed.emit()
					await _settle()
					var where := "%s, %s, %s %s" % [size, phase, page, _tabs()[i].text if tabs else ""]
					await _all_of(where)
					if tabs: await _to_open_tab(where)
			ui.free()
	await _controls()

func _tabs() -> Array: return ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and String(one.theme_type_variation).begins_with("Tab"))

# What a page scrolls in, or null: the one with the most in it
func _list() -> UiScroll:
	var lists := ui.menu.find_children("*", "UiScroll", true, false).filter(func(one: UiScroll) -> bool: return one.is_visible_in_tree() and one._room() > 0)
	return lists[0] if lists else null

func _all_of(where: String) -> void:
	var list := _list()
	PadInput.controls_in(ui.menu)[0].grab_focus()
	for way: Vector2 in [Vector2.DOWN, Vector2.UP]:
		var passed: Array[Control] = []
		var jumps: Array[String] = []
		var on := PadInput._focused(ui.menu)
		var presses := 0
		while presses < MOST:
			presses += 1
			var before := list.scroll_vertical if list else 0
			if on and on not in passed: passed.append(on)
			ui._pad._move(ui.menu, way)
			await process_frame
			var next := PadInput._focused(ui.menu)
			var moved := (list.scroll_vertical if list else 0) - before
			if next == on and not moved: break
			if list and absi(moved) > list.size.y: jumps.append("%d px past %s" % [moved, _name(next)])
			# What's not on the page itself comes before all of it, or after
			if list and on and next and list.is_ancestor_of(on) and not list.is_ancestor_of(next):
				if before > 0 if way == Vector2.UP else before < floori(list._room()): jumps.append("out to %s" % _name(next))
				if (next.global_position.y - list.get_global_rect().get_center().y) * way.y < 0: jumps.append("back to %s" % _name(next))
			on = next
		var how := "%s, %s" % [where, "down" if way == Vector2.DOWN else "up"]
		is_true(presses < MOST, how + ": it ends")
		is_equal(jumps, [], how + ": nothing is jumped over")
		if list: is_true(list.scroll_vertical == 0 if way == Vector2.UP else list.scroll_vertical >= floori(list._room()), "%s: it's all the way there, at %d of %d" % [how, list.scroll_vertical, list._room()])
		if way == Vector2.UP: continue
		# From each row there's one they were at
		var skipped := PadInput.controls_in(ui.menu).filter(func(one: Control) -> bool: return not passed.any(func(other: Control) -> bool: return _is_beside(one, other)))
		is_equal(skipped.map(_name), [], how + ": every row is stopped at")

# From the page of an open tab, up goes to that one, whichever is right above
func _to_open_tab(where: String) -> void:
	var row: Tabs = _tabs()[0].get_parent()
	var below := PadInput.controls_in(ui.menu).filter(func(one: Control) -> bool: return one.global_position.y >= row.get_global_rect().end.y - 1)
	if not below: return
	below[0].grab_focus()
	# There may be something to read above it
	for i in READS:
		ui._pad._move(ui.menu, Vector2.UP)
		await process_frame
		if PadInput._focused(ui.menu) != below[0]: break
	is_equal(_name(PadInput._focused(ui.menu)), _name(row.open_one()), where + ": up from its first row goes to the open tab")

func _is_beside(one: Control, other: Control) -> bool:
	var box := one.get_global_rect()
	var there := other.get_global_rect()
	return box.position.y < there.get_center().y and box.end.y > there.get_center().y or there.position.y < box.get_center().y and there.end.y > box.get_center().y

func _name(one: Control) -> String: return "nothing" if not one else one.accessibility_name if one.accessibility_name else String(one.name)

# The list of what all buttons do, at the end of which nothing can be picked
func _controls() -> void:
	root.size = SIZES[0]
	var game := UiExample.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	UiState.the.change({ &"has_pad": true })
	ui = GameUi.new()
	root.add_child(ui)
	for device: StringName in [&"pad", &"keys"]:
		ui.set_device(device)
		ui.show_page(&"settings")
		await _settle()
		for one: UiButton in _tabs(): if one.text == "Controls": one.pressed.emit()
		await _settle()
		var list := _list()
		var last: Control = PadInput.controls_in(list).back()
		last.grab_focus()
		await _press(device, Vector2.DOWN)
		for i in 30: await _press(device, Vector2.DOWN)
		is_equal([_name(root.gui_get_focus_owner()), list.scroll_vertical], [_name(last), floori(list._room())], "%s: it stays there until all was read" % device)
		await _press(device, Vector2.UP)
		is_true(list.scroll_vertical < list._room() and list.scroll_vertical > list._room() - list.size.y, "%s: and goes back up as slowly" % device)
		for i in 10:
			if PadInput.is_in_sight(last): break
			await _press(device, Vector2.UP)
		is_equal([_name(root.gui_get_focus_owner()), PadInput.is_in_sight(last)], [_name(last), true], "%s: to where they were" % device)
		# Pressed while it's out of sight
		list.scroll_vertical = 0 if list._place_of(last) > list.size.y else 100000
		await _settle()
		var did := [0]
		var count := func() -> void: did[0] += 1
		if last is UiButton: last.pressed.connect(count)
		if device == &"pad": ui._pad._press_in(ui.menu, &"south")
		else: await _key(KEY_ENTER)
		is_equal([did[0], PadInput.is_in_sight(last)], [0, true], "%s: what can't be seen is shown before it's pressed" % device)
		if last is UiButton: last.pressed.disconnect(count)
	ui.free()

func _press(device: StringName, way: Vector2) -> void:
	if device == &"pad": ui._pad._move(ui.menu, way)
	else: await _key(KEY_DOWN if way == Vector2.DOWN else KEY_UP)
	await process_frame

func _key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame

func _settle() -> void: for i in 6: await process_frame
