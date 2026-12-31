extends "res://tests/checks.gd"
# Deep water without a swim ring: someone swims for a while, gets tired, and has the time to turn back. And jumps in water, and hot springs.

const FRAME := 1.0 / 60
# How far above the water the middle of a face is at least, in metres
const MOUTH_OUT := 0.03
const MOUTH := Vector3(0, -0.12, 0.28)
# Islands to swim to, how many ways there are for each, and how many frames there may be in a second
const ISLANDS: Array[Array] = [[Land.HUB_SIZE, Land.HUB_SEED], [&"small", 7], [&"medium", 99], [&"large", 3]]
const WAYS := 60
const RATES: Array[float] = [30, 60, 144, 360]

func run() -> void:
	_soaks_at_the_edge()
	_stays_up()
	_gets_ashore()
	_goes_along_the_buoys()
	_looks()
	_jumps()
	_soaks()
	_goes_under()

# How far they stay from where the camp believes nobody, who only hears of millimetres
const ROOM := 0.005

# Whoever swims against the end of the sea at an angle goes along it like on rails: they neither stop every other frame nor zigzag
func _goes_along_the_buoys() -> void:
	for island in ISLANDS:
		var land := Land.new(island[0], island[1])
		var widest := 0.0
		var furthest := 0.0
		var stops := 0
		for i in 24:
			var out := Vector2.from_angle(i * TAU / 24 + 0.05)
			var at := out * land.half * 0.5
			while not land.is_too_far(at.x + out.x, at.y + out.y): at += out * 0.5
			var body := Body.new(at.x, -Movement.SWIM_DEPTH, at.y)
			var way := out.rotated(0.9 if i % 2 else -0.9)
			var intent := Intent.new()
			intent.swims = true
			intent.x = way.x
			intent.z = way.y
			for k in 300:
				var last := Vector2(body.x, body.z)
				Movement.step(land, body, intent, FRAME)
				furthest = maxf(furthest, land.out_at_sea(body.x, body.z))
				if k < 120 or not land.is_too_far(last.x + way.x * 0.1, last.y + way.y * 0.1): continue
				widest = maxf(widest, absf(land.out_at_sea(body.x, body.z) - land.out_at_sea(last.x, last.y)))
				if last.distance_to(Vector2(body.x, body.z)) < 0.005: stops += 1
		is_true(widest < 0.01, "%s: along the buoys they're moved in or out by up to %.1f cm a frame" % [island, widest * 100.0])
		is_true(not stops, "%s: along the buoys they stop in %d frames" % [island, stops])
		is_true(furthest <= Land.SEA_REACH - ROOM, "%s: they get %.3f m out" % [island, furthest])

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

# Straight from the deep to the beach with nothing but forward held, however short frames are, tired, in a hurry or with a swim ring.
# There's a steep edge under water, just where swimmers get to stand again.
func _gets_ashore() -> void:
	for island in ISLANDS:
		var land := Land.new(island[0], island[1])
		var stuck: Dictionary[String, int] = {}
		var climbs := 0.0
		var tried := 0
		var i := 0
		while tried < WAYS:
			i += 1
			var way := Vector2.from_angle(i % 4 * PI / 2).round()
			var across := fposmod(i * 7.3, land.half * 2) - land.half
			var from := way * -land.half + way.orthogonal() * across
			while from.dot(way) < 0 and land.terrain_height(from.x, from.y) < -Movement.SWIM_DEPTH: from += way * 0.05
			if from.dot(way) >= 0 or land.is_by_planks(from.x, from.y) or land.near(from.x, from.y): continue
			from -= way * (0.3 + 0.01 * (tried % 10))
			tried += 1
			for rate in RATES: for named: String in ["fresh", "tired", "runs", "floats"]:
				var body := Body.new(from.x, -Movement.FLOAT_DEPTH if named == "floats" else -Movement.SWIM_DEPTH, from.y)
				var intent := Intent.new()
				intent.swims = true
				intent.floats = named == "floats"
				intent.run = named == "runs"
				var speed := 1.0 - Swimming.SLOWER if named == "tired" else 1.0
				intent.x = way.x * speed
				intent.z = way.y * speed
				for k in int(rate * 1.5):
					var last := Vector3(body.x, maxf(body.y, -Movement.EDGE_DEPTH), body.z)
					Movement.step(land, body, intent, 1.0 / rate)
					climbs = maxf(climbs, body.y - last.y - maxf(Movement.LEAST_CLIMB, Vector2(body.x - last.x, body.z - last.z).length() * Movement.MAX_SLOPE))
				if (Vector2(body.x, body.z) - from).dot(way) < 0.9: stuck["%s at %d" % [named, rate]] = stuck.get("%s at %d" % [named, rate], 0) + 1
		is_true(not stuck, "%s %d: they don't get ashore from %d places: %s" % [island[0], island[1], WAYS, stuck])
		is_true(climbs <= 0.0001, "%s %d: they climb %.1f cm too much" % [island[0], island[1], climbs * 100.0])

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
		if i > 60 and tired_at < 0: lowest = minf(lowest, (animal.global_transform * animal.trunk.head * MOUTH).y)
	is_true(lowest > MOUTH_OUT, "a mouth is %.1f cm above the water" % (lowest * 100.0))
	is_near(tired_at, Swimming.TIRES, "when someone gets tired", 0.1)
	is_near(over_at, Swimming.LASTS, "when it's over", 0.1)
	is_true(over_at - tired_at > tired_at, "there's more time to get back than they swam out")
	state.floating = false
	state.swims = false
	state.is_deep = false
	state.depth = 0.0
	for i in ceili(Swimming.RECOVERS * 60) + 2: one.step(i)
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
			if i > 60: lowest = minf(lowest, (one.animal.global_transform * one.animal.trunk.head * MOUTH).y)
		is_true(lowest > 0.0, "%s: a mouth is %.1f cm in the water" % [one.title, -lowest * 100.0])
		is_true(one.animal._beat.eyes in [&"closed", &"cozy", &"happy"], "%s: eyes are %s" % [one.title, one.animal._beat.eyes])
		one.animal.free()

# With the back to the edge, beside whoever is there already, and right there in the middle
func _soaks_at_the_edge() -> void:
	var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	var spring := land.springs[0]
	var middle := Vector2(spring.x, spring.z)
	var others: Array[Vector3] = []
	var at := func(way: float, away: float) -> Vector3:
		var spot := middle + Vector2.from_angle(way) * away
		return Vector3(spot.x, land.terrain_height(spot.x, spot.y), spot.y)
	is_equal(Soaking.place(land, at.call(1.0, 0.8), others), {}, "right there in the middle")
	is_equal(Soaking.place(land, at.call(1.0, 6.0), others), {}, "nowhere on land")
	for i in 5:
		var place := Soaking.place(land, at.call(1.0, 2.2), others)
		var spot := Vector2(place.x, place.z)
		is_near(spot.distance_to(middle), Soaking.SITS, "how far from the middle", 0.001)
		is_true(spot.distance_to(middle + Vector2.from_angle(1.0) * Soaking.SITS) < 2.5, "still on that side")
		is_near((middle - spot).normalized().dot(Vector2(sin(place.yaw), cos(place.yaw))), 1.0, "looks at the water", 0.001)
		for other in others: is_true(Vector2(other.x, other.z).distance_to(spot) >= Soaking.ROOM, "has room")
		others.append(Vector3(spot.x, 0, spot.y))

# A torch is away from the first stroke until someone is out of the water again, also in the moment they go under: it would be heard to
# catch fire and go out
func _goes_under() -> void:
	for rate in RATES: _goes_under_at(1.0 / rate)

func _goes_under_at(frame: float) -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var at := Vector2.ZERO
	while Here.land.terrain_height(at.x, at.y) > -1.5: at.x += 0.5
	var one := Avatar.new(Looks.random_look(PawRandom.new(3).next).merged({ light = "torch" }, true))
	root.add_child(one)
	var body := Body.new(at.x, -Movement.SWIM_DEPTH, at.y)
	body.grounded = true
	var intent := Intent.new()
	intent.swims = true
	var moment := 0.0
	var shown := 0
	var under := 0
	for i in ceili(1.0 / frame):
		intent.swims = i * frame < 0.5
		Movement.step(Here.land, body, intent, frame)
		var pose := Pose.at(body.place(), 0.0)
		pose.grounded = body.grounded
		moment += frame * 1000.0
		one.update(pose, frame, moment, 0.0)
		under += int(one.animal.sinking() > 0.0)
		if i > 0 and not one.has_no_paws(): shown += 1
	is_true(under * frame > 0.3, "they go under")
	is_equal(shown, 0, "and in no frame of that they have a paw for a torch, with %.0f in a second" % (1.0 / frame))
	one.queue_free()
