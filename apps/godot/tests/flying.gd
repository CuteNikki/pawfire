extends "res://tests/checks.gd"
# Turning flying on and off with one key, also in the middle of the fall, with the real session, world and what the interface shows.
# The server is played here: it says yes to taking off, and calls it flying until it's told that they are down.

class Listener extends Connection:
	var said := []
	# What else they said
	var all: Array[String] = []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void:
		all.append(event.type)
		if event.type == "ghost": said.append(event.duplicate(true))
	func ping() -> void: pass

const HIGH := 60.0
const FRAME := 1.0 / 60
# The most that the speed up or down may change within a frame, and the fastest anyone gets that way, in m/s
const SUDDEN := 3.5
const FASTEST := 18.5
# Falling from there takes less than this, in seconds
const FALLS := 20.0
# How fast someone goes for each way to be in the air, in m/s, and for how long each is watched and from when on, in seconds
const PACES: Dictionary[StringName, float] = { &"hover": 1.2, &"fly": 10.0, &"soar": 30.0 }
const WATCHED := 7.0
const WATCHED_FROM := 1.5
# How high that is, and how far around the middle, in metres: above most trees, and between them
const HEIGHTS: Array[float] = [22.0, 2.5]
const WIDE := 45.0
# The most that a body leans more or less on its way, in radians, how slow all of it is to look as if it stopped, in m/s, and for how
# long it may, in seconds
const LEANS := 0.25
const STILL := 0.025
const PAUSES := 0.3

var session: Session
var world: World
var bridge: SessionBridge
var game: PawfireGame
var line := Listener.new()

func run() -> void:
	session = Session.new(Storage.new("user://test-flying"), "http://127.0.0.1:1")
	root.add_child(session)
	session.connection = line
	world = World.new(session)
	bridge = SessionBridge.new(session)
	game = PawfireGame.new(session, world)
	Here.settle(await Land.found(&"small", 7))
	var fire := Here.land.fires[0]
	world.player.body.x = fire.x + 3
	world.player.body.z = fire.z + 3
	world.player.body.y = HIGH
	in_the_fall()
	unseen_in_the_fall()
	down_and_up_again()
	smoothly_up_and_down()
	onto_a_fire()
	glides_on()
	far_out()
	Ui.game = UiGame.new()
	world.player.is_playing = true
	nothing_to_sit_on()
	from_a_bench()
	never_stops()
	# Whoever arrives looks at a picture of some size
	root.add_child(world)
	signs_out_up_there()
	world.free()
	session.free()

func press() -> void: game.set_flying(not UiState.the.ghost.flying)

func answer(hidden: bool, flying: bool) -> void:
	session.updates.apply({ type = "ghost", hidden = hidden, flying = flying }, 0.0)
	world.player.flight.be_ghost(hidden, flying)

func walk(seconds: float) -> void: for i in roundi(seconds / FRAME): world.player.walk(FRAME)

func in_the_fall() -> void:
	press()
	is_equal([line.said, world.player.flight.phase], [[{ type = "ghost", flying = true }], ""], "taking off waits for the server")
	answer(false, true)
	is_equal([world.player.flight.phase, UiState.the.ghost.flying], ["up", true], "flies")
	walk(1.0)
	for time in 2:
		press()
		is_equal([world.player.flight.phase, UiState.the.ghost.flying], ["landing", false], "comes down")
		var from := world.player.body.y
		walk(0.5)
		is_true(world.player.body.y < from - 1, "falls")
		press()
		is_equal([world.player.flight.phase, UiState.the.ghost.flying], ["up", true], "caught in the middle of the fall")
		walk(1.0)
		from = world.player.body.y
		walk(1.0)
		is_near(world.player.body.y, from, "stays up there", 0.1)
	is_equal(line.said.size(), 1, "without asking the server again")

# The server still calls it flying when it answers something else on the way down
func unseen_in_the_fall() -> void:
	press()
	answer(true, true)
	is_equal([world.player.flight.phase, UiState.the.ghost], ["landing", { hidden = true, flying = false }], "still comes down, unseen")
	press()
	is_equal([world.player.flight.phase, UiState.the.ghost], ["up", { hidden = true, flying = true }], "and is caught")

func down_and_up_again() -> void:
	line.said.clear()
	press()
	walk(FALLS)
	is_equal([world.player.flight.phase, line.said], ["", [{ type = "ghost", flying = false }]], "tells the server once they are down")
	answer(true, false)
	press()
	is_equal(line.said.back(), { type = "ghost", flying = true }, "and takes off again")

func hold(action: StringName, on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = Keys.of(action) as Key
	event.keycode = event.physical_keycode
	event.pressed = on
	world.controls.input(event)

# Up, down and up again with the keys, slowly and in a hurry, and flying turned off on the way up: never as if put somewhere else
func smoothly_up_and_down() -> void:
	answer(false, true)
	for hurries: bool in [false, true]:
		world.player.body.y = HIGH
		walk(2.0)
		hold(&"run", hurries)
		var what := "in a hurry" if hurries else "at the usual speed"
		is_smooth("%s, up" % what, func() -> void: hold(&"jump", true))
		is_smooth("%s, from up to down" % what, func() -> void:
			hold(&"jump", false)
			hold(&"sink", true))
		is_smooth("%s, from down to up" % what, func() -> void:
			hold(&"sink", false)
			hold(&"jump", true))
		is_smooth("%s, turned off on the way up" % what, func() -> void:
			hold(&"jump", false)
			press())
		is_smooth("%s, caught" % what, press)
	hold(&"run", false)

# From full speed they slow down as they do when they stop up there, high up and close to the ground, and the server only hears that they
# are down once they are as slow as on foot
func glides_on() -> void:
	var player := world.player
	for high: float in [HIGH, 0.5]:
		answer(false, true)
		player.move_to(Pose.at(Vector3(0, Here.land.floor_height(0, 20) + high, 20), 0.0))
		player.flight._drift = Vector3(0, 0, -Movement.FLIGHT_FAST)
		line.said.clear()
		press()
		var before := Movement.FLIGHT_FAST
		var sudden := 0.0
		# How fast they are as the server hears that they are down
		var told := -1.0
		for i in roundi(1.0 / FRAME):
			player.walk(FRAME)
			var fast := Vector2(player.body.vx, player.body.vz).length()
			sudden = maxf(sudden, before - fast)
			if line.said and told < 0: told = fast
			before = fast
		is_true(sudden < Movement.FLIGHT_FAST * InAir.FLIGHT_EASE * FRAME * 1.2, "from %.1f m, %.1f m/s less within a frame" % [high, sudden])
		is_true(before <= Movement.RUN_SPEED + 0.01, "from %.1f m, as slow as on foot after a second" % high)
		is_equal(line.said.is_empty(), high == HIGH, "from %.1f m, down after a second or not" % high)
		is_true(told <= Movement.RUN_SPEED + 0.01, "from %.1f m, tells that they are down at %.1f m/s" % [high, told])
		walk(FALLS)
		answer(false, false)
	# Nor is anyone fast whom the server doesn't let fly anymore
	answer(false, true)
	player.move_to(Pose.at(Vector3(0, HIGH, 20), 0.0))
	player.flight._drift = Vector3(0, 0, -Movement.FLIGHT_FAST)
	press()
	answer(false, false)
	is_true(Vector2(player.body.vx, player.body.vz).length() <= Movement.RUN_SPEED + 0.01, "not once the server says that they don't fly")

# It sends them up again, as it does with everyone, and they don't hang in the flames
func onto_a_fire() -> void:
	var fire := Here.land.fires[0]
	var player := world.player
	answer(false, true)
	player.move_to(Pose.at(Vector3(fire.x, Here.land.terrain_height(fire.x, fire.z) + 6.0, fire.z), 0.0))
	Here.set_lit(0, true)
	walk(0.5)
	line.said.clear()
	press()
	var lowest := INF
	var highest := -INF
	for i in roundi(3.0 / FRAME):
		player.walk(FRAME)
		if player.flight.phase: continue
		lowest = minf(lowest, player.body.y - Here.land.terrain_height(fire.x, fire.z))
		highest = maxf(highest, player.body.y - Here.land.terrain_height(fire.x, fire.z))
	is_equal([player.flight.phase, line.said], ["", [{ type = "ghost", flying = false }]], "down on a fire is down")
	is_true(highest - lowest > 0.4 and lowest < Surfaces.FIRE_HEIGHT + 0.1, "the fire sends them up from %.2f to %.2f m" % [lowest, highest])
	answer(false, false)

# Landing where there's only the sea ends on the shore, seen from the water
func far_out() -> void:
	var player := world.player
	answer(false, true)
	for angle in 8:
		var out := Vector2.from_angle(angle * TAU / 8) * Here.land.half * 1.5
		player.move_to(Pose.at(Vector3(out.x, 5.0, out.y), 0.0))
		press()
		var body := player.body
		is_true(not Here.land.is_too_far(body.x, body.z), "on the shore")
		var eyes := player.eyes()
		var camera := eyes + Vector3(sin(world.orbit.yaw), 0.0, cos(world.orbit.yaw)) * world.orbit.distance
		var higher := Here.land.terrain_height(camera.x, camera.z) - Here.land.terrain_height(body.x, body.z)
		is_true(higher < 0.0, "the ground at the camera is %.1f m higher than where they land" % higher)
		press()

func is_smooth(what: String, does: Callable) -> void:
	var body := world.player.body
	var before := body.y
	world.player.walk(FRAME)
	var speed := (body.y - before) / FRAME
	does.call()
	var sudden := 0.0
	var fastest := 0.0
	for i in 36:
		before = body.y
		world.player.walk(FRAME)
		var now := (body.y - before) / FRAME
		sudden = maxf(sudden, absf(now - speed))
		fastest = maxf(fastest, absf(now))
		speed = now
	print("  %s: %.1f m/s more or less within a frame, %.1f m/s at most" % [what, sudden, fastest])
	is_true(sudden < SUDDEN and fastest < FASTEST, "%s: %.1f m/s more or less within a frame, %.1f m/s at most" % [what, sudden, fastest])

# Whoever sits or lies gets up as they take off, and can't do it up there, but dance
func nothing_to_sit_on() -> void:
	var fire := Here.land.fires[0]
	var player := world.player
	answer(false, false)
	for what: StringName in [&"sit", &"lie", &"sleep"]:
		player.move_to(Pose.at(Vector3(fire.x + 5, Here.land.floor_height(fire.x + 5, fire.z + 5), fire.z + 5), 0.0))
		player.emote(what)
		walk(3.0)
		is_equal(player.emote_now(), what, "%s on the ground" % what)
		press()
		answer(false, true)
		line.all.clear()
		walk(0.5)
		is_equal([player.emote_now(), line.all.count("emote")], [&"", 1], "not in the air, and tells everyone")
		player.emote(what)
		walk(0.5)
		is_equal(player.emote_now(), &"", "nor from there")
		player.emote(&"dance")
		walk(0.5)
		is_equal(player.emote_now(), &"dance", "but dances")
		press()
		walk(FALLS / 4)
		answer(false, false)

# Whoever flies off in the middle of a game gets up, or the other one would wait for them
func from_a_bench() -> void:
	answer(false, false)
	line.all.clear()
	world.table._seated = { table = 0, seat = 0 }
	press()
	answer(false, true)
	walk(0.5)
	is_equal([world.table.sits, line.all.count("get-up")], [false, 1], "gives the seat back, once")

# Somebody whose way to fly is watched, and how much of them moves
class Watched:
	var animal: Animal
	var least := INF
	var most := -INF
	var longest := 0.0
	var _rests := 0.0
	var _before: Array[Vector3] = []

	func _init(whom: Animal, style: int) -> void:
		animal = whom
		var ways := EveryWay.Fixed.new()
		ways.its_style = style
		animal._takes = ways

	func look() -> void:
		var bones := animal.figure.skeleton
		var now: Array[Vector3] = []
		for bone: int in [Bones.HEAD, Bones.LEFT_FOOT, Bones.RIGHT_FOOT, Bones.TAIL + Tail.PARTS - 1]: now.append(bones.get_bone_global_pose(bone).origin)
		for arm: Arm in [animal.left_arm, animal.right_arm]: now.append(animal.trunk.chest * arm.paw)
		least = minf(least, animal.pose.lean)
		most = maxf(most, animal.pose.lean)
		var fastest := 0.0
		for i in _before.size(): fastest = maxf(fastest, now[i].distance_to(_before[i]) / FRAME)
		_rests = _rests + FRAME if fastest < STILL and _before else 0.0
		longest = maxf(longest, _rests)
		_before = now

# Over trees and between them, in every way there is, for themselves and for others: nobody stands up in the air as if they ran into
# something, and nobody hangs there without moving
func never_stops() -> void:
	var player := world.player
	var trees := Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind in BenchmarkActor.TREES)
	trees.sort_custom(func(a: Prop, b: Prop) -> bool: return absf(Vector2(a.x, a.z).length() - WIDE) < absf(Vector2(b.x, b.z).length() - WIDE))
	var wide := Vector2(trees[0].x, trees[0].z).length()
	answer(false, true)
	player.stop_emote()
	var clock := 1e6
	for action: StringName in PACES: for style in Airs.SETS[action].size(): for high in HEIGHTS:
		var turn := Vector2(trees[0].x, trees[0].z).angle() - PACES[action] / wide * WATCHED / 2
		var other := RemoteAvatar.new({
			id = "other", name = "Other", look = session.look, pose = player.pose().to_message(), emote = null, dance = null, floatie = false, light = false,
			fishing = null, carries = null, snack = null, snowball = false,
		}, RemoteMotion.new(player.pose()))
		var both: Array[Watched] = [Watched.new(world.me.animal, style), Watched.new(other.animal, style)]
		for i in roundi(WATCHED / FRAME):
			clock += FRAME * 1000
			turn += PACES[action] / wide * FRAME
			player.body.x = cos(turn) * wide
			player.body.y = high
			player.body.z = sin(turn) * wide
			player.flight._drift = Vector3(-sin(turn), 0, cos(turn)) * PACES[action] * exp(InAir.FLIGHT_EASE * FRAME)
			player.yaw = atan2(-sin(turn), cos(turn))
			player.walk(FRAME)
			world.me.update(player.pose(), FRAME, clock, 0.0)
			if i % 3 == 0: other.motion.add(clock, MovePackets.read_moves(MovePackets.pack_moves(clock, [[1, player.pose()]])).moves[0][1])
			other.show_at(clock, clock, FRAME, 0.0, 5.0, 5.0, true, true, false)
			if i > WATCHED_FROM / FRAME: for one in both: one.look()
		for one in both:
			var what := "%s, %s at %.1f m" % ["others" if one == both[1] else "the player", Airs.SETS[action][style].get_method(), high]
			print("  %s: leans %.2f to %.2f, rests for %.2f s" % [what, one.least, one.most, one.longest])
			is_equal(one.animal._way_name, action, what)
			is_true(one.most - one.least < LEANS, "%s: leans %.2f to %.2f" % [what, one.least, one.most])
			is_true(one.longest < PAUSES, "%s: nothing moves for %.2f s" % [what, one.longest])
		other.free()

# Nobody looks after the game without their account: they come down as if they had turned it off, and everyone sees them
func signs_out_up_there() -> void:
	answer(true, true)
	world.player.body.y = HIGH
	walk(1.0)
	session.update({ reports = 3 })
	session.accounts.leave_account()
	is_equal([world.player.flight.phase, UiState.the.ghost, UiState.the.reports], ["landing", { hidden = false, flying = false }, 0], "on the way down, for everyone to see")
	walk(FALLS)
	is_equal([world.player.flight.phase, world.player.body.grounded], ["", true], "and lands")
	session.island = { size = "small", seed = 7 }
	session.handle(Stage.new(0, { code = null, name = "Everyone's camp", island = "small", seed = 7, voice = false }, session.look)._welcome(), ServerClock.here(), line.get_instance_id())
	is_equal([session.phase, world.player.is_hidden], ["playing", false], "back as a guest, whom others can play with")
