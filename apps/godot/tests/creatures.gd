extends "res://tests/checks.gd"
# Whether the animals of an island stay out of people and tents, come to visit, fly off and sleep: creatures.test.ts, and more

const STEP := 1.0 / 30
const MINUTES := 5
# How tall someone is, in metres
const TALL := 1.1

var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
var camera := Camera3D.new()

func run() -> void:
	seed(5)
	root.add_child(camera)
	await tents()
	await people(false)
	await people(true)
	await visits()
	await birds()
	await sleep()
	await steps()
	await whole_island()

func on_ground(x: float, z: float) -> Vector3: return Vector3(x, land.terrain_height(x, z), z)

func made(flowers: PackedVector3Array) -> Creatures:
	var creatures := Creatures.new()
	creatures.flowers = flowers
	root.add_child(creatures)
	await creatures.make(land, INF)
	return creatures

func someone(at: Vector3, lies := false) -> Visitor:
	var visitor := Visitor.new()
	visitor.at = at
	visitor.head = at + (Vector3(0, 0.3, TALL) if lies else Vector3.UP * TALL)
	visitor.still = 5
	return visitor

func tents() -> void:
	var flowers := PackedVector3Array()
	var tent: Prop
	for prop in land.props:
		if prop.kind != &"tent": continue
		tent = prop
		for i in 16:
			var spot := on_ground(prop.x + sin(i / 16.0 * TAU) * 3.2, prop.z + cos(i / 16.0 * TAU) * 3.2)
			if not Roofs.is_under(land, spot.x, spot.z, 0.5): flowers.append(spot)
	is_true(flowers.size() > 10, "there are flowers around tents")
	var creatures := await made(flowers)
	camera.global_position = Vector3(tent.x, 1, tent.z)
	var inside := 0
	var moved := 0
	for i in roundi(MINUTES * 60 / STEP):
		creatures.update(STEP, [], 0, 0, camera)
		for critter: Critter in creatures.butterflies.near + creatures.bees.near:
			moved += 1
			if Roofs.is_under(land, critter.at.x, critter.at.z): inside += 1
	is_true(moved > 10000, "they fly around the tents: %d" % moved)
	is_equal(inside, 0, "in a tent")
	creatures.free()

func meadow() -> PackedVector3Array:
	var flowers := PackedVector3Array()
	for i in 40: flowers.append(on_ground(land.spawn.x + sin(i * 2.4) * i * 0.07, land.spawn.z + cos(i * 2.4) * i * 0.07))
	return flowers

func people(lies: bool) -> void:
	var creatures := await made(meadow())
	var visitor := someone(on_ground(land.spawn.x, land.spawn.z), lies)
	camera.global_position = visitor.at + Vector3.UP * 2
	var inside := 0
	var close := 0
	for i in roundi(MINUTES * 60 / STEP):
		creatures.update(STEP, [visitor], 0, 0, camera)
		for flock: Flock in [creatures.butterflies, creatures.bees, creatures.dragonflies, creatures.all_birds]:
			for critter in flock.near:
				var distance := visitor.away_from(critter.at)
				# Someone may have come up right where one was
				if distance < 0 and i > 1 / STEP: inside += 1
				elif distance < 1: close += 1
	is_equal(inside, 0, "in someone who %s" % ("lies" if lies else "stands"))
	is_true(close > 1000, "they still come close: %d" % close)
	creatures.free()

func visits() -> void:
	var creatures := await made(meadow())
	var visitor := someone(on_ground(land.spawn.x, land.spawn.z))
	visitor.still = 30
	camera.global_position = visitor.at + Vector3.UP * 2
	creatures.butterflies.next_visit = 1
	var after := 0.0
	while not creatures.sits_on(visitor) and after < 60:
		creatures.update(STEP, [visitor], 0, 0, camera)
		after += STEP
	is_true(creatures.sits_on(visitor), "a butterfly sits down on a head")
	is_true(creatures.host == visitor, "it's the host")
	print("  after %.1f s" % after)
	visitor.at.x += 0.1
	visitor.still = 0
	creatures.update(STEP, [visitor], 0, 0, camera)
	is_true(not creatures.sits_on(visitor), "it flies off when they move")
	creatures.free()

func birds() -> void:
	var creatures := await made(meadow())
	var bird: Critter = creatures.all_birds.critters[0]
	camera.global_position = bird.at + Vector3.UP * 3
	var heard: Array[Vector3] = []
	creatures.took_off.connect(func(at: Vector3) -> void: heard.append(at))
	var highest := 0.0
	for i in 300:
		creatures.update(STEP, [], 0, 0, camera)
		highest = maxf(highest, bird.at.y - land.terrain_height(bird.at.x, bird.at.z))
	is_true(bird.is_resting and heard.is_empty(), "birds stay while nobody comes")
	is_true(highest > 0.03 and highest < 0.2, "it hops: %s" % highest)
	var before := bird.at
	var visitor := someone(bird.at + Vector3(2, 0, 0))
	visitor.still = 0
	for i in 20: creatures.update(STEP, [visitor], 0, 0, camera)
	is_true(not bird.is_resting and not heard.is_empty(), "one flies off")
	for i in 600: creatures.update(STEP, [visitor], 0, 0, camera)
	var far := bird.at.distance_to(before)
	is_true(bird.is_resting and far > 5 and far < 30, "it lands somewhere else: %s" % far)
	is_near(bird.at.y, land.terrain_height(bird.at.x, bird.at.z), "on the ground", 0.08)
	creatures.free()

func sleep() -> void:
	var creatures := await made(meadow())
	camera.global_position = on_ground(land.spawn.x, land.spawn.z) + Vector3.UP * 2
	var out := func() -> Array: return [creatures.bee_near(camera.global_position) != null, not creatures.birds().is_empty(), not creatures.gulls().is_empty()]
	for i in 60: creatures.update(STEP, [], 0, 0, camera)
	is_equal(out.call(), [true, true, true], "by day")
	for i in 60: creatures.update(STEP, [], 1, 0, camera)
	is_equal(out.call(), [false, false, false], "at night")
	for i in 60: creatures.update(STEP, [], 0, 1, camera)
	is_equal(out.call(), [false, true, true], "in the rain")
	creatures.season = "winter"
	for i in 60: creatures.update(STEP, [], 0, 0, camera)
	is_equal(out.call(), [false, true, true], "in winter")
	creatures.are_shown = false
	is_equal(out.call(), [false, false, false], "switched off")
	creatures.free()

# Whether all of them move smoothly, without any jumps, and turn no faster than they can
func steps() -> void:
	var creatures := await made(meadow())
	camera.global_position = on_ground(land.spawn.x, land.spawn.z) + Vector3.UP * 2
	creatures.update(STEP, [], 0, 0, camera)
	var fastest := {}
	var before := {}
	for i in 3000:
		creatures.update(STEP, [], 0, 0, camera)
		for flock in creatures._flocks:
			for critter in flock.near:
				if before.has(critter): fastest[flock.name] = maxf(fastest.get(flock.name, 0.0), before[critter].distance_to(critter.at) / STEP)
				before[critter] = critter.at
	print("  fastest: ", fastest)
	for kind: String in fastest: is_true(fastest[kind] < 8, "%s jumps: %s m/s" % [kind, fastest[kind]])
	creatures.free()

# How long all of it takes, with 30 people, and whether ladybugs stay on what they live on
func whole_island() -> void:
	var random := PawRandom.new(3)
	var flowers := PackedVector3Array()
	while flowers.size() < 6000:
		var spot := land.anywhere(random.next)
		if land.terrain_height(spot.x, spot.z) > 1.2: flowers.append(on_ground(spot.x, spot.z))
	var began := Time.get_ticks_usec()
	var creatures := await made(flowers)
	print("  made in %.1f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	var visitors: Array[Visitor] = []
	for i in 30: visitors.append(someone(on_ground(randf_range(-20, 20), randf_range(-20, 20))))
	var kinds := {}
	var frames := 0
	var spent := 0
	var worst := 0
	for x in range(-80, 81, 40):
		for z in range(-80, 81, 40):
			camera.global_position = on_ground(x, z) + Vector3.UP * 3
			for i in 120:
				for visitor in visitors:
					visitor.at.x += STEP
					visitor.head.x += STEP
					visitor.still = 0
				var from := Time.get_ticks_usec()
				creatures.update(STEP, visitors, 0, 0, camera)
				var took := Time.get_ticks_usec() - from
				spent += took
				if i: worst = maxi(worst, took)
				frames += 1
			for flock: Flock in creatures._flocks: kinds[flock.name] = kinds.get(flock.name, 0) + flock.near.size()
	for kind: String in kinds: kinds[kind] = "%d of %d" % [kinds[kind] / 25, creatures.get_node(kind).critters.size()]
	print("  %.3f ms a frame, %.3f at most, moving: %s" % [spent / 1000.0 / frames, worst / 1000.0, kinds])
	var bug: Critter = creatures.ladybugs.critters[0]
	camera.global_position = bug.at + Vector3.UP * 2
	var off := 0.0
	var before := bug.at
	var walked := 0.0
	for i in 6000:
		creatures.update(STEP, [], 0, 0, camera)
		var top := creatures.top_of(bug.lives_on, bug.at.x, bug.at.z)
		off = maxf(off, absf(top - bug.at.y) if not is_nan(top) else 1.0)
		walked += before.distance_to(bug.at)
		before = bug.at
	is_true(off < 0.03, "ladybugs stay on their %s: %s off" % [bug.lives_on.kind, off])
	is_true(walked > 1, "they walk: %s" % walked)
	creatures.free()
