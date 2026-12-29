extends "res://tests/checks.gd"
# Whether others grow when they come and shrink when they leave, around where they stand

const FRAME := 1.0 / 60
const SPOT := Vector2(12, -7)

var _at := Vector3.ZERO

func run() -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	_at = Vector3(SPOT.x, Here.land.terrain_height(SPOT.x, SPOT.y), SPOT.y)
	_moves_all_the_time()
	var one := _somebody()
	var tag := one.label_spot().y - _at.y
	one.come()
	is_true(_big(one) < 0.05, "nothing is there from one frame to the next")
	var last := _big(one)
	var most := 0.0
	var highest := 0.0
	var began := Time.get_ticks_msec()
	while _big(one) < 1.0 and Time.get_ticks_msec() - began < 2000:
		await process_frame
		most = maxf(most, one.to_global(one.at()).distance_to(_at))
		is_true(_big(one) >= last, "they only grow")
		highest = maxf(highest, absf(one.label_spot().y - _at.y - tag * _big(one)))
		last = _big(one)
	is_near(_big(one), 1.0, "all of them is there", 0.0001)
	is_true(one.transform.is_equal_approx(Transform3D.IDENTITY), "and right where they are")
	is_true(most < 0.001, "with their feet where they were, off by %.4f m" % most)
	is_true(highest < 0.01, "their name stays right above them, off by %.4f m" % highest)
	is_near(one.label_spot().y - _at.y, tag, "and ends where it was", 0.0001)
	one.leave()
	await create_timer(RemoteAvatar.LEAVES * 0.8).timeout
	is_true(_big(one) < 0.9, "they get smaller")
	await create_timer(RemoteAvatar.LEAVES).timeout
	is_true(not is_instance_valid(one), "and are gone")

func _somebody() -> RemoteAvatar:
	var look := Looks.random_look(PawRandom.new(7).next)
	var pose := { x = _at.x, y = _at.y, z = _at.z, yaw = 0.0, speed = 0.0, grounded = true, low = 0 }
	var one := RemoteAvatar.new({
		id = "ben", name = "Ben", look = look, pose = pose, floatie = false, light = false, fishing = null, carries = null, snack = null,
		snowball = false, emote = null,
	}, RemoteMotion.new(Pose.from(pose), "ben", look.species))
	root.add_child(one)
	return one

# Whoever only stands there may wait for a moment until they move again, whoever dances only as long as nobody sees or hears that, and not
# whoever sits down or only just comes
func _moves_all_the_time() -> void:
	const SECONDS := 2.0
	# In the game that's when they begin, as they wait until they are there
	const FIRST := 0.1
	# What `RemoteAvatar.IN_TIME` is for the most patient of them
	const IN_A_SECOND := 24
	var one := _somebody()
	var all := roundi(SECONDS / FRAME)
	_shown(one, SECONDS, true)
	is_true(_shown(one, SECONDS, true) < all, "nobody who stands there needs every frame")
	one.come()
	is_equal(_shown(one, RemoteAvatar.COMES, true), roundi(RemoteAvatar.COMES / FRAME), "someone who comes moves in every frame")
	one._grows.kill()
	one.scale = Vector3.ONE
	for number in 8:
		one.act_out(&"dance", Choreography.new(number, 0))
		_shown(one, FIRST, true)
		is_true(_shown(one, SECONDS, true) >= SECONDS * IN_A_SECOND, "dance %d is in time" % number)
	for lasting: StringName in [&"sit", &"lie", &"sleep"]:
		one.animal.stop_looping()
		_shown(one, SECONDS, true)
		one.act_out(lasting)
		_shown(one, FIRST, true)
		var gets_down := Noises.TOUCHES[lasting] - FIRST
		is_equal(_shown(one, gets_down, true), roundi(gets_down / FRAME), "%s: every frame until they touch the ground" % lasting)
	one.free()

var _now := 0.0

# In how many frames of that many seconds they moved, 5 metres away
func _shown(one: RemoteAvatar, seconds: float, is_seen: bool) -> int:
	const AWAY := 5.0
	var before := one.changes
	for i in roundi(seconds / FRAME):
		_now += FRAME * 1000.0
		one.show_at(_now, _now, FRAME, 0.0, AWAY, AWAY, is_seen, true, false)
	return one.changes - before

static func _big(one: RemoteAvatar) -> float: return one.scale.x
