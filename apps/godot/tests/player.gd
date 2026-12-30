extends "res://tests/checks.gd"
# What the player does on the first island, frame by frame, with someone else beside them: what they say to the server, and what they stop
# doing once they are somewhere else

const FRAME := 1.0 / 60
const FIRST := "ann"
# How long a remark from the water can stay after that, in frames
const SOON := 3

class Listener extends Connection:
	var sent: Array[Dictionary] = []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void: sent.append(event)
	func ping() -> void: pass

var session: Session
var world: World
var line := Listener.new()

func run() -> void:
	session = Session.new(Storage.new("user://test-player"), "http://127.0.0.1:1")
	root.add_child(session)
	session.process_mode = Node.PROCESS_MODE_DISABLED
	session.connection = line
	Ui.game = UiGame.new()
	world = World.new(session)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await world.travel(Land.HUB_SIZE, Land.HUB_SEED)
	world.player.is_playing = true
	_goes_back_to_the_fire()
	_is_brought()
	_gets_out_of_the_water()
	world.free()
	session.free()

func _sent() -> Array:
	var all := line.sent.map(func(event: Dictionary) -> String: return event.type)
	line.sent.clear()
	return all

func _pose_at(at: Vector3) -> Dictionary: return { x = at.x, y = at.y, z = at.z, yaw = 0.0, speed = 0.0, grounded = true }

func _hears(event: Dictionary) -> void:
	session.updates.apply(event, 0.0)
	session.heard.emit(event, 0.0)

func _by_the_fire(away: float) -> Vector3:
	var fire := Here.land.fires[0]
	return Vector3(fire.x + away, Here.land.floor_height(fire.x + away, fire.z), fire.z)

# Nobody ends up on the ground at the fire still sitting, wherever they were
func _goes_back_to_the_fire() -> void:
	var player := world.player
	for how: StringName in [&"sit", &"lie", &"dance"]:
		player.move_to(Pose.at(_by_the_fire(20.0), 0.0))
		player.act(how, Choreography.new(3, 0) if how == &"dance" else null)
		is_equal(player.emote_now(), how, "%s: before" % how)
		_sent()
		world.respawn()
		is_equal(player.emote_now(), &"", "%s: they get up" % how)
		is_equal(_sent().back(), "respawn", "%s: and the server hears where they want to go last" % how)
	# At a table
	session.you = FIRST
	_hears({ type = "table", table = 0, state = TableRules.empty_table("ticTacToe").merged({ seats = [FIRST, null] }, true) })
	is_true(world.table.sits, "sits at a table")
	player.act(&"sit")
	_sent()
	world.respawn()
	is_true(not world.table.sits and not player.emote_now(), "gets up from there")
	is_true("get-up" in _sent(), "which the server hears")
	_hears({ type = "table", table = 0, state = TableRules.empty_table("ticTacToe") })

# The same for whoever is brought to someone, but not for a small correction
func _is_brought() -> void:
	var player := world.player
	player.move_to(Pose.at(_by_the_fire(6.0), 0.0))
	player.act(&"sit")
	_hears({ type = "correct", pose = _pose_at(_by_the_fire(6.5)) })
	is_equal(player.emote_now(), &"sit", "goes on sitting after a small correction")
	_hears({ type = "correct", pose = _pose_at(_by_the_fire(7.0)), by = "Dev", look = session.look })
	is_equal(player.emote_now(), &"", "gets up when someone brings them")

# Being told to swim back ends with being back, and not with a jump
func _gets_out_of_the_water() -> void:
	var player := world.player
	var swimming := world.me.animal.swimming
	var deep := _by_the_fire(0.0)
	while not Movement.is_deep_at(Here.land, deep.x, -Movement.SWIM_DEPTH, deep.z): deep.x += 1.0
	deep.y = -Movement.SWIM_DEPTH
	player.move_to(Pose.at(deep, 0.0))
	swimming.time = Swimming.TIRES + 0.1
	player.water.swim()
	is_true(world.me.tag.has_bubbles(), "is told to swim back")
	player.body.grounded = false
	player.water.swim()
	is_true(world.me.tag.has_bubbles(), "still while they jump")
	player.move_to(Pose.at(_by_the_fire(6.0), 0.0))
	for i in SOON: player.walk(FRAME)
	is_true(not world.me.tag.has_bubbles(), "but not on land")
	world.me.warn("Something else", 4.0)
	for i in SOON: player.walk(FRAME)
	is_true(world.me.tag.has_bubbles(), "where other things stay")
	world.me.tag.hush()
	swimming.rest()
