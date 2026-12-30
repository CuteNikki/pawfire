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
	_comes_ashore()
	_shakes_dry()
	_falls()
	_dances()

func _walks(named: StringName, style: int, speed: float) -> void:
	var one := EveryWay.new({}).does(named, style)
	var animal := one.animal
	one.state.speed = speed
	var level := Trunk.GAP + Trunk.LEG_AT.y - float(CharacterShapes.info.soles) - LegJoints.LENGTH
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

# Whoever falls from high up lands harder than after a jump, which stays as it is
func _falls() -> void:
	var particles := Particles.new()
	var feet := Feet.new(particles)
	var hard := [0.0]
	feet.landed.connect(func(_id: Variant, _pose: Pose, strength: float) -> void: hard[0] = strength)
	var pose := Pose.new()
	pose.grounded = true
	var from := func(speed: float) -> float:
		var last := Feet.Seen.new()
		last.grounded = false
		feet.walk(1, pose, Vector3.ZERO, last, speed, { steps = 0 })
		return hard[0]
	is_near(from.call(Movement.JUMP_SPEED), 0.7, "a jump", 0.01)
	is_near(from.call(Feet.HARDEST), 1.0, "from a rock", 0.01)
	is_near(from.call(30.0), 2.0, "from the sky", 0.01)
	particles.free()

# Feet that dance and hop are heard whenever they come down, and nobody who only stands, sits or lies there is
func _dances() -> void:
	for named: StringName in [&"dance", &"cheer"]:
		for style in EveryWay.styles(named):
			var one := EveryWay.new({}).does(named, style)
			var level := Trunk.GAP + Trunk.LEG_AT.y - float(CharacterShapes.info.soles) - LegJoints.LENGTH
			var stamps := 0
			var highest := 0.0
			var lifted := 0.0
			for i in int(one.lasts * OFTEN):
				_go(one)
				lifted = maxf(lifted, maxf(_high(one.animal, true), _high(one.animal, false)) - level)
				if one.animal.stamps() == stamps: continue
				stamps = one.animal.stamps()
				var side := one.animal.stamp_side()
				highest = maxf(highest, maxf(_high(one.animal, true) if side >= 0 else 0.0, _high(one.animal, false) if side <= 0 else 0.0) - level)
			is_true(highest < DOWN * 2.0, "%s: a foot is heard %.1f cm above the ground" % [one.title, highest * 100.0])
			is_true(stamps > 0 or lifted < 0.03, "%s: nothing is heard of feet that get up to %.1f cm" % [one.title, lifted * 100.0])
			is_equal(one.animal.steps(), 0, "%s: steps of someone who walks" % one.title)
			one.animal.free()
	# Nothing of that is worked out for those who are too far away to be heard, who can wait in between like all the others there
	var far := EveryWay.new({}).does(&"dance", 0)
	far.animal.is_heard = false
	var most := 0.0
	for i in OFTEN * LASTS:
		_go(far)
		if i > SETTLED: most = maxf(most, far.animal.moves)
	is_equal(far.animal.stamps(), 0, "nothing is heard of a dance far away")
	is_true(most > 0.0 and most < INF, "how fast it moves is known: %.1f m/s" % most)
	far.animal.is_heard = true
	for i in OFTEN * LASTS: _go(far)
	is_true(far.animal.stamps() > 2, "it's heard from the moment someone comes closer: %d" % far.animal.stamps())
	far.animal.free()
	for named: StringName in [&"idle", &"sit", &"lie", &"sleep"]:
		var one := EveryWay.new({}).does(named, 0)
		for i in OFTEN * LASTS: _go(one)
		is_equal(one.animal.stamps(), 0, "%s: nothing is heard" % named)
		one.animal.free()

# Heels come down first, and toes leave last
static func _high(animal: Animal, is_left: bool) -> float:
	var foot := animal.global_transform * animal.trunk.hips * (animal.left_leg.place * animal.left_leg.foot if is_left else animal.right_leg.place * animal.right_leg.foot)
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

# Whoever swims ashore is heard on the ground as soon as they run there, whatever their feet did in the water
func _comes_ashore() -> void:
	const RUNS := 6.4
	const FIRST := 0.32
	for late in 6:
		var one := _swims_first(60 + late * 7, RUNS)
		one.state.speed = RUNS
		# None is left out while they still get upright either
		for part in 3:
			var before := one.animal.steps()
			for i in int(FIRST * OFTEN): _go(one)
			is_true(one.animal.steps() > before, "no step from %.2f to %.2f s after coming ashore" % [part * FIRST, (part + 1) * FIRST])
		one.animal.free()

# Nobody hears someone run who stands there and shakes the water off, in all the ways to do that
func _shakes_dry() -> void:
	const ALL_OVER := 4.0
	for way: float in [0.1, 0.4, 0.7, 0.9]:
		var one := _swims_first(60, 0.0)
		one.animal.wet._way = way
		_go(one)
		var before := one.animal.steps()
		var most := 0.0
		for i in int(ALL_OVER * OFTEN):
			_go(one)
			most = maxf(most, one.animal.shaking())
		is_true(most > 0.9, "it shakes itself: %.1f" % most)
		is_true(one.animal.steps() - before <= 1, "%d steps while it shakes itself" % (one.animal.steps() - before))
		one.animal.free()

func _swims_first(frames: int, speed: float) -> EveryWay:
	var one := EveryWay.new({})
	one.state.depth = 1.0
	one.state.floating = true
	one.state.speed = speed
	for i in frames: _go(one)
	one.state.depth = 0.0
	one.state.floating = false
	return one
