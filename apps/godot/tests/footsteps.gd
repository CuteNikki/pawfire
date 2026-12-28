extends "res://tests/checks.gd"
# Whether each foot that comes down is a step, in all the ways to get along, right when and where it does so, and none is without one

const OFTEN := 120
const SETTLED := 90
const LASTS := 4
# How close to the ground a foot is when it comes down, and how far up it has to have been, in metres. Those who sneak hardly lift them.
const DOWN := 0.012
const UP := 0.02
# How much earlier or later a step may be than its foot, in seconds
const LATE := 0.08
const SPEEDS := { &"walk": [1.2, 3.6], &"run": [6.4], &"sneak": [1.6], &"crawl": [1.1] }

func run() -> void:
	for named: StringName in EveryWay.sets():
		var gait := StringName(String(named).get_slice(" ", 0))
		if SPEEDS.has(gait): for style in EveryWay.styles(named): for speed: float in SPEEDS[gait]: _walks(named, style, speed)
	_stops()

func _walks(named: StringName, style: int, speed: float) -> void:
	var one := EveryWay.new({}).does(named, style)
	var animal := one.animal
	one.state.speed = speed
	var level := Animal.GAP + Animal.LEG_AT.y - float(CharacterShapes.info.soles) - LegJoints.LENGTH
	var title := "%s at %.1f m/s" % [one.title, speed]
	for i in SETTLED: _go(one)
	var steps := animal.steps()
	var last := steps
	# When each foot, the left and the right one, came down, and when there was a step with it, in seconds
	var touched: Array[PackedFloat64Array] = [[], []]
	var told: Array[PackedFloat64Array] = [[], []]
	var was_up := [false, false]
	var highest := 0.0
	var lifted := Vector2(INF, 0.0)
	for i in OFTEN * LASTS:
		_go(one)
		for foot in 2:
			var high := _high(animal, foot == 0) - level
			lifted = Vector2(minf(lifted.x, high), maxf(lifted.y, high))
			if high > UP: was_up[foot] = true
			elif high < DOWN and was_up[foot]:
				was_up[foot] = false
				touched[foot].append(i / float(OFTEN))
		if animal.steps() == last: continue
		is_equal(animal.steps(), last + 1, "%s: steps at once" % title)
		last = animal.steps()
		var side := animal.step_side()
		for foot in 2: if side != 2 * foot - 1:
			told[foot].append(i / float(OFTEN))
			highest = maxf(highest, _high(animal, foot == 0) - level)
	is_true(touched[0].size() > 1, "%s: feet come down %d times, from %.1f to %.1f cm" % [title, touched[0].size(), lifted.y * 100.0, lifted.x * 100.0])
	is_true(highest < DOWN * 2.0, "%s: a step is %.1f cm above the ground" % [title, highest * 100.0])
	for foot in 2:
		for time in touched[foot]: if time > LATE and time < LASTS - LATE: is_true(_has(told[foot], time), "%s: a foot comes down without a step at %.2f" % [title, time])
		for time in told[foot]: if time > LATE and time < LASTS - LATE: is_true(_has(touched[foot], time), "%s: a step without a foot at %.2f" % [title, time])
	animal.free()

# Heels come down first, and toes leave last
static func _high(animal: Animal, is_left: bool) -> float:
	var foot := animal.global_transform * animal._hips * (animal._left_leg * animal._left_foot if is_left else animal._right_leg * animal._right_foot)
	return minf((foot * LegJoints.HEEL).y, (foot * LegJoints.TOES).y)

static func _has(times: PackedFloat64Array, wanted: float) -> bool:
	for time in times: if absf(time - wanted) <= LATE: return true
	return false

static func _go(one: EveryWay) -> void:
	one.animal.position.z += one.state.speed / OFTEN
	one.animal.update(one.state, 1.0 / OFTEN)

# Whoever stops with a foot in the air puts it down once, and nobody who stands there, jumps or swims takes any
func _stops() -> void:
	for frames in range(1, 60, 3):
		var one := EveryWay.new({}).does(&"walk", 0)
		one.state.speed = 3.6
		for i in SETTLED + frames: _go(one)
		var before := one.animal.steps()
		one.state.speed = 0.0
		for i in OFTEN: _go(one)
		is_true(one.animal.steps() - before <= 1, "stops: %d steps" % (one.animal.steps() - before))
		before = one.animal.steps()
		for i in OFTEN: _go(one)
		is_equal(one.animal.steps(), before, "steps of someone who stands")
		one.state.speed = 3.6
		one.state.floating = true
		for i in OFTEN: _go(one)
		is_equal(one.animal.steps(), before, "steps of someone who floats")
		one.animal.free()
