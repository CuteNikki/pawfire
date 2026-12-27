extends "res://tests/checks.gd"
# Whether animals go through what stands on an island: everything that moves by itself, against the triangles that are really drawn
# (solid_world.gd), on islands of every size, and with what stands there at any holiday. Those that have a trip go all of it, there
# and back, one after the other, and everyone else moves for a while.
#   -- --island=large:5   only that one, also with people    --minutes=2    --tell   says where it happened most
# With people it's about what they make the animals do: fly off, make way, and come to a head.

const SolidWorld := preload("res://tests/solid_world.gd")
const STEP := 1.0 / 30
# Every so many steps it looks where they went
const LOOKS := 2
# From one time of the day to the next, for them to be elsewhere, in seconds
const LATER := 1234.5
const SEASONS: Array[StringName] = [&"summer", &"spring", &"fall", &"summer"]
const ISLANDS: Array[String] = ["small:7", "small:101", "small:404", "medium:9", "medium:31", "large:33", "large:777", "huge:153"]
const WITH_PEOPLE: Array[String] = ["small:7", "huge:153"]
# How big each one is around its middle, in metres. Its wings may get a little closer than that.
const SIZES := { butterflies = 0.05, bees = 0.03, dragonflies = 0.06, birds = 0.09, gulls = 0.35, bats = 0.25, ghosts = 0.33, fireflies = 0.03 }
# How high up the middle of a bird is, in metres
const MIDDLE := 0.12
# How often in a second it looks where those are that nobody can stop
const PER_SECOND := { fireflies = 4.0, bats = 15.0, ghosts = 15.0 }
# Someone who comes may still make them go through something, a hundred of them so often in a minute. Without anyone it must not happen.
const ALLOWED := 0.35
# Which part of the time they may touch something while they move. Ghosts brush past a roof now and then, on the same ways as in Pawfire.
const TOUCHES := 0.0005
const TOUCHES_AS := { ghosts = 0.01 }
# Longer than anyone takes to get to the last place of their trip, in seconds
const GETS_BACK := 5.0
const TALL := 1.1
const PEOPLE := 24
const ANY := 0xff

var world: SolidWorld
var land: Land
var camera := Camera3D.new()
# How often each kind went through each thing, how many looks it was in one, and how many there were
var went := {}
var was_in := {}
var looks := {}
# Who stays inside of what
var stays := {}
var places := {}
var tells := false

func _option(name: String, usual: String) -> String:
	for one in OS.get_cmdline_user_args(): if one.begins_with("--%s=" % name): return one.get_slice("=", 1)
	return usual

func run() -> void:
	root.add_child(camera)
	tells = "--tell" in OS.get_cmdline_user_args()
	var only := _option("island", "")
	var seconds := float(_option("minutes", "1")) * 60
	for island: String in [only] if only else ISLANDS: await _on(island, seconds, only or WITH_PEOPLE.has(island))

func _on(island: String, seconds: float, has_people: bool) -> void:
	land = Land.new(StringName(island.get_slice(":", 0)), int(island.get_slice(":", 1)))
	Here.settle(land)
	var nature := Nature.new()
	var things := Things.new()
	for node: Node in [nature, things]: root.add_child(node)
	await nature.make(land, INF)
	await things.make(land, Here.extras, Lamps.new(), INF)
	world = SolidWorld.new()
	for node in nature.get_children(): if node is Crowd: world.add_crowd(node)
	for kind in nature.growing.kinds: if not world.SOFT.has(kind.name): world.add_crowd(kind.crowd)
	world.add_things(things)
	world.add_games(land)
	for season in SolidWorld.SEASONS: await world.add_season(things, Here.extras, season)
	for i in 2: await physics_frame
	var creatures := Creatures.new()
	creatures.log_top = things.log_top
	creatures.bushes = nature.growing.bushes()
	creatures.flowers = nature.growing.shared_flowers
	root.add_child(creatures)
	await creatures.make(land, INF)
	# All of them move, wherever the camera is
	for flock in creatures._flocks: flock.seen = Flock.EVERYWHERE
	Creatures.shape("birds")
	for flock: Flock in [creatures.all_birds, creatures.butterflies, creatures.bees, creatures.dragonflies]:
		for critter in flock.critters: _go_around(creatures, flock, critter)
	_circle(creatures, seconds)
	_light_up(nature.growing.shared_flowers, seconds, creatures.obstacles)
	await _haunt(things, seconds)
	_tell(island, 0)
	if has_people:
		for i in SEASONS.size():
			SharedTime.exact = 100000 + LATER * i
			nature.season = SEASONS[i]
			creatures.flowers = nature.growing.shared_flowers
			while creatures._unplanned: creatures._plan_one()
			_meet(creatures, seconds / SEASONS.size())
		_tell(island + " with people", ALLOWED)
	for node: Node in [creatures, things, nature]: node.queue_free()
	world.free_all()
	await process_frame

# All of its trip, from the first place on
func _go_around(creatures: Creatures, flock: Flock, critter: Critter) -> void:
	var trip := critter.trip
	SharedTime.exact = trip._long * (ceilf(100000 / trip._long) - trip.begins)
	trip.follow(SharedTime.exact)
	flock.put(critter)
	var before := critter.at
	for i in roundi((trip._long + GETS_BACK) / STEP):
		SharedTime.exact += STEP
		creatures.time = SharedTime.exact
		trip.follow(SharedTime.exact)
		flock.move(critter, STEP)
		if i % LOOKS or critter.at == before: continue
		_look(flock.name, critter.number, before, critter.at, ANY, critter.is_resting or trip.done() == 1)
		before = critter.at

func _circle(creatures: Creatures, seconds: float) -> void:
	var before: Dictionary[Critter, Vector3] = {}
	camera.global_position = Vector3(land.spawn.x, TALL, land.spawn.z)
	for i in roundi(seconds / STEP):
		SharedTime.exact += STEP
		creatures.update(STEP, [], 0, 0, camera)
		if i % LOOKS: continue
		for critter in creatures.all_gulls.near:
			if before.has(critter): _look("gulls", critter.number, before[critter], critter.at)
			before[critter] = critter.at

func _light_up(flowers: PackedVector3Array, seconds: float, obstacles: Obstacles) -> void:
	var fireflies := Fireflies.new()
	fireflies.settle(flowers, land, obstacles)
	for i in Fireflies.COUNT: _follow("fireflies", i, seconds, func(time: float) -> Vector3: return fireflies.spot(i, time))
	fireflies.free()

func _haunt(things: Things, seconds: float) -> void:
	things.season = &"halloween"
	while not things.decorations.is_made(): await process_frame
	var mask := SolidWorld.ALWAYS | SolidWorld.FIRST_SEASON << SolidWorld.SEASONS.find(&"halloween")
	for one in things.decorations.party.moving:
		for i: int in one.copies.instance_count:
			if one is Ghosts: _follow("ghosts", i, seconds, func(time: float) -> Vector3: return one.spot(i, time), mask)
			else: _follow("bats", i, seconds, func(time: float) -> Vector3: return one.spot(one.bats[i], time), mask)

func _follow(kind: String, number: int, seconds: float, spot: Callable, mask := ANY) -> void:
	var before: Vector3 = spot.call(0.0)
	for k in range(1, roundi(seconds * PER_SECOND[kind])):
		var now: Vector3 = spot.call(k / PER_SECOND[kind])
		_look(kind, number, before, now, mask)
		before = now

# Half of them walk around, and the others sit by a flower, for a butterfly to come
func _meet(creatures: Creatures, seconds: float) -> void:
	var visitors: Array[Visitor] = []
	var random := PawRandom.new(9)
	for i in PEOPLE:
		var visitor := Visitor.new()
		visitor.id = str(i)
		var spot := creatures.find_meadow(random)
		if i % 2 and creatures.flowers: spot = creatures.flowers[floori(random.next() * creatures.flowers.size())]
		visitor.at = creatures.on_ground(spot.x, spot.z)
		visitors.append(visitor)
	var before: Dictionary[Critter, Vector3] = {}
	for i in roundi(seconds / STEP):
		SharedTime.exact += STEP
		for k in visitors.size():
			var visitor := visitors[k]
			if k % 2: visitor.still += STEP + (30.0 if i == 0 else 0.0)
			else:
				var way := visitor.at.x * 0.13 + k + i * STEP * 0.4
				var next := visitor.at + Vector3(sin(way), 0, cos(way)) * 2.2 * STEP
				if not land.is_blocked(next.x, next.z): visitor.at = creatures.on_ground(next.x, next.z)
			visitor.head = visitor.at + Vector3.UP * TALL
		# The camera is where someone is, or people would be too far away to be seen
		camera.global_position = visitors[i / 90 % visitors.size()].at + Vector3.UP * 2
		creatures.update(STEP, visitors, 0, 0, camera)
		if i % LOOKS: continue
		for flock in creatures._flocks:
			if flock == creatures.ladybugs: continue
			for critter in flock.near:
				if before.has(critter) and critter.awake > 0: _look(flock.name, critter.number, before[critter], critter.at)
				before[critter] = critter.at

func _look(kind: String, number: int, from: Vector3, to: Vector3, mask := ANY, is_staying := false) -> void:
	looks[kind] = looks.get(kind, 0) + 1
	# Put somewhere else, as the time was another one
	if from.distance_to(to) > 3: return
	var what := world.through(from, to, mask)
	if not what and to.y < land.terrain_height(to.x, to.z) - 0.02: what = "ground"
	if what: _note(went, kind, what, number, to)
	var touched := world.touches(to + (Vector3.UP * MIDDLE if kind == "birds" else Vector3.ZERO), SIZES[kind], mask)
	if touched: _note(stays if is_staying else was_in, kind, touched, number, to)

func _note(where: Dictionary, kind: String, what: String, number: int, at: Vector3) -> void:
	if not where.has(kind): where[kind] = {}
	where[kind][what] = where[kind].get(what, 0) + 1
	var said := "%s %d %s %s" % [kind, number, "through" if where == went else ("stays in" if where == stays else "touches"), what]
	places[said] = [places.get(said, [0])[0] + 1, at.snapped(Vector3.ONE * 0.1)]

static func _count(of: Dictionary, kind: String) -> int:
	var all := 0
	for one: int in of.get(kind, {}).values(): all += one
	return all

func _tell(where: String, allowed: float) -> void:
	print("%s, after %.1f s" % [where, Time.get_ticks_msec() / 1000.0])
	for kind: String in looks:
		var often: float = _count(went, kind) / (looks[kind] / (PER_SECOND.get(kind, 1 / STEP / LOOKS) as float) / 60) * 100
		var touching := _count(was_in, kind) / float(looks[kind])
		print("  %-12s through something %5.2f times a minute for 100 of them, touching %6.3f %% of the time. %s" % [kind, often, 100 * touching, went.get(kind, {})])
		is_true(often <= allowed, "%s go through things on %s" % [kind, where])
		if allowed: continue
		is_equal(stays.get(kind, {}), {}, "%s stay inside of something on %s" % [kind, where])
		is_true(touching <= TOUCHES_AS.get(kind, TOUCHES), "%s touch things on %s: %.3f %%" % [kind, where, 100 * touching])
	if tells:
		var most := places.keys()
		most.sort_custom(func(a: String, b: String) -> bool: return places[a][0] > places[b][0])
		for one: String in most.slice(0, 25): print("    ", one, " ", places[one])
	for all: Dictionary in [went, was_in, stays, looks, places]: all.clear()
