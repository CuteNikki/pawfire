extends "res://tests/checks.gd"
# What a controller holds, and that nothing of it stays held once it's gone

const WHICH := 3

class Game extends UiGame:
	var talks: Array = []
	var sinks: Array = []
	var sounds: Array = []
	var jumps := 0
	var joined := 0
	func join_party(_id: String, _name: String, _look := {}) -> bool:
		joined += 1
		return true
	func jump() -> void: jumps += 1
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
	await _wheels(ui)
	await _writes(game, ui)
	await _picks_commands(ui)
	await _stops(game, ui)
	await _walks_on(ui)
	await _crouches(game, ui)
	ui.free()

# The buttons with arrows point at everything in a wheel that can be picked, however many there are
func _wheels(ui: GameUi) -> void:
	const WAYS: Array[JoyButton] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]
	var press := func(button: JoyButton) -> void: for is_down: bool in [true, false]: _button(WHICH, button, is_down)
	ui.hud.open_wheel(&"emotes")
	var wheel := ui.hud.wheel()
	for count in range(2, 10): for off: int in [-1, 0, count - 1]:
		wheel.entries = range(count).map(func(i: int) -> Dictionary: return Wheels.slice(str(i), str(i), &"hand", i == off))
		var reached: Array[int] = [-1]
		for at in reached:
			for button in WAYS:
				wheel._pointed = at
				press.call(button)
				if wheel._pointed not in reached: reached.append(wheel._pointed)
		reached.sort()
		is_equal(reached, [-1] + range(count).filter(func(i: int) -> bool: return i != off), "all of %d, without number %d" % [count, off])
	wheel.entries = range(4).map(func(i: int) -> Dictionary: return Wheels.slice(str(i), str(i), &"hand"))
	for i in 4:
		wheel._pointed = -1
		press.call(WAYS[i])
		is_equal(wheel._pointed, i, "with four, each arrow has its own")
		press.call(WAYS[i])
		is_equal(wheel._pointed, i, "and stays there")
		press.call(WAYS[(i + 2) % 4])
		is_equal(wheel._pointed, (i + 2) % 4, "and across it's the other side")
	wheel.close()
	await process_frame

class Run extends Benchmark:
	var did: Array[String] = []
	func _enter_tree() -> void: pass
	func stop() -> void: did.append("stop")
	func start() -> void: did.append("start")
	func close() -> void: did.append("close")

# There's a way out of the benchmark, before it, while it runs and after it
func _stops(game: Game, ui: GameUi) -> void:
	var benchmark := Run.new()
	benchmark.page.props = { &"benchmark": benchmark }
	ui.add_child(benchmark.page)
	ui.instead = benchmark.page
	await process_frame
	for button: JoyButton in [JOY_BUTTON_B, JOY_BUTTON_START]: for is_down: bool in [true, false]: _button(WHICH, button, is_down)
	is_equal(benchmark.did, ["close", "close"], "back to the game from its first page")
	benchmark.did.clear()
	Menu.first_in(benchmark.page).grab_focus()
	_button(WHICH, JOY_BUTTON_A, true)
	is_equal(benchmark.did, ["start"], "begins")
	# With the button still held
	ui.instead = null
	benchmark.state = &"running"
	benchmark.did.clear()
	game.jumps = 0
	_button(WHICH, JOY_BUTTON_A, false)
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_X]: for is_down: bool in [true, false]: _button(WHICH, button, is_down)
	is_equal([benchmark.did, game.jumps, ui.menu.page, Pad.held.values().has(true)], [[], 0, &"", false], "nothing else gets to the game")
	for button: JoyButton in [JOY_BUTTON_B, JOY_BUTTON_START]: for is_down: bool in [true, false]: _button(WHICH, button, is_down)
	is_equal([benchmark.did, ui.menu.page], [["stop", "stop"], &""], "it stops")
	benchmark.page.free()
	benchmark.free()
	await process_frame

# The stick was for walking when a menu came up
func _walks_on(ui: GameUi) -> void:
	const LONG := 1.0
	var pad := ui._pad
	pad._go(null, Vector2.ZERO, LONG)
	UiState.the.change({ &"phase": &"menu" })
	for i in 4: await process_frame
	root.gui_release_focus()
	for i in 3: pad._go(ui.layer(), Vector2.DOWN, LONG)
	is_true(root.gui_get_focus_owner() == null, "it doesn't go through that")
	pad._go(ui.layer(), Vector2.ZERO, LONG)
	pad._go(ui.layer(), Vector2.DOWN, LONG)
	is_true(root.gui_get_focus_owner() != null, "but does once it was let go of")
	UiState.the.change({ &"phase": &"playing" })
	for i in 4: await process_frame

# The same button gets down and joins a party, and an invitation comes at any time
func _crouches(game: Game, ui: GameUi) -> void:
	UiState.the.change({ &"party": {}, &"neighbor": {}, &"party_invites": [{ id = "a", name = "Mochi", look = {} }] })
	for i in 4: await process_frame
	game.sinks.clear()
	for is_down: bool in [true, false]: _button(WHICH, JOY_BUTTON_B, is_down)
	is_equal([game.joined, game.sinks], [0, [true, false]], "whoever wanted down gets down")
	await create_timer(KeyTurns.PAUSE * 1.2 / 1000).timeout
	for is_down: bool in [true, false]: _button(WHICH, JOY_BUTTON_B, is_down)
	is_equal([game.joined, game.sinks.size()], [1, 2], "and joins once they have seen it")
	UiState.the.change({ &"party_invites": [] })
	await process_frame

# With the chat open all buttons are for that, while the stick still walks
func _writes(game: Game, ui: GameUi) -> void:
	ui.chat.open()
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_BACK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT]: for is_down: bool in [true, false]: _button(WHICH, button, is_down)
	await process_frame
	is_equal([game.jumps, ui.hud.has_wheel(), UiPopover.opened, ui.chat.is_open], [0, false, null, true], "nothing happens behind the chat")
	is_equal([ui.layer(), Pad.mode], [null, &"play"], "whoever writes can walk on")
	game.talks.clear()
	UiState.the.change({ &"channels": UiState.the.channels.merged({ &"near": { &"is_connected": true, &"is_on": false, &"listens_only": false } }, true) })
	for by: float in [1.0, 0.0]:
		_push(WHICH, JOY_AXIS_TRIGGER_LEFT, by)
		await process_frame
		await process_frame
	for is_down: bool in [true, false]: _button(WHICH, JOY_BUTTON_DPAD_LEFT, is_down)
	is_equal(game.talks, [[&"near", true], [&"near", false], [&"party", true], [&"party", false]], "and can talk to both meanwhile")
	_button(WHICH, JOY_BUTTON_B, true)
	_button(WHICH, JOY_BUTTON_B, false)
	is_equal([ui.chat.is_open, game.sinks.size()], [false, 2], "and it closes")
	_button(WHICH, JOY_BUTTON_A, true)
	is_equal(game.jumps, 1, "then they jump again")
	_button(WHICH, JOY_BUTTON_A, false)
	# Next to the menu that the game opens with, where there's nobody to walk
	UiState.the.change({ &"phase": &"menu" })
	ui.chat.open()
	is_equal(ui.layer(), ui.chat, "at home it's what the buttons are for")
	UiState.the.change({ &"asking": { about = "block", id = "someone", name = "Hazel" } })
	for left: Array in [[false, true], [false, false]]:
		_button(WHICH, JOY_BUTTON_B, true)
		_button(WHICH, JOY_BUTTON_B, false)
		is_equal([not UiState.the.asking.is_empty(), ui.chat.is_open], left, "what's on top closes first")
	UiState.the.change({ &"phase": &"playing" })

# Through what's suggested, as with the arrows, Enter and Escape
func _picks_commands(ui: GameUi) -> void:
	var press := func(button: JoyButton) -> void:
		for is_down: bool in [true, false]: _button(WHICH, button, is_down)
		await process_frame
	var picked := func() -> String:
		var found := ui.chat._suggested()
		return found[ui.chat._highlighted(found)].title if found else ""
	ui.chat.open("/help")
	await process_frame
	is_equal(ui.layer(), null, "they can still walk")
	await press.call(JOY_BUTTON_DPAD_DOWN)
	is_equal(picked.call(), "Fun", "down")
	await press.call(JOY_BUTTON_DPAD_UP)
	is_equal(picked.call(), "People", "and up")
	await press.call(JOY_BUTTON_DPAD_DOWN)
	await press.call(JOY_BUTTON_A)
	is_equal(ui.chat._text, "/help fun", "into a group")
	await press.call(JOY_BUTTON_B)
	is_equal([ui.chat._text, ui.chat.is_open], ["/help", true], "and back")
	ui.chat._write({ text = "/help roll", closes = false })
	await press.call(JOY_BUTTON_A)
	is_equal([ui.chat._text, ui.chat.is_open], ["/roll ", true], "it's written first")
	await press.call(JOY_BUTTON_A)
	is_equal([ui.chat._text, ui.chat.is_open], ["", false], "and then sent")
	ui.chat.open("/wea")
	await press.call(JOY_BUTTON_B)
	is_equal([ui.chat._text, ui.chat._suggested(), ui.chat.is_open], ["/wea", [], true], "out of the suggestions")
	await press.call(JOY_BUTTON_A)
	is_equal([ui.chat._text, ui.chat.is_open], ["/wea", true], "it's for typing then")
	await press.call(JOY_BUTTON_B)
	is_equal(ui.chat.is_open, false, "and out of the chat")
	# Held, it goes on by itself, as in a list
	ui.chat.open("/")
	await process_frame
	var at := func() -> int: return ui.chat._highlighted(ui.chat._suggested())
	const HOLDS := PadInput.FIRST + PadInput.NEXT * 4
	_button(WHICH, JOY_BUTTON_DPAD_DOWN, true)
	is_equal(at.call(), 1, "one step at first")
	await create_timer(HOLDS).timeout
	var reached: int = at.call()
	is_true(reached >= 4, "%d steps while it's held" % reached)
	_button(WHICH, JOY_BUTTON_DPAD_DOWN, false)
	await create_timer(HOLDS).timeout
	is_equal(at.call(), reached, "none after it")
	_button(WHICH, JOY_BUTTON_DPAD_UP, true)
	await create_timer(HOLDS).timeout
	is_true(at.call() <= reached - 4, "and back up")
	ui.chat._write({ text = "", closes = true })
	await create_timer(HOLDS).timeout
	ui.chat.open("/")
	await create_timer(HOLDS).timeout
	is_equal(at.call(), 0, "whoever still holds it when the chat opens again has to press it anew")
	_button(WHICH, JOY_BUTTON_DPAD_UP, false)
	ui.chat._write({ text = "", closes = true })
	# With a keyboard on the screen, the stick goes through them as well
	ui.chat.open("/help")
	ui._pad._move(ui.chat, Vector2.DOWN)
	is_equal(picked.call(), "Fun", "with the stick")
	ui.chat._write({ text = "", closes = true })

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
	await process_frame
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
