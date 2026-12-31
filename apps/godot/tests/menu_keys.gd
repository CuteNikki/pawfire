extends "res://tests/checks.gd"
# While a menu is open, nothing that's pressed makes the player's character do something as well. With a wheel open they still walk.

var session: Session
var world: World
var ui := GameUi.new()

func run() -> void:
	Ui.game = UiGame.new()
	session = Session.new(Storage.new("user://test-menu-keys"), "http://127.0.0.1:1")
	root.add_child(session)
	world = World.new(session)
	# Only for its keys
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	Here.settle(await Land.found(&"small", 7))
	world.player.move_to(Pose.at(Vector3(Here.land.spawn.x, 1.0, Here.land.spawn.z), 0.0))
	world.player.is_playing = true
	world.scene = IslandScene.new()
	root.add_child(ui)
	await process_frame
	UiState.the.change({ &"phase": &"playing" })
	_press_all("without a menu", true)
	_lets_go_of_the_stick()
	await _wakes_up()
	ui.show_page(&"list")
	_press_all("with the menu open", false)
	ui.menu.close()
	UiState.the.change({ &"asking": { about = "block", id = "someone", name = "Hazel" } })
	_press_all("with a question open", false)
	UiState.the.change({ &"asking": {} })
	ui.hud.open_wheel(&"emotes")
	_press_all("with a wheel open", true)
	ui.hud.wheel().close()
	await process_frame
	_holds_pad()
	ui.free()
	world.scene.free()
	world.free()
	session.free()

func _key(action: StringName, is_down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = Keys.of(action) as Key
	event.keycode = event.physical_keycode
	event.pressed = is_down
	world._unhandled_input(event)

func _press_all(when: String, does: bool) -> void:
	var controls := world.controls
	for action: StringName in [&"forward", &"jump", &"run", &"sink"]: _key(action, true)
	is_equal(controls.direction() != Vector2.ZERO, does, "walks %s" % when)
	is_equal(controls.runs(), does, "runs %s" % when)
	is_equal(controls.holds_lift(), does, "flies up or down %s" % when)
	is_equal([controls.take_jump(), controls.take_sink()], [does, does], "jumps and gets down %s" % when)
	for action: StringName in [&"forward", &"jump", &"run", &"sink"]: _key(action, false)
	is_equal([controls.direction(), controls.runs(), controls.holds_lift()], [Vector2.ZERO, false, false], "lets go %s" % when)
	# There's no snow in summer, which they would say
	world.me.tag.hush()
	_key(&"snowball", true)
	is_equal(world.me.tag.has_bubbles(), does, "makes a snowball %s" % when)

func _button(button: JoyButton, is_down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = is_down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# The same on a controller, whose buttons are for the chat while that's open. Then they are for playing again, but not those that closed it.
func _holds_pad() -> void:
	var controls := world.controls
	var does := func(button: JoyButton) -> Array:
		var before := world.orbit.distance
		world._look(0.1)
		var all := [controls.lift(), controls.holds_lift(), signf(roundf((world.orbit.distance - before) * 100))]
		world.orbit.distance = before
		_button(button, false)
		return all
	var playing := { JOY_BUTTON_A: [1.0, true, 0.0], JOY_BUTTON_DPAD_UP: [0.0, false, -1.0], JOY_BUTTON_DPAD_DOWN: [0.0, false, 1.0] }
	for button: JoyButton in playing:
		_button(button, true)
		is_equal([Pad.mode, does.call(button)], [&"play", playing[button]], "%d flies up, or moves the camera" % button)
		for text: String in ["", "/"]:
			ui.chat.open(text)
			_button(button, true)
			is_equal(does.call(button), [0.0, false, 0.0], "but %d not while the chat is open with '%s'" % [button, text])
			ui.chat._write({ text = "", closes = true })
	# Over a board they go from field to field, and that's all they do then
	UiState.the.change({ &"board": { looks = "board" } })
	for button: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]:
		_button(button, true)
		is_equal(Pad.way_on_board(), Pad.WAYS[Pad.BUTTONS[button]], "%d goes over the board" % button)
		is_equal(does.call(button), [0.0, false, 0.0], "and %d moves no camera then" % button)
		is_equal(Pad.way_on_board(), Vector2.ZERO, "until %d is let go of" % button)
	UiState.the.change({ &"board": { looks = "around" } })
	_button(JOY_BUTTON_DPAD_UP, true)
	is_equal([Pad.way_on_board(), does.call(JOY_BUTTON_DPAD_UP)], [Vector2.ZERO, playing[JOY_BUTTON_DPAD_UP]], "but not for who looks around")
	UiState.the.change({ &"board": {} })
	ui.chat.open()
	_button(JOY_BUTTON_B, true)
	is_equal([ui.chat.is_open, does.call(JOY_BUTTON_B)], [false, [0.0, false, 0.0]], "whoever closes the chat doesn't fly down with that")

# A thumb that is still on the stick when the menu opens doesn't walk on, but someone who writes can
func _lets_go_of_the_stick() -> void:
	var stick := world.controls.stick
	stick.set_anchors_preset(Control.PRESET_TOP_LEFT)
	stick.size = Vector2(1280, 720)
	var device := Ui.device
	Ui.device = &"touch"
	stick.is_on = true
	var down := InputEventScreenTouch.new()
	down.position = stick.size * Vector2(0.2, 0.8)
	down.pressed = true
	stick.input(down)
	var drag := InputEventScreenDrag.new()
	drag.position = down.position + Vector2(0, -80)
	stick.input(drag)
	is_equal([world.controls.direction(), world.controls.runs()], [Vector2.UP, true], "runs with the stick")
	world.controls.type()
	is_equal(world.controls.direction(), Vector2.UP, "walks on with the stick while writing")
	world.controls.let_go()
	stick.input(drag)
	is_equal([world.controls.direction(), world.controls.runs()], [Vector2.ZERO, false], "the stick is let go of")
	down.position.x += 10.0
	stick.input(down)
	drag.position = down.position + Vector2(0, -80)
	stick.input(drag)
	is_equal(world.controls.direction(), Vector2.UP, "a finger can take it again")
	world.controls.let_go()
	Ui.device = device
	stick.look_again()

# Whoever dozes off while they are away is back with the shortest tap, not only once they walk
func _wakes_up() -> void:
	var player := world.player
	session.you = "me"
	session.players = { me = { id = "me", name = "Hazel", emote = null, fishing = null, carries = null, snack = null } }
	player.set_away(true)
	# They may look for room to lie down first, for a while in each frame. All of it in one would end that while, on a busy computer.
	for i in 120:
		if player.emote_now() == &"sleep": break
		player.walk(1.0 / 60)
		await process_frame
	is_equal([player.emote_now(), session.myself().get("afk", false)], [&"sleep", true], "dozes off while away")
	_key(&"forward", true)
	player.walk(1.0 / 60)
	_key(&"forward", false)
	player.walk(1.0 / 60)
	is_equal([player.emote_now(), session.myself().get("afk", false)], [&"", false], "a short tap wakes up")
