extends "res://tests/checks.gd"
# Whoever does nothing for long dozes off, gently and in the same way on every screen, and is up again as soon as anything happens

const FRAME := EveryWay.FRAME
const WALK := 3.6
# How far joints of two who should be the same can be apart, in radians or metres
const SAME := 0.02
# Nobody who walks off is later than this because they slept, in frames
const OFF_IN := 1
# How far a head turns at least, in radians
const TURNS := 0.08

var _now := 0.0

func run() -> void:
	_when()
	for sits: bool in [false, true]:
		_falls_asleep(sits)
		_wakes_up(sits)
		_comes_later(sits)
	_lies_there()
	_walks_off()
	_does_something_else()

func _drowsy() -> Drowsy:
	var one := Drowsy.new()
	one.clock = func() -> float: return _now
	one.stir()
	return one

func _when() -> void:
	var one := _drowsy()
	var after := func(seconds: float, can := true, place := &"", lightning := {}) -> bool:
		_now += seconds
		one.update(can, place, lightning)
		return one.dozes
	is_true(not after.call(Drowsy.AFTER - 1.0), "nobody dozes too soon")
	is_true(after.call(2.0), "they do after a while")
	is_true(after.call(1000.0), "and go on")
	one.hear(InputEventMouseMotion.new())
	is_true(not one.dozes, "a mouse that moves wakes them")
	is_true(not after.call(Drowsy.SOONER + 1.0), "it takes as long again")
	is_true(after.call(0.0, true, &"warm"), "but not by a fire")
	is_true(not after.call(0.0, true, &"rain"), "rain wakes them")
	is_true(not after.call(1000.0, true, &"rain"), "and nobody sleeps in it")
	is_true(not after.call(1.0), "it takes as long again after that")
	is_true(not after.call(1000.0, false), "nor does whoever has something to do")
	after.call(1.0)
	is_true(after.call(1000.0), "someone sleeps again")
	is_true(after.call(1.0, true, &"", { shape = 1, far = 0.9 }), "thunder far away doesn't matter")
	is_true(not after.call(1.0, true, &"", { shape = 2, far = 0.1 }), "but right there")
	is_true(after.call(1000.0, true, &"", { shape = 2, far = 0.1 }), "only once")
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.05
	one.hear(stick)
	is_true(one.dozes, "a stick that nobody touches doesn't")
	stick.axis_value = -0.8
	one.hear(stick)
	is_true(not one.dozes, "one that's pushed does")

func _someone(sits := false, seconds := 0.0) -> EveryWay:
	var one := EveryWay.new({ species = "cat" })
	if sits: one.animal.play(&"sit")
	one.state.moment = 0.0
	if seconds: _go_on(one, seconds)
	return one

# On the clock that all of them have
func _go_on(one: EveryWay, seconds: float) -> void:
	for i in roundi(seconds / FRAME):
		one.state.moment += FRAME * 1000.0
		one.step(i)

func _falls_asleep(sits: bool) -> void:
	var one := _someone(sits, 2.0)
	var name := "sitting" if sits else "standing"
	var held := one.animal.head_place().basis.get_rotation_quaternion()
	one.state.dozes = true
	_go_on(one, 0.4)
	is_equal(one.animal._face_eyes, &"sleepy", "%s: it begins with tired eyes" % name)
	var has_yawned := false
	var was_startled := false
	for i in 24:
		_go_on(one, 0.5)
		has_yawned = has_yawned or one.animal._face_mouth == &"yawn"
		was_startled = was_startled or one.animal._face_eyes == &"wide"
	is_true(has_yawned and was_startled, "%s: a yawn and a nod come first" % name)
	is_true(one.animal._snores == null, "%s: no Zs before that" % name)
	_go_on(one, 3.0)
	is_equal(one.animal._face_eyes, &"closed", "%s: then they are off" % name)
	is_true(one.animal._snores != null, "%s: and Zs float up" % name)
	is_true(one.animal.head_place().basis.get_rotation_quaternion().angle_to(held) > TURNS, "%s: heads aren't where they were" % name)
	one.animal.free()

func _wakes_up(sits: bool) -> void:
	var one := _someone(sits, 1.0)
	one.state.dozes = true
	one.state.dozed = INF
	_go_on(one, 3.0)
	one.state.dozes = false
	_go_on(one, FRAME)
	is_true(one.animal._way_name in Animal.WAKING, "waking up takes a moment, if there's nothing else")
	is_true(one.animal._face_eyes != &"closed", "with open eyes")
	_go_on(one, 4.0)
	is_true(one.animal._dozing == null and one.animal._way_name in [&"idle", &"sit"], "and is over then")
	# Not yet asleep
	one.state.dozes = true
	one.state.dozed = 0.0
	_go_on(one, 3.0)
	one.state.dozes = false
	_go_on(one, FRAME)
	is_true(one.animal._dozing == null, "whoever only yawned just goes on")
	one.animal.free()

# Whoever comes when they are asleep sees the same as those who have been there
func _comes_later(sits: bool) -> void:
	var there := _someone(sits, 1.0)
	there.state.dozes = true
	_go_on(there, 40.0)
	var later := _someone(sits)
	later.state.moment = there.state.moment
	later.state.dozes = true
	later.state.dozed = INF
	_go_on(there, 6.0)
	_go_on(later, 6.0)
	is_equal(later.animal._way_style, there.animal._way_style, "the same way to sleep")
	is_equal(later.animal._way_side, there.animal._way_side, "to the same side")
	for key: StringName in [&"nod", &"tilt", &"chest_lean", &"chest_sway", &"lean", &"sway", &"left_arm", &"right_arm", &"left_leg"]:
		is_near(later.animal.pose.get(key), there.animal.pose.get(key), "%s of those who come later" % key, SAME)
	there.animal.free()
	later.animal.free()

func _lies_there() -> void:
	for lying: StringName in Change.LYING:
		var one := _someone()
		one.animal.play(lying)
		_go_on(one, 2.0)
		var hips := one.animal.hips_place().origin
		one.state.dozes = true
		_go_on(one, 16.0)
		is_equal(one.animal._face_eyes, &"closed", "%s: eyes are closed" % lying)
		is_true(one.animal._snores != null, "%s: Zs float up" % lying)
		is_true(one.animal.hips_place().origin.distance_to(hips) < 0.05, "%s: they stay where they lie" % lying)
		one.animal.free()

func _walks_off() -> void:
	var one := _someone(false, 1.0)
	one.state.dozes = true
	_go_on(one, 20.0)
	one.state.dozes = false
	one.state.speed = WALK
	_go_on(one, FRAME * OFF_IN)
	is_equal(one.animal._action, &"walk", "whoever is woken up by walking off does so at once")
	is_true(one.animal._gait.is_valid(), "with steps")
	_go_on(one, 0.5)
	one.state.speed = 0.0
	_go_on(one, 0.5)
	is_true(one.animal._way_name not in Animal.WAKING, "and doesn't wake up again when they stop")
	one.animal.free()

func _does_something_else() -> void:
	var one := _someone(false, 1.0)
	one.state.dozes = true
	_go_on(one, 20.0)
	one.state.dozes = false
	one.animal.play(&"wave", null, "", 0)
	_go_on(one, FRAME)
	is_equal(one.animal._way_name, &"wave", "nor does an emote have to wait")
	one.animal.free()
