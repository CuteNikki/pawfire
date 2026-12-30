extends "res://tests/checks.gd"
# Whether the animals of an island stay out of people and tents, come to visit, fly off and sleep: creatures.test.ts, and more

const SolidWorld := preload("res://tests/solid_world.gd")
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
	await together()
	await chased()
	await as_in_pawfire()
	await known()

# The time goes on, and everything with it
func go(creatures: Creatures, visitors: Array[Visitor], dark: float, shelters: float) -> void:
	SharedTime.exact += STEP
	creatures.update(STEP, visitors, dark, shelters, camera)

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
	var things := Things.new()
	root.add_child(things)
	Here.settle(land)
	await things.make(land, Here.extras, Lamps.new(), INF)
	var world := SolidWorld.new()
	world.add_things(things)
	for i in 2: await physics_frame
	var through := {}
	var before := {}
	var moved := 0
	for i in roundi(MINUTES * 60 / STEP):
		go(creatures, [], 0, 0)
		for critter: Critter in creatures.butterflies.near + creatures.bees.near:
			moved += 1
			var what := world.through(before[critter], critter.at) if before.has(critter) else ""
			if what: through[what] = through.get(what, 0) + 1
			before[critter] = critter.at
	is_true(moved > 10000, "they fly around the tents: %d" % moved)
	is_equal(through, {}, "through a tent")
	creatures.free()
	things.free()
	world.free_all()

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
		go(creatures, [visitor], 0, 0)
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
	var after := 0.0
	while not creatures.sits_on(visitor) and after < Butterflies.VISITS_EVERY * 2:
		go(creatures, [visitor], 0, 0)
		after += STEP
	is_true(creatures.sits_on(visitor), "a butterfly sits down on a head")
	is_true(creatures.host == visitor, "it's the host")
	print("  after %.1f s" % after)
	visitor.at.x += 0.1
	visitor.still = 0
	go(creatures, [visitor], 0, 0)
	is_true(not creatures.sits_on(visitor), "it flies off when they move")
	creatures.free()

func birds() -> void:
	var creatures := await made(meadow())
	# One that stays for longer than this takes
	var bird: Critter = creatures.all_birds.critters.filter(func(one: Critter) -> bool:
		one.trip.follow(SharedTime.exact)
		var stays := one.trip.since > one.trip.way + 1
		one.trip.follow(SharedTime.exact + 40)
		return stays and one.trip.since > 40)[0]
	bird.trip.follow(SharedTime.exact)
	camera.global_position = bird.trip.stop + Vector3.UP * 3
	go(creatures, [], 0, 0)
	var heard: Array[Vector3] = []
	creatures.took_off.connect(func(at: Vector3) -> void: heard.append(at))
	var highest := 0.0
	for i in 300:
		go(creatures, [], 0, 0)
		highest = maxf(highest, bird.at.y - land.terrain_height(bird.at.x, bird.at.z))
	is_true(bird.is_resting and not heard.any(func(at: Vector3) -> bool: return at.distance_to(bird.at) < 2), "birds stay while nobody comes")
	is_true(highest > 0.03 and highest < 0.2, "it hops: %s" % highest)
	var before := bird.at
	var visitor := someone(bird.at + Vector3(2, 0, 0))
	visitor.still = 0
	for i in 20: go(creatures, [visitor], 0, 0)
	is_true(not bird.is_resting and not heard.is_empty(), "one flies off")
	for i in 600: go(creatures, [visitor], 0, 0)
	var far := bird.at.distance_to(before)
	is_true(bird.is_resting and far > 5 and far < 30, "it lands somewhere else: %s" % far)
	is_near(bird.at.y, land.terrain_height(bird.at.x, bird.at.z), "on the ground", 0.08)
	creatures.free()

func sleep() -> void:
	var creatures := await made(meadow())
	camera.global_position = on_ground(land.spawn.x, land.spawn.z) + Vector3.UP * 2
	var out := func() -> Array: return [creatures.bee_near(camera.global_position) != null, not creatures.birds().is_empty(), not creatures.gulls().is_empty()]
	for i in 60: go(creatures, [], 0, 0)
	is_equal(out.call(), [true, true, true], "by day")
	for i in 60: go(creatures, [], 1, 0)
	is_equal(out.call(), [false, false, false], "at night")
	for i in 60: go(creatures, [], 0, 1)
	is_equal(out.call(), [false, true, true], "in the rain")
	creatures.season = "winter"
	for i in 60: go(creatures, [], 0, 0)
	is_equal(out.call(), [false, true, true], "in winter")
	creatures.are_shown = false
	is_equal(out.call(), [false, false, false], "switched off")
	creatures.free()

# Whether all of them move smoothly, without any jumps, and turn no faster than they can
func steps() -> void:
	var creatures := await made(meadow())
	camera.global_position = on_ground(land.spawn.x, land.spawn.z) + Vector3.UP * 2
	go(creatures, [], 0, 0)
	var fastest := {}
	var before := {}
	for i in 3000:
		go(creatures, [], 0, 0)
		var now := {}
		for flock in creatures._flocks:
			for critter in flock.near:
				# Those that nobody sees wait for a while until they go on
				if critter.owed > 0 and before.has(critter):
					now[critter] = before[critter]
					continue
				if before.has(critter): fastest[flock.name] = maxf(fastest.get(flock.name, 0.0), before[critter].at.distance_to(critter.at) / (STEP * (i - before[critter].step)))
				now[critter] = { at = critter.at, step = i }
		before = now
	print("  fastest: ", fastest)
	for kind: String in fastest: is_true(fastest[kind] < (12 if kind == "birds" else 8), "%s jumps: %s m/s" % [kind, fastest[kind]])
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
				go(creatures, visitors, 0, 0)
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
		go(creatures, [], 0, 0)
		var top := creatures.top_of(bug.lives_on, bug.at.x, bug.at.z)
		off = maxf(off, absf(top - bug.at.y) if not is_nan(top) else 1.0)
		walked += before.distance_to(bug.at)
		before = bug.at
	is_true(off < 0.03, "ladybugs stay on their %s: %s off" % [bug.lives_on.kind, off])
	is_true(walked > 1, "they walk: %s" % walked)
	creatures.free()

# Whether two screens show the same, one of which was there from the start, and the other one came later
func together() -> void:
	const LATER := 20.0
	const UNTIL := 60.0
	# So long after someone came, all small ones are where they are on other screens
	const SETTLES := 12.0
	# Someone still walks by, and not everyone sees that in the same frame, in metres
	const NEARLY := 0.3
	var visitor := someone(on_ground(land.spawn.x, land.spawn.z))
	visitor.id = "someone"
	camera.global_position = visitor.at + Vector3.UP * 2
	var first := await made(meadow())
	var second := await made(meadow())
	var most := {}
	var time := 0.0
	while time < UNTIL:
		time += STEP
		# Walks around, and scares some
		visitor.at = on_ground(land.spawn.x + sin(time * 0.3) * 8, land.spawn.z + cos(time * 0.3) * 8)
		visitor.head = visitor.at + Vector3.UP * TALL
		visitor.still = 0 if time < UNTIL / 2 else 5
		go(first, [visitor], 0, 0)
		if time < LATER: continue
		second.update(STEP, [visitor], 0, 0, camera)
		if time < UNTIL / 2 + SETTLES: continue
		for flock in first._flocks:
			var others: Flock = second.get_node(NodePath(flock.name))
			for critter in flock.near:
				if critter.at.distance_to(camera.global_position) < 12: most[flock.name] = maxf(most.get(flock.name, 0.0), critter.at.distance_to(others.critters[critter.number].at))
	print("  apart at most, in metres: ", most)
	is_true(most.size() > 2, "there are animals around")
	for kind: String in most: is_true(most[kind] < NEARLY, "%s are in other places: %s m" % [kind, most[kind]])
	first.free()
	second.free()

# Whether birds that some people run after go to the same places on two screens, one of which hears of everyone later and shows half as many
# pictures. They can't always.
func chased() -> void:
	const PEOPLE := 12
	const SECONDS := 90.0
	const PACE := 4.5
	# After a bird for so many seconds out of so many, and how far they go for one, in metres
	const RUNS := 6.0
	const EVERY := 10.0
	const FAR := 20.0
	# How many steps later the second screen hears of them
	const LATER := 3
	const APART := 2.0
	const ALLOWED := 0.08
	var both: Array[Creatures] = [await made(meadow()), await made(meadow())]
	var birds := both[0].all_birds
	var around := func(spot: Vector3) -> int: return birds.critters.filter(func(one: Critter) -> bool: return one.at.distance_to(spot) < FAR).size()
	go(both[0], [], 0, 0)
	for one in birds.critters:
		one.trip.follow(SharedTime.exact)
		one.at = one.trip.stop
	var middle: Vector3 = birds.critters.map(func(one: Critter) -> Vector3: return one.at).reduce(func(best: Vector3, spot: Vector3) -> Vector3: return spot if around.call(spot) > around.call(best) else best)
	camera.global_position = middle + Vector3.UP * 2
	var random := PawRandom.new(5)
	var folk: Array[Array] = [[] as Array[Visitor], [] as Array[Visitor]]
	var at: Array[Vector3] = []
	for i in PEOPLE:
		at.append(on_ground(middle.x + random.between(-FAR, FAR) / 2, middle.z + random.between(-FAR, FAR) / 2))
		for list: Array[Visitor] in folk:
			list.append(someone(at[i]))
			list[i].id = str(i)
	var past: Array[Array] = []
	var seen := 0
	var apart := 0
	var flew := 0
	for i in roundi(SECONDS / STEP):
		if fmod(i * STEP, EVERY) < RUNS:
			for k in PEOPLE:
				var goal := middle
				var least := FAR
				for one in birds.near:
					var far := Vector2(one.at.x - at[k].x, one.at.z - at[k].z).length()
					if not one.is_resting or far >= least or one.at.distance_to(middle) > FAR * 1.5: continue
					least = far
					goal = one.at
				var way := Vector2(goal.x - at[k].x, goal.z - at[k].z).limit_length(PACE * STEP)
				if not land.is_blocked(at[k].x + way.x, at[k].z + way.y): at[k] = on_ground(at[k].x + way.x, at[k].z + way.y)
		past.append(at.duplicate())
		if past.size() > LATER + 1: past.pop_front()
		SharedTime.exact += STEP
		for s in 2:
			if s and i % 2: continue
			for k in PEOPLE:
				var visitor: Visitor = folk[s][k]
				var now: Vector3 = past[0 if s else -1][k]
				visitor.still = visitor.still + STEP * (1 + s) if visitor.at.is_equal_approx(now) else 0.0
				visitor.at = now
				visitor.head = now + Vector3.UP * TALL
			both[s].update(STEP * (1 + s), folk[s], 0, 0, camera)
		if i % 2: continue
		for one in birds.near:
			seen += 1
			flew += int(not one.is_resting)
			apart += int(one.at.distance_to(both[1].all_birds.critters[one.number].at) > APART)
	print("  birds with %d people after them: %.1f %% of the time in the air, %.1f %% more than %.0f m apart on two screens" % [PEOPLE, 100.0 * flew / seen, 100.0 * apart / seen, APART])
	is_true(flew > 0.1 * seen, "they fly off")
	is_true(apart < ALLOWED * seen, "they are where they are on another screen")
	for creatures in both: creatures.free()

# Whether there are as many as in the first Pawfire, that look the same and sleep at the same times. They go other ways: around everything.
func as_in_pawfire() -> void:
	var wanted: Dictionary = kept("creatures")
	var flowers := PackedVector3Array()
	for one: Array in wanted.flowers: flowers.append(Vector3(one[0], one[1], one[2]))
	var creatures := await made(flowers)
	for kind: String in wanted.trips:
		var flock: Flock = creatures.get_node(kind)
		is_equal(flock.critters.size(), wanted.trips[kind].size(), "as many " + kind)
		var same := 0
		for i in flock.critters.size():
			var one: Dictionary = wanted.trips[kind][i]
			var critter := flock.critters[i]
			same += int(absf(critter.size - one.size) < 0.001 and absf(critter.bedtime - one.bedtime) < 0.001)
		is_equal(same, flock.critters.size(), "%s like those in the first Pawfire" % kind)
	creatures.free()

# The trips that were planned beforehand are still those that would come out, in all seasons and with any settings. If not,
# tools/bakery/trips.gd has to run again.
func known() -> void:
	var trips := KnownTrips.of(land)
	var kinds: Array[String] = ["dragonflies", "birds", "butterflies", "bees"]
	for plants: StringName in [&"few", &"all"]:
		var nature := Nature.new()
		nature.plants = plants
		root.add_child(nature)
		await nature.make(land, INF)
		for season in SeasonLook.NATURES:
			nature.season = season
			var about := "%s with %s plants" % [season, plants]
			var creatures := Creatures.new()
			creatures.bushes = nature.growing.bushes()
			creatures.flowers = nature.growing.shared_flowers
			# With other settings it only has to find them
			creatures.uses_known = plants == &"few"
			root.add_child(creatures)
			var from := Time.get_ticks_usec()
			await creatures.make(land, INF)
			if plants == &"few": print("  %s: %.0f ms" % [about, (Time.get_ticks_usec() - from) / 1000.0])
			var stands := KnownTrips.number_of(creatures.obstacles)
			var grows := KnownTrips.number_with(stands, creatures.flower_map.flowers)
			for kind in kinds:
				var depends_on := grows if kind == "butterflies" or kind == "bees" else stands
				var critters: Array[Critter] = creatures.get_node(kind).critters
				var others := 0
				for critter in critters:
					var trip := trips.find(kind, depends_on, critter.number)
					var is_same := trip != null and trip.packed() == (critter.next_trip if critter.next_trip else critter.trip).packed()
					others += int(not is_same)
				is_equal(others, 0, "other trips of %s in %s" % [kind, about])
			creatures.free()
		nature.free()
