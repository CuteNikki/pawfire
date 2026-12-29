extends "res://tests/checks.gd"
# What a controller holds, and that nothing of it stays held once it's gone

const WHICH := 3

class Game extends UiGame:
	var talks: Array = []
	var sinks: Array = []
	var sounds: Array = []
	func press_talk(channel: StringName, is_down: bool) -> void: talks.append([channel, is_down])
	func play_sound(sound: StringName) -> void: sounds.append(sound)
	func sink(is_down: bool) -> void: sinks.append(is_down)

func _button(which: int, button: JoyButton, is_down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = which
	event.button_index = button
	event.pressed = is_down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _push(which: int, axis: JoyAxis, by: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = which
	event.axis = axis
	event.axis_value = by
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _slides() -> void:
	var slider := HSlider.new()
	slider.max_value = 360
	is_equal([PadInput.slides(slider, false), PadInput.slides(slider, true)], [1, 9], "through all colors in a few seconds, or one at a time")
	slider.max_value = 100
	slider.step = 5
	is_equal([PadInput.slides(slider, false), PadInput.slides(slider, true)], [5, 5], "a few steps are never skipped")
	slider.free()

func run() -> void:
	var game := Game.new()
	Ui.game = game
	_slides()
	var ui := GameUi.new()
	root.add_child(ui)
	await process_frame
	UiState.the.change({ &"phase": &"playing", &"channels": UiState.the.channels.merged({ &"party": { &"is_connected": true, &"is_on": false, &"listens_only": false } }, true) })
	is_true(not UiState.the.is_in_menu(), "someone plays")
	Input.joy_connection_changed.emit(WHICH, true)
	_push(WHICH, JOY_AXIS_LEFT_Y, -1.0)
	_button(WHICH, JOY_BUTTON_DPAD_LEFT, true)
	_button(WHICH, JOY_BUTTON_B, true)
	Pad.walk = Vector2.UP
	Pad.look = Vector2.RIGHT
	is_equal([game.talks, game.sinks], [[[&"party", true]], [true]], "talks and gets down while the buttons are held")
	Input.joy_connection_changed.emit(WHICH + 1, false)
	is_equal([game.talks.size(), Pad.walk], [1, Vector2.UP], "another controller doesn't matter")
	Input.joy_connection_changed.emit(WHICH, false)
	is_equal([game.talks.back(), game.sinks.back()], [[&"party", false], false], "nobody is heard, or stays down, with an empty battery")
	is_equal([Pad.walk, Pad.look], [Vector2.ZERO, Vector2.ZERO], "nor walks on")
	is_true(not Pad.held.values().has(true), "nothing is held")
	_button(WHICH, JOY_BUTTON_LEFT_SHOULDER, true)
	is_true(ui.hud.has_wheel(), "a wheel opens")
	Input.joy_connection_changed.emit(WHICH, false)
	await process_frame
	is_true(not ui.hud.has_wheel(), "and is closed without picking anything")
	await _sounds(game, ui)
	ui.free()

func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event

# What opens and closes by a key is heard as well as with the mouse
func _sounds(game: Game, ui: GameUi) -> void:
	game.sounds.clear()
	ui.chat.open()
	ui.chat.close()
	is_equal(game.sounds, [&"open", &"close"], "the chat opens and closes")
	ui.chat.open("hi")
	ui.chat._submit()
	is_equal([game.sounds, ui.chat.is_open], [[&"open", &"close", &"open"], false], "whoever sends something only hears that")
	game.sounds.clear()
	var wheel := Wheel.new()
	wheel.entries = Wheels.emotes()
	root.add_child(wheel)
	wheel._hear_key(_key(KEY_3))
	is_equal(game.sounds, [&"open", &"click"], "into a group")
	wheel._hear_key(_key(KEY_ESCAPE))
	is_equal(game.sounds, [&"open", &"click", &"click"], "and back out")
	wheel.free()
	await process_frame
