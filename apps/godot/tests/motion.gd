extends "res://tests/checks.gd"
# How others move here between what the server says of them

func at(x: float, yaw := 0.0, speed := 0.0) -> Pose: return Pose.at(Vector3(x, 0, 0), yaw, speed)

func run() -> void:
	var motion := RemoteMotion.new(at(0))
	motion.add(1000, at(1))
	motion.add(1066, at(2))
	is_near(motion.at(1033).x, 1.5, "the way between two positions", 1e-6)
	is_near(motion.at(5000).x, 2, "the last position")

	motion = RemoteMotion.new(at(0))
	motion.add(1000, at(0))
	motion.add(9000, at(1))
	is_near(motion.at(5000).x, 0, "stands still until right before the first move")
	is_near(motion.at(9000).x, 1, "and then gets there")

	motion = RemoteMotion.new(at(3))
	motion.add(1000, at(4))
	is_near(motion.at(850).x, 3, "someone who just appeared stays put")
	is_near(motion.at(-50).x, 3, "also before the server began")

	motion = RemoteMotion.new(at(0))
	motion.add(1000, at(1))
	motion.add(900, at(9))
	is_near(motion.at(2000).x, 1, "messages out of order are left out")

	is_near(RemoteMotion.turn(3, -3), TAU - 6, "turns the short way")
	is_near(RemoteMotion.turn(-3, 3), 6 - TAU, "and back")
	is_near(RemoteMotion.turn(0.2, 0.5), 0.3, "a little")
	is_near(RemoteMotion.turn(20, 20), 0, "not at all")

	var clock := ServerClock.new()
	clock.sync(10000, 100)
	clock.sync(10050, 250)
	is_near(clock.playback_time(300), 10200 - ServerClock.PLAYBACK_DELAY, "the clock follows the fastest message", 0.5)

	motion = RemoteMotion.new(at(0, 0, 1))
	var heard := 0.0
	var before := 0.0
	for time in range(16, 12000, 16):
		if time - heard >= 250:
			heard = time
			motion.add(time, at(time / 1000.0, 0, 1))
		var x := motion.at(time - ServerClock.PLAYBACK_DELAY).x
		if time > 6000: is_near(x - before, 0.016, "walks on evenly far away", 0.0005)
		before = x
	is_true(motion.delay() > 300, "and is shown later")
