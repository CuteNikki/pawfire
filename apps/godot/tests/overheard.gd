extends "res://tests/checks.gd"
# What the real world makes of what the server says and of what feet do on the real first island: which sounds are heard, and when

const ANN := "ann"
const BEN := "ben"
const FRAME := 1.0 / 60
const STEPS: Array[StringName] = [&"dirt", &"grass", &"sand", &"wet_sand", &"wood", &"stone", &"snow"]

var session: Session
var world: World
var heard: Array[StringName] = []

func run() -> void:
	session = Session.new(Storage.new("user://test-overheard"), "http://127.0.0.1:1")
	root.add_child(session)
	world = World.new(session)
	root.add_child(world)
	await world.travel(Land.HUB_SIZE, Land.HUB_SEED)
	session.you = ANN
	Sounds.the().played.connect(func(name: StringName, _volume: float, _pitch: float, _place: Variant) -> void: heard.append(name))
	await jumps()
	await arrives()
	await someone_comes()
	await sits_down()
	await a_game_ends()
	await leaves()
	world.free()
	session.free()

# What was heard since the last time. The same sound has to wait for a moment until it's heard again.
func since() -> Array[StringName]:
	var all := heard.duplicate()
	heard.clear()
	await create_timer(0.04).timeout
	return all

func say(event: Dictionary) -> void:
	session.updates.apply(event, 0.0)
	session.heard.emit(event, 0.0)

func pose_at(at: Vector3) -> Dictionary: return { x = at.x, y = at.y, z = at.z, yaw = 0.0, speed = 0.0, grounded = true, low = 0 }

# Out of the water it's the water that is heard, also when they have left it by the time they are seen to jump
func jumps() -> void:
	var land := Here.land
	var fire := Vector3(land.fires[0].x + 3, 0, land.fires[0].z)
	fire.y = land.terrain_height(fire.x, fire.z)
	var water := fire
	while land.terrain_height(water.x, water.z) > -0.3: water.x += 0.5
	water.y = -0.3
	for one: Array in [[fire, &"jump"], [water, &"wade"]]:
		world.player.body.x = one[0].x
		world.player.body.z = one[0].z
		Sounds.listen(one[0], 0.0)
		await since()
		var pose := Pose.new()
		pose.x = one[0].x
		pose.y = one[0].y + 0.4
		pose.z = one[0].z
		world.heaven.feet.jumped.emit(ANN, pose, one[0])
		is_equal(await since(), [one[1]], "a jump from %.1f m" % one[0].y)

# Put somewhere else far away
func arrives() -> void:
	var fire := Here.land.fires[0]
	var there := Vector3(fire.x - 3, 0, fire.z)
	there.y = Here.land.terrain_height(there.x, there.z)
	world.player.body.x = there.x + 30
	world.player.body.z = there.z
	await since()
	say({ type = "correct", pose = pose_at(there) })
	var all := await since()
	is_true(&"clothes" in all and all.size() == 2, "their clothes and their paws are heard: %s" % [all])
	say({ type = "correct", pose = pose_at(there + Vector3(0.5, 0, 0)) })
	is_equal(await since(), [], "but not for a small step aside")

# Those who come grow. Not in the fire, which is on the other side.
func someone_comes() -> void:
	var at := world.player.body.place() - Vector3(2, 0, 0)
	say({ type = "joined", player = {
		id = BEN, number = 1, name = "Ben", look = Looks.random_look(PawRandom.new(7).next), pose = pose_at(at), floatie = false, light = false,
		fishing = null, carries = null, snack = null, snowball = false, emote = null, afk = false,
	} })
	var ben: RemoteAvatar = world.others[BEN]
	is_true(ben.scale.x < 0.1, "someone who comes begins small")
	await create_timer(RemoteAvatar.COMES + 0.2).timeout
	is_near(ben.scale.x, 1.0, "and grows", 0.0001)

# Nobody listens closely to those who only stand around, but sitting down is heard once they're on the ground
func sits_down() -> void:
	var ben: RemoteAvatar = world.others[BEN]
	ben.animal.set_look(ben.animal.look.merged({ neck = "none" }, true))
	Sounds.listen(ben.at(), 0.0)
	await create_timer(0.5).timeout
	is_true(ben.audible.is_quiet, "whoever stands around is quiet")
	await since()
	say({ type = "emote", id = BEN, emote = "sit", dance = null })
	await create_timer(0.3).timeout
	is_equal((await since()).filter(func(name: StringName) -> bool: return name in STEPS), [], "nothing touches the ground yet")
	await create_timer(0.5).timeout
	is_equal((await since()).filter(func(name: StringName) -> bool: return name in STEPS).size(), 1, "it's heard once they sit")

# The last piece is put down before it's over
func a_game_ends() -> void:
	var boards := world.scene.boards
	is_true(boards.views.size() > 0, "there are tables")
	var state := TableRules.empty_table("ticTacToe").merged({ seats = [ANN, BEN], moves = [0, 3, 1, 4].map(func(to: int) -> Dictionary: return { from = null, to = to }) }, true)
	for one: Array in [["played", 0, &"won"], ["played", 1, &"over"], ["left", 0, &"over"], ["slow", 1, &"over"]]:
		say({ type = "table", table = 0, state = state.merged({ moves = null }, true) })
		say({ type = "table", table = 0, state = state })
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.position = boards.views[0].middle() + Vector3(0, 2, 2)
		for i in 120: boards.update(FRAME, camera)
		await since()
		if one[0] == "played": say({ type = "played", table = 0, move = { from = null, to = 2 }, until = 0 })
		var now: Dictionary = session.tables[0].state
		var seats: Array = [ANN, null] if one[0] == "left" else ([null, BEN] if one[0] == "slow" else [ANN, BEN])
		say({ type = "table", table = 0, state = now.merged({ seats = seats, ended = { winner = one[1], how = one[0] } }, true) })
		if one[0] == "played": is_true(not one[2] in heard, "%s: nothing while the last piece is in the air" % one[2])
		for i in 60: boards.update(FRAME, camera)
		is_equal(await since(), [&"wood", one[2]] if one[0] == "played" else [one[2]], "%s, %d wins" % [one[0], one[1]])
		camera.free()

# Out of the middle of everything, back to the menu
func leaves() -> void:
	session.was_you = ""
	session.players[ANN] = { id = ANN, look = Looks.random_look(PawRandom.new(7).next), pose = pose_at(world.player.body.place()), emote = null, fishing = null, carries = null, snack = null }
	world.news._be_welcomed({ players = [], tables = [] })
	world.listening.update(1.0)
	# A new character has either of the two
	world.me.lamp.kind = &"lantern"
	world.me.lamp.on = true
	world.me.angler.phase = &"wait"
	world.me.animal.has_floatie = true
	world.me.place(world.player.pose())
	world.listening.update(1.0)
	await create_timer(0.3).timeout
	is_true(&"lantern" in await since(), "a lantern is lit")
	world.stop()
	for i in 3:
		world.listening.update(1.0)
		await create_timer(0.1).timeout
	is_equal(await since(), [], "nothing is heard to end when they leave")
