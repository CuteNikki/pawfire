extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/first_press.gd: what begins the game in a browser, and that the
# menu hears nothing of it

# Stands for the menu, which is there before
class Below extends Node:
	var heard: Array[InputEvent] = []
	func _input(event: InputEvent) -> void: heard.append(event)

var below := Below.new()

func run() -> void:
	root.add_child(below)
	await begins(key(KEY_SPACE), true, "Space")
	await begins(key(KEY_SHIFT), true, "Shift")
	await begins(key(KEY_ESCAPE), false, "Escape, which browsers don't count")
	await begins(key(KEY_CTRL), false, "Ctrl")
	await begins(key(KEY_TAB, true), false, "Alt and Tab")
	await begins(key(KEY_VOLUMEUP), false, "How loud the computer is")
	await begins(key(KEY_F11), false, "F11", true)
	await begins(mouse(MOUSE_BUTTON_LEFT), true, "A click")
	await begins(mouse(MOUSE_BUTTON_WHEEL_DOWN), false, "The wheel")
	await begins(mouse(MOUSE_BUTTON_LEFT, InputEvent.DEVICE_ID_EMULATION), false, "The mouse that Godot makes of a finger")
	await begins(InputEventMouseMotion.new(), false, "Moving the mouse")
	await begins(finger(true), false, "A finger that comes down")
	await begins(finger(false), true, "A finger that's lifted")
	await begins(finger(false, true), false, "A finger that the browser took away")
	var button := InputEventJoypadButton.new()
	button.pressed = true
	await begins(button, true, "A controller's button")
	await begins(InputEventJoypadMotion.new(), false, "A controller's stick")

func begins(event: InputEvent, does: bool, what: String, is_passed_on := false) -> void:
	var press := FirstPress.new()
	var came := [false]
	press.came.connect(func() -> void: came[0] = true)
	root.add_child(press)
	below.heard.clear()
	root.push_input(event)
	await process_frame
	is_true(came[0] == does, "%s %s" % [what, "begins it" if does else "doesn't begin it"])
	is_true(below.heard.is_empty() != is_passed_on, "%s: the menu %s it" % [what, "hears" if is_passed_on else "doesn't hear"])
	press.free()

static func key(code: Key, has_alt := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.alt_pressed = has_alt
	event.pressed = true
	return event

static func mouse(button: MouseButton, device := 0) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.device = device
	event.pressed = true
	return event

static func finger(is_down: bool, is_canceled := false) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.pressed = is_down
	event.canceled = is_canceled
	return event
