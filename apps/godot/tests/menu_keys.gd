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
	ui.show_page(&"list")
	_press_all("with the menu open", false)
	ui.menu.close()
	UiState.the.change({ &"asking": { about = "block", id = "someone", name = "Hazel" } })
	_press_all("with a question open", false)
	UiState.the.change({ &"asking": {} })
	ui.hud.open_wheel(&"emotes")
	_press_all("with a wheel open", true)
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
