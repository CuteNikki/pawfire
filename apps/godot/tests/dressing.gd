extends "res://tests/checks.gd"
# The page of someone's character while they play: the camera sees their face, and as much of what they wear as it can

const UPRIGHT := Vector2(390, 844)
const FLAT := Vector2(844, 390)
const WIDE := Vector2(1280, 720)
# What the page covers there: from the left, the bottom and the top, in pixels
const COVERS := { UPRIGHT: Vector3(0, 602, 0), FLAT: Vector3(420, 0, 0), WIDE: Vector3(420, 0, 0) }
# Beside logs around the fire of everyone's camp, and in the round shelter in the west: x, z, and which way they look
const BEHIND_THINGS: Array[Vector3] = [Vector3(0, 4, 0), Vector3(-5.9, -4, 0), Vector3(-5.9, -4, 0.98), Vector3(-79.92, 44.37, 2.97), Vector3(-80.57, 43.82, 1.92)]
# At a log of the same fire, where many arrive: phones find a way to show nearly all of a jacket there
const AT_A_LOG: Array[Vector3] = [Vector3(-2, -6.8, 0.8), Vector3(-2, -6.8, 5.5)]
# How far down the camera looks at most, in degrees
const FROM_ABOVE := 22
# Where in `ViewAside.BODY` what's above their feet begins, above their legs, and what belongs to their face
const FEET := 1
const LEGS := 4
const FACE := 5
# How far away from someone a friend stands in front of them, in metres
const CLOSE := 1.2

var session: Session
var world: World

func run() -> void:
	session = Session.new(Storage.new("user://test-dressing"), "http://127.0.0.1:1")
	root.add_child(session)
	world = World.new(session)
	# Always the same one, as guests begin as anyone, and the camera is further away from tall ones
	world.me.set_look(world.me.animal.look.merged({ species = "cat", hat = "none" }, true))
	Ui.game = UiGame.new()
	var size_was := Ui.size
	world.player.is_playing = true
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	for size: Vector2 in COVERS:
		world.above.set_anchors_preset(Control.PRESET_TOP_LEFT)
		world.above.size = size
		Ui.size = size
		_behind_things(size)
		if size != WIDE: _shows_jacket(size)
		_at_fires(size)
		_behind_a_friend(size)
	_beside_a_pine()
	Ui.size = size_was
	world.free()
	session.free()

func _stand(x: float, z: float, yaw: float) -> void:
	world.view.set_posing(false)
	world.player.move_to(Pose.at(Vector3(x, Here.land.floor_height(x, z), z), yaw))
	world.me.place(world.player.pose())

# As the page does it, once it's there
func _open(size: Vector2) -> void:
	# What the page before it covered, which may have been about another size
	world.view.set_covered(0, UPRIGHT.y * 0.9, 0)
	world.view.set_posing(true)
	_cover(size)

func _cover(size: Vector2) -> void: world.view.set_covered(COVERS[size].x, COVERS[size].y, COVERS[size].z)

func _camera() -> Vector3: return world.orbit.place_at(world.view.eyes(), world.orbit.yaw)
func _from_the_front() -> Vector3: return world.orbit.place_at(world.view.eyes(), world.player.yaw + MenuView.YAW, MenuView.PITCH)

# How far from there it is to the side and up, in radians
func _from_usual() -> Vector2: return Vector2(angle_difference(world.player.yaw + MenuView.YAW, world.orbit.yaw), world.orbit.pitch - MenuView.PITCH).snappedf(0.001)

func _sees_face(from: Vector3, heads := PackedVector3Array()) -> bool:
	var face := world.player.eyes()
	return not ViewAside._is_behind_fire(from, face) and ViewAside._has_room(from, face, Extras.NONE, ViewAside._gone_at(from, face)) and not ViewAside._is_behind_anyone(from, face, heads)

# How much of the rest, from the feet to the chin
func _hidden(from: Vector3) -> Array:
	var body := world.player.body
	var things := ViewAside._things_around(world.player.eyes(), OrbitCamera.FURTHEST, Extras.NONE)
	return ViewAside.BODY.map(func(part: Vector2) -> bool: return ViewAside._is_hidden(from, ViewAside.part_of(part, Vector3(body.x, body.y, body.z), world.player.eyes(), from), things, PackedVector3Array(), ViewAside._gone_at(from, world.player.eyes())))

# At the edge of a wood, with a pine to the left of the camera if it were as far away as on a phone
func _beside_a_pine() -> void:
	_stand(-34.59, 87.11, 2.76)
	_open(WIDE)
	is_equal(_from_usual(), Vector2.ZERO, "right from the front, whatever the page before it covered")

func _behind_things(size: Vector2) -> void:
	var before := 0
	var after := 0
	for at in BEHIND_THINGS:
		var what := "%d wide at (%.1f, %.1f)" % [size.x, at.x, at.y]
		_stand(at.x, at.y, at.z)
		_open(size)
		var usual := _hidden(_from_the_front())
		var seen := _hidden(_camera())
		before += usual.count(true)
		after += seen.count(true)
		is_true(_sees_face(_camera()), "%s, sees their face" % what)
		is_equal(seen.slice(FACE), [false, false, false], "%s, all of it" % what)
		var aside := absf(angle_difference(world.player.yaw, world.orbit.yaw))
		is_true(aside <= PI / 4 + 0.02 and world.orbit.pitch <= deg_to_rad(FROM_ABOVE), "%s, neither from the side nor from high up: %.0f and %.0f degrees" % [what, rad_to_deg(aside), rad_to_deg(world.orbit.pitch)])
		# Only their feet or legs aren't worth it
		if not usual.slice(LEGS if size == WIDE else FEET).has(true): is_equal(_from_usual(), Vector2.ZERO, "%s, right from the front, as ever" % what)
		else: is_true(seen.count(true) <= usual.count(true), "%s, no less of them than right from the front" % what)
		# The page may grow, or a phone be turned and back
		var there := Vector2(world.orbit.yaw, world.orbit.pitch)
		for i in 3:
			_cover(size)
			world.view.update(1.0)
			is_equal(Vector2(world.orbit.yaw, world.orbit.pitch), there, "%s, stays where it is" % what)
	is_true(after <= before if size == WIDE else after < before - 4, "%d wide, more to be seen: %d hidden, and %d straight from the front" % [size.x, after, before])

func _shows_jacket(size: Vector2) -> void:
	for at in AT_A_LOG:
		_stand(at.x, at.y, at.z)
		_open(size)
		is_true(_hidden(_from_the_front()).slice(FEET, FACE).has(true), "%d wide, the log hides some of a jacket at %.1f" % [size.x, at.z])
		is_equal(_hidden(_camera()).slice(FEET), [false, false, false, false, false, false, false], "%d wide, but not from there" % size.x)

func _at_fires(size: Vector2) -> void:
	var hidden := 0
	for i in Here.land.fires.size():
		Here.set_lit(i, true)
		var fire := Here.land.fires[i]
		for turned in 8:
			var way := turned * TAU / 8
			_stand(fire.x + sin(way) * Player.COOK_AT, fire.z + cos(way) * Player.COOK_AT, way + PI)
			_open(size)
			hidden += int(not _sees_face(_from_the_front()))
			if not _sees_face(_camera()): is_true(false, "%d wide, behind the flames at (%.0f, %.0f), from %d degrees" % [size.x, fire.x, fire.z, turned * 45])
			world.view.look_behind(true)
			world.view.look_behind(false)
			if not _sees_face(_camera()): is_true(false, "%d wide, or after a look at their back" % size.x)
	is_true(hidden > 10, "%d wide, the flames would hide %d faces" % [size.x, hidden])

# Whoever stands there when it's opened. It doesn't go after those who walk by later.
func _behind_a_friend(size: Vector2) -> void:
	var at := _meadow()
	_stand(at.x, at.y, 0.0)
	_open(size)
	is_equal(_from_usual(), Vector2.ZERO, "%d wide, right from the front where there's nobody" % size.x)
	var friend := _friend(Vector3(at.x, Here.land.floor_height(at.x, at.y + CLOSE), at.y + CLOSE))
	var heads := PackedVector3Array([friend.animal.bone_place(Animal.HEAD) * AboveWorld.HEAD_MIDDLE])
	_cover(size)
	is_true(_sees_face(_camera(), heads), "%d wide, past a friend" % size.x)
	var there := world.orbit.yaw
	is_true(absf(_from_usual().x) > 0.1, "%d wide, who is in front of them" % size.x)
	for i in 30:
		friend.position.x += 0.1
		world.view.update(1.0 / 60)
		is_equal(world.orbit.yaw, there, "%d wide, stays there while they walk" % size.x)
	_cover(size)
	is_near(world.orbit.yaw, there, "%d wide, nor does it go back and forth with them" % size.x, 0.001)
	world.others.erase("friend")
	friend.free()

# Room all around
func _meadow() -> Vector2:
	for x in range(-60, 60, 3):
		for z in range(-60, 60, 3):
			_stand(x, z, 0.0)
			if Here.land.terrain_height(x, z) < 0.3: continue
			if range(16).all(func(i: int) -> bool: return not _hidden(world.orbit.place_at(world.view.eyes(), i * TAU / 16, MenuView.PITCH, OrbitCamera.FURTHEST / 2)).has(true)): return Vector2(x, z)
	is_true(false, "there's a meadow")
	return Vector2.ZERO

func _friend(at: Vector3) -> RemoteAvatar:
	var friend := RemoteAvatar.new({ id = "friend", name = "Birch", look = world.me.animal.look, pose = Pose.at(at, 0.0).to_message(), floatie = false, light = false, fishing = null, carries = null, snack = null, snowball = false, emote = null, dance = null }, null)
	root.add_child(friend)
	world.others["friend"] = friend
	return friend
