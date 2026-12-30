extends "res://tests/checks.gd"
# Whether the buttons of the program's first screen can be pressed with keys and controllers, but not by accident, and are in every window

const Boot := preload("res://boot/boot.gd")

# Without all it does by itself
class Screen extends Boot:
	func _ready() -> void: add_child(_buttons)

var _screen: Screen
var _pressed: Array[String] = []

func _press(event: InputEvent) -> void:
	for is_down in [true, false]:
		if event is InputEventJoypadMotion: event.axis_value = 1.0 if is_down else 0.0
		else: event.pressed = is_down
		Input.parse_input_event(event.duplicate())
		Input.flush_buffered_events()

func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	_press(event)

func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	_press(event)

func _stick() -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	_press(event)

# What gets chosen by these, one after the other
func _choose(presses: Array[Callable], choices: Array[String] = ["Yes", "No"]) -> Array[String]:
	_pressed.clear()
	var all: Dictionary[String, Callable] = {}
	for words in choices: all[words] = func() -> void: _pressed.append(words)
	_screen._offer(all)
	await process_frame
	for press in presses: press.call()
	return _pressed.duplicate()

func run() -> void:
	_screen = Screen.new()
	root.add_child(_screen)
	var south := _pad.bind(JOY_BUTTON_A)
	var enter := _key.bind(KEY_ENTER)
	is_equal(await _choose([enter]), [], "one press only shows which button it would be")
	is_equal(await _choose([south]), [], "with a controller too")
	is_equal(await _choose([enter, enter]), ["Yes"], "the next one presses it")
	is_equal(await _choose([south, south]), ["Yes"], "with a controller too")
	is_equal(await _choose([_key.bind(KEY_TAB), _key.bind(KEY_TAB), _key.bind(KEY_SPACE)]), ["No"], "Tab goes on to the next")
	is_equal(await _choose([_pad.bind(JOY_BUTTON_DPAD_RIGHT), _pad.bind(JOY_BUTTON_DPAD_RIGHT), south]), ["No"], "so does a controller")
	is_equal(await _choose([_stick, _stick, south]), ["No"], "and its stick")
	is_equal(await _choose([_key.bind(KEY_ESCAPE)]), ["No"], "Escape is the last one, which is to go on without it")
	is_equal(await _choose([_pad.bind(JOY_BUTTON_B)]), ["No"], "and so is what goes back on a controller")
	is_equal(await _choose([_pad.bind(JOY_BUTTON_B)], ["Not now"]), ["Not now"], "also if there's only one")
	is_equal(await _choose([enter, enter, south], []), [], "without any, nothing happens")
	for size: Vector2 in [Vector2(480, 360), Vector2(1280, 720), Vector2(3840, 2160)]:
		_screen.size = size
		for more: String in ["", "And why"]:
			_screen._say("What", more)
			await _choose([])
			await process_frame
			is_true(Rect2(Vector2.ZERO, size).encloses(_screen._buttons.get_rect()), "the buttons are in a window of %s" % size)
	_screen.queue_free()
