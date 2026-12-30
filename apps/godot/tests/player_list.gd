extends "res://tests/checks.gd"
# The list of players: there while its key is held, or after a tap until the next one, on the keyboard as well as on a controller

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.game = game
	game.fill("signed-in", "playing")
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	await _settle()
	var usual: Dictionary = Settings.of(&"keys")
	await _with("Tab", _key.bind(KEY_TAB))
	Settings.change({ &"keys": Keys.pick(usual, &"players", KEY_L) }, false)
	await _with("an own key", _key.bind(KEY_L))
	Settings.change({ &"keys": usual }, false)
	await _with("a controller", _button.bind(JOY_BUTTON_BACK))
	await _focused()
	await _makes_room()
	ui.queue_free()
	await process_frame

func _with(what: String, press: Callable) -> void:
	await _tap(press)
	is_true(_is_open(), what + ": a tap leaves it open")
	is_true(not HeldMouse._needs.is_empty(), what + ": with a cursor to click on someone")
	await _tap(press)
	is_true(not _is_open(), what + ": until the next one")
	press.call(true)
	await _settle()
	is_true(_is_open(), what + ": it's there while it's held")
	await create_timer((Wheel.TAP + 50) / 1000.0).timeout
	press.call(false)
	await _settle()
	is_true(not _is_open(), what + ": and gone after that")
	await _tap(press)
	if what == "a controller": await _tap(_button.bind(JOY_BUTTON_B))
	else: await _tap(_key.bind(KEY_ESCAPE))
	is_equal([_is_open(), ui.menu.page], [false, &""], what + ": going back closes it, and opens nothing")

# Someone clicked on something in it, which gets the keys from then on
func _focused() -> void:
	ui.set_device(&"keys")
	await _tap(_key.bind(KEY_TAB))
	(UiPopover.opened.find_children("*", "UiButton", true, false)[0] as UiButton).grab_focus()
	await _tap(_key.bind(KEY_TAB))
	is_true(not _is_open(), "also closes with something in it picked")

func _makes_room() -> void:
	var opens := {
		"the chat": func() -> void: ui.chat.open(), "the menu": func() -> void: ui.show_page(&"list"), "a wheel": func() -> void: ui.hud.open_wheel(&"emotes"),
	}
	for what: String in opens:
		await _tap(_key.bind(KEY_TAB))
		is_true(_is_open(), "open before " + what)
		opens[what].call()
		await _settle()
		is_true(not _is_open(), "makes room for " + what)
		ui.chat.close()
		ui.menu.close()
		ui.hud.close_all()
		await _settle()

func _is_open() -> bool: return is_instance_valid(UiPopover.opened) and not UiPopover.opened.is_queued_for_deletion()

func _tap(press: Callable) -> void:
	press.call(true)
	await process_frame
	press.call(false)
	await _settle()

func _key(is_down: bool, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = is_down
	_send(event)

func _button(is_down: bool, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = is_down
	_send(event)

func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _settle() -> void: for i in 4: await process_frame
