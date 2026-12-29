extends "res://tests/checks.gd"
# Whether others grow when they come and shrink when they leave, around where they stand

const FRAME := 1.0 / 60
const AT := Vector3(12, 0, -7)

func run() -> void:
	var look := Looks.random_look(PawRandom.new(7).next)
	var pose := { x = AT.x, y = AT.y, z = AT.z, yaw = 0.0, speed = 0.0, grounded = true, low = 0 }
	var one := RemoteAvatar.new({
		id = "ben", name = "Ben", look = look, pose = pose, floatie = false, light = false, fishing = null, carries = null, snack = null,
		snowball = false, emote = null,
	}, RemoteMotion.new(Pose.from(pose), "ben", look.species))
	root.add_child(one)
	one.come()
	is_true(_big(one) < 0.05, "nothing is there from one frame to the next")
	var last := _big(one)
	var most := 0.0
	var began := Time.get_ticks_msec()
	while _big(one) < 1.0 and Time.get_ticks_msec() - began < 2000:
		await process_frame
		most = maxf(most, one.to_global(one.at()).distance_to(AT))
		is_true(_big(one) >= last, "they only grow")
		last = _big(one)
	is_near(_big(one), 1.0, "all of them is there", 0.0001)
	is_true(one.transform.is_equal_approx(Transform3D.IDENTITY), "and right where they are")
	is_true(most < 0.001, "with their feet where they were, off by %.4f m" % most)
	one.leave()
	await create_timer(RemoteAvatar.LEAVES * 0.8).timeout
	is_true(_big(one) < 0.9, "they get smaller")
	await create_timer(RemoteAvatar.LEAVES).timeout
	is_true(not is_instance_valid(one), "and are gone")

static func _big(one: RemoteAvatar) -> float: return one.scale.x
