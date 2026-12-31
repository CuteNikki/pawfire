extends "res://tests/checks.gd"
# Nothing looks touched from where a mouse happens to lie, whatever is put there for a moment or moves away from it

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	root.size = Vector2i(1280, 720)
	game.fill("signed-in", "menu")
	UiState.the.change({ &"phase": &"menu" })
	ui = GameUi.new()
	root.add_child(ui)
	# As browsers do right away. The button for the chat has no place yet, and is at the top left like the mouse.
	root.update_mouse_cursor_state()
	is_equal(_on(), "", "before the mouse was ever used, nothing is touched")
	await _settle()
	for page: StringName in [&"account", &"own-camp", &"friends", &"list"]:
		ui.show_page(page)
		root.update_mouse_cursor_state()
		await _settle()
		is_equal(_on(), "", "nor on the page %s" % page)
	await _late()
	await _in_use()
	ui.free()

# With a mouse that is in use, and was left at the top left
func _late() -> void:
	_move(Vector2.ZERO)
	ui.chat.open()
	await _settle()
	ui.chat.close()
	ui._chat_button._rerender_now()
	root.update_mouse_cursor_state()
	await _settle()
	is_true(_button("Chat").global_position.x > 1000, "the button for the chat is in its corner again")
	is_equal(_on(), "", "and isn't touched from the other one")
	# Anything else that moves away by itself
	var one := _button("Settings")
	_move(one.get_global_rect().get_center())
	is_equal(_on(), "Settings", "what the mouse is on is touched")
	UiState.the.change({ &"error": "One line\nand another\nand a third\nand a fourth" })
	await _settle()
	is_true(_on() != "Settings", "and not once it has moved away")
	UiState.the.change({ &"error": "" })
	await _settle()

func _in_use() -> void:
	for how: String in ["a key", "a controller", "a stick"]:
		_move(_middle("Friends"))
		is_equal(_on(), "Friends", "the mouse is on it again")
		match how:
			"a key": _press_key(KEY_DOWN)
			"a controller":
				var button := InputEventJoypadButton.new()
				button.button_index = JOY_BUTTON_DPAD_DOWN
				button.pressed = true
				_send(button)
			"a stick":
				var stick := InputEventJoypadMotion.new()
				stick.axis = JOY_AXIS_LEFT_X
				stick.axis_value = 1
				_send(stick)
		await _settle()
		is_equal(_on(), "", "with %s in use, nothing is touched" % how)
	# Two fingers on a trackpad only scroll, and don't move it
	var scroll := InputEventPanGesture.new()
	scroll.position = _middle("Friends")
	scroll.delta = Vector2(0, 1)
	_send(scroll)
	is_true(ui.has_mouse, "a trackpad that scrolls counts as a mouse")
	_move(_middle("Friends"))
	for key: Key in [KEY_SHIFT, KEY_META, KEY_PRINT, KEY_VOLUMEUP]:
		_press_key(key)
		await _settle()
		is_equal(_on(), "Friends", "%s leaves the mouse where it is" % OS.get_keycode_string(key))
	_press_key(KEY_DOWN)
	# Those who go on with the mouse don't have to move it for that
	_click(_middle("Friends"), MOUSE_BUTTON_LEFT)
	await _settle()
	is_equal(ui.menu.page, &"friends", "a click opens it all the same")
	_press_key(KEY_DOWN)
	await _settle()
	_click(_middle("Back"), MOUSE_BUTTON_RIGHT)
	await _settle()
	is_equal(ui.menu.page, &"", "and a right click goes back")

func _on() -> String:
	var on := root.gui_get_hovered_control()
	return "" if not on or not on is UiButton else on.accessibility_name

func _button(words: String) -> UiButton:
	for one: UiButton in ui.find_children("*", "UiButton", true, false): if one.is_visible_in_tree() and one.accessibility_name == words: return one
	return null

func _middle(words: String) -> Vector2: return _button(words).get_global_rect().get_center()

# Like a real one, which the window hears of first
func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _move(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	_send(event)

func _click(at: Vector2, which: MouseButton) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = which
		event.pressed = is_down
		_send(event)

func _press_key(which: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = which
		event.physical_keycode = which
		event.pressed = is_down
		_send(event)

func _settle() -> void: for i in 4: await process_frame
