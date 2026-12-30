extends "res://tests/checks.gd"
# Everything a session can tell the server, for the server's own parser to read: see tools/compare/run-session.ts

class Listener extends Connection:
	var said := []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void: said.append(event.duplicate(true))

func run() -> void:
	var session := Session.new(Storage.new("user://test-messages"), "http://127.0.0.1:1")
	root.add_child(session)
	var line := Listener.new()
	session.connection = line
	session.lobby.connection = line
	session.phase = "playing"
	session.my_name = "  Ada\n"
	session.you = "me"
	var pose := Pose.at(Vector3(1.23456, 0.5, -3), 2.5, 1.2)
	session.pose_now = func() -> Pose: return pose
	var player := { id = "me", number = 0.0, name = "Ada", look = session.look, pose = pose.to_message(), isOwner = true, role = "developer", emote = null, dance = null, floatie = false, light = false, fishing = null, carries = null, snack = null, snowball = false }
	session.players = { me = player }
	session.updates.set_table(0, TableRules.empty_table("chess").merged({ seats = ["me", "x"], moves = [] }, true))
	var says := line.said
	says.append(session.hello(true, { code = "BCDFGH", name = "" }))
	says.append(session.hello(false, {}))
	says.append(session.lobby.hello())
	session.tell_pose(pose, true)
	pose.flies = true
	session.tell_pose(pose, true)
	session.emote("dance", 4294967295)
	session.emote("openArms", -1, "x")
	session.stop_emote()
	session.touch("hug", "x", 3)
	session.show_look()
	session.set_floatie(true)
	session.set_light(false)
	session.change_details(Camps.EVERYONES_CAMP.merged({ code = "BCDFGH", size = 12, tags = ["quiet"] }, true))
	for change: Dictionary in [{ hour = 18.5 }, { moves = false }, { zone = "Europe/Berlin" }]: session.change_time(change)
	for change: String in Weather.WEATHERS + ["stop", "go", "aurora"]: session.change_weather(change)
	for change: String in Season.SEASONS + ["stop", "go"]: session.change_season(change)
	for change: Dictionary in [{ rule = "dayMinutes", value = 40 }, { rule = "timeCycle", value = false }, { rule = "auroras", value = "always" }]: session.change_rule(change)
	session.cast(1, 2)
	session.reel()
	session.release(1, 2)
	session.cook("catch")
	session.cook("corn")
	session.kindle()
	session.take_off()
	session.eat()
	session.offer("x")
	session.accept("x")
	session.make_snowball()
	session.throw_snowball(Vector3.ONE, Vector3(1, 2, 3))
	session.hit("x")
	session.sit_down(1, 0, "checkers")
	session.play({ from = 12, to = 28 })
	session.play({ from = 52, to = 60, into = "q" })
	session.give_up()
	session.want_game("chess")
	session.get_up()
	session.respawn()
	session.tell_awake()
	session.say("hello")
	session.say("psst", "x")
	session.say_action("looks at the stars")
	session.roll("dice")
	session.roll("coin")
	session.set_afk(true)
	session.say_to_friend("hey", "f")
	session.say_to_party("hey all")
	session.set_hidden(true)
	session.set_flying(true)
	session.go_to("x")
	session.bring("x")
	session.look_into("r")
	session.announce("Hello everyone")
	says.append({ type = "ping" })
	var types := {}
	for event: Dictionary in says: types[event.type] = true
	for type in Protocol.CLIENT_EVENTS: is_true(types.has(type), "a session says '%s'" % type)
	var file := FileAccess.open("res://build/compare/messages.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(says))
	file.close()
	session.free()
