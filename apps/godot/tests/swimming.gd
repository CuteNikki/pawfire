extends "res://tests/checks.gd"
# Deep water without a swim ring: someone swims for a while, gets tired, and has the time to turn back. And jumps in water, and hot springs.

const FRAME := 1.0 / 60
# How far above the water the middle of a face is at least, in metres
const MOUTH_OUT := 0.03
const MOUTH := Vector3(0, -0.12, 0.28)

func run() -> void:
	_stays_up()
	_looks()
	_jumps()
	_soaks()

func _stays_up() -> void:
	var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	var at := Vector2.ZERO
	while land.terrain_height(at.x, at.y) > -1.5: at.x += 0.5
	var body := Body.new(at.x, 0.0, at.y)
	body.grounded = false
	var intent := Intent.new()
	intent.swims = true
	for i in 120: Movement.step(land, body, intent, FRAME)
	is_near(body.y, -Movement.SWIM_DEPTH, "how deep someone swims", 0.0001)
	is_true(body.grounded and Movement.is_deep_at(land, body.x, body.y, body.z), "swims where nobody can stand")
	is_true(Movement.is_reachable(land, body.x, body.y, body.z), "the server believes that")
	intent.jump = true
	Movement.step(land, body, intent, FRAME)
	is_true(body.grounded, "there's nothing to jump off from")
	intent.jump = false
	intent.swims = false
	for i in 30: Movement.step(land, body, intent, FRAME)
	is_true(body.y < -Movement.SWIM_DEPTH - 0.1, "goes under once they can't any more")

func _looks() -> void:
	var one := EveryWay.new({ species = "cat" })
	var animal := one.animal
	var state := one.state
	state.floating = true
	state.swims = true
	state.is_deep = true
	state.depth = INF
	state.speed = 2.0
	animal.position.y = -Movement.SWIM_DEPTH
	var lowest := INF
	var tired_at := -1.0
	var over_at := -1.0
	for i in 60 * 16:
		one.step(i)
		if animal.swimming.is_tired() and tired_at < 0: tired_at = i * FRAME
		if animal.swimming.is_over() and over_at < 0: over_at = i * FRAME
		if i > 60 and tired_at < 0: lowest = minf(lowest, (animal.global_transform * animal._head * MOUTH).y)
	is_true(lowest > MOUTH_OUT, "a mouth is %.1f cm above the water" % (lowest * 100.0))
	is_near(tired_at, Swimming.TIRES, "when someone gets tired", 0.1)
	is_near(over_at, Swimming.LASTS, "when it's over", 0.1)
	is_true(over_at - tired_at > tired_at, "there's more time to get back than they swam out")
	state.floating = false
	state.swims = false
	state.is_deep = false
	state.depth = 0.0
	for i in ceili(Swimming.LASTS / Swimming.RECOVERS * 60) + 2: one.step(i)
	is_equal(animal.swimming.time, 0.0, "rested")
	animal.free()

func _jumps() -> void:
	var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	var highest := func(leaps: float) -> float:
		var body := Body.new(land.spawn.x, land.terrain_height(land.spawn.x, land.spawn.z), land.spawn.z)
		var intent := Intent.new()
		intent.jump = true
		intent.leaps = leaps
		var from := body.y
		var top := from
		for i in 60:
			Movement.step(land, body, intent, FRAME)
			intent.jump = false
			top = maxf(top, body.y)
		return top - from
	is_near(highest.call(0.72) / highest.call(1.0), 0.52, "how high jumps in deep water are", 0.03)

# Everyone in there is at ease all the time, and nobody's face goes under
func _soaks() -> void:
	for named: StringName in [&"idle spring", &"sit spring", &"doze spring", &"doze springSit"]: for style in EveryWay.styles(named):
		var one := EveryWay.new({ species = "cat" }).does(named, style)
		one.state.place = &"spring"
		one.state.depth = 0.36
		one.animal.position.y = -0.36
		var lowest := INF
		for i in 60 * ceili(maxf(12.0, one.lasts)):
			one.step(i)
			if i > 60: lowest = minf(lowest, (one.animal.global_transform * one.animal._head * MOUTH).y)
		is_true(lowest > 0.0, "%s: a mouth is %.1f cm in the water" % [one.title, -lowest * 100.0])
		is_true(one.animal._beat.eyes in [&"closed", &"cozy", &"happy"], "%s: eyes are %s" % [one.title, one.animal._beat.eyes])
		one.animal.free()
