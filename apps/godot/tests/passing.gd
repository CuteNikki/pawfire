extends "res://tests/checks.gd"
# Whether animals go through what stands on an island: everything that moves by itself, against the triangles that are really drawn
# (solid_world.gd), for minutes, on small islands and everyone's, and with what stands there at any holiday.
#   -- --island=large:5   only that one    --minutes=2    --tell   says where it happened most
# With people it's about what they make the animals do: fly off, make way, and come to a head.

const SolidWorld := preload("res://tests/solid_world.gd")
const STEP := 1.0 / 30
# Every so many steps it looks where they went
const LOOKS := 2
# From one time of the day to the next, for them to be elsewhere, in seconds
const LATER := 1234.5
const TIMES := 4
const ISLANDS: Array[String] = ["small:7", "huge:153"]
# How big each one is around its middle, in metres. Its wings may get a little closer than that.
const SIZES := { butterflies = 0.07, bees = 0.03, dragonflies = 0.08, birds = 0.1, gulls = 0.35, bats = 0.25, ghosts = 0.4, fireflies = 0.03 }
# How often it may still happen, a hundred of them in a minute
const ALLOWED := 0.35
const TALL := 1.1
const PEOPLE := 24

var world: SolidWorld
var land: Land
var camera := Camera3D.new()
# How often each kind went through each thing, how many looks it was in one, and how many there were
var went := {}
var was_in := {}
var looks := {}
var places := {}
var tells := false

func _option(name: String, usual: String) -> String:
	for one in OS.get_cmdline_user_args(): if one.begins_with("--%s=" % name): return one.get_slice("=", 1)
	return usual

func run() -> void:
	root.add_child(camera)
	tells = "--tell" in OS.get_cmdline_user_args()
	var only := _option("island", "")
	var minutes := float(_option("minutes", "1"))
	for island in [only] if only else ISLANDS:
		await _on(StringName(island.get_slice(":", 0)), int(island.get_slice(":", 1)), minutes)

func _on(size: StringName, number: int, minutes: float) -> void:
	land = Land.new(size, number)
	Here.settle(land)
	var nature := Nature.new()
	var things := Things.new()
	var lamps := Lamps.new()
	var boards := Boards.new()
	for node: Node in [nature, things, boards]: root.add_child(node)
	await nature.make(land, INF)
	await things.make(land, Here.extras, lamps, INF)
	boards.make(land)
	world = SolidWorld.new()
	for node in nature.get_children(): if node is Crowd: world.add_crowd(node)
	for kind in nature.growing.kinds: if not world.SOFT.has(kind.name): world.add_crowd(kind.crowd)
	world.add_things(things)
	for season in SolidWorld.SEASONS: await world.add_season(things, Here.extras, season)
	for i in 2: await physics_frame
	var creatures := Creatures.new()
	creatures.log_top = things.log_top
	creatures.bushes = nature.growing.bushes()
	root.add_child(creatures)
	await creatures.make(land, INF)
	# All of them move, wherever the camera is
	for flock in creatures._flocks: flock.seen = Flock.EVERYWHERE
	Creatures.shape("birds")
	for with_people: bool in [false, true]:
		went.clear(); was_in.clear(); looks.clear(); places.clear()
		for time in TIMES:
			SharedTime.exact = 100000 + LATER * time * (1.5 if with_people else 1.0)
			nature.season = [&"summer", &"spring", &"fall", &"summer"][time]
			creatures.flowers = nature.growing.shared_flowers
			while creatures._unplanned: creatures._plan_one()
			await _fly(creatures, minutes * 60 / TIMES, with_people)
		if not with_people:
			_light_up(nature.growing.shared_flowers, minutes * 60, creatures.obstacles)
			await _haunt(things, minutes * 60)
		_tell("%s %d%s" % [size, number, " with people" if with_people else ""])
	for node: Node in [creatures, things, nature, boards]: node.queue_free()
	world.free_all()
	await process_frame

func _fly(creatures: Creatures, seconds: float, with_people: bool) -> void:
	var visitors: Array[Visitor] = []
	var random := PawRandom.new(9)
	if with_people:
		for i in PEOPLE:
			var visitor := Visitor.new()
			visitor.id = str(i)
			var spot := creatures.find_meadow(random)
			# Half of them sit by a flower, for a butterfly to come
			if i % 2 and creatures.flowers: spot = creatures.flowers[floori(random.next() * creatures.flowers.size())]
			visitor.at = creatures.on_ground(spot.x, spot.z)
			visitors.append(visitor)
	var before: Dictionary[Critter, Vector3] = {}
	var middle := land.spawn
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
		camera.global_position = visitors[i / 90 % visitors.size()].at + Vector3.UP * 2 if with_people else Vector3(middle.x, 3, middle.z)
		creatures.update(STEP, visitors, 0, 0, camera)
		if i % LOOKS: continue
		for flock in creatures._flocks:
			if flock == creatures.ladybugs: continue
			for critter in flock.near:
				if before.has(critter) and critter.awake > 0: _look(flock.name, critter.number, before[critter], critter.at)
				before[critter] = critter.at

func _look(kind: String, number: int, from: Vector3, to: Vector3, mask := SolidWorld.ALWAYS | 0xfe) -> void:
	looks[kind] = looks.get(kind, 0) + 1
	# Put somewhere else, as the time was another one
	if from.distance_to(to) > 3: return
	var what := world.through(from, to, mask)
	if not what and to.y < land.terrain_height(to.x, to.z) - 0.02: what = "ground"
	if what: _note(went, kind, what, number, to)
	var touched := world.touches(to, SIZES[kind], mask)
	if touched: _note(was_in, kind, touched, number, to)

func _note(where: Dictionary, kind: String, what: String, number: int, at: Vector3) -> void:
	if not where.has(kind): where[kind] = {}
	where[kind][what] = where[kind].get(what, 0) + 1
	if where == went: places["%s %d through %s" % [kind, number, what]] = [places.get("%s %d through %s" % [kind, number, what], [0])[0] + 1, at.snapped(Vector3.ONE * 0.1)]

func _light_up(flowers: PackedVector3Array, seconds: float, obstacles: Obstacles) -> void:
	var fireflies := Fireflies.new()
	fireflies.settle(flowers, land, obstacles)
	for i in Fireflies.COUNT:
		for k in range(1, roundi(seconds * 4)): _look("fireflies", i, fireflies.spot(i, (k - 1) / 4.0), fireflies.spot(i, k / 4.0))
	fireflies.free()

func _haunt(things: Things, seconds: float) -> void:
	things.season = &"halloween"
	while not things.decorations.is_made(): await process_frame
	var mask := SolidWorld.ALWAYS | SolidWorld.FIRST_SEASON << SolidWorld.SEASONS.find(&"halloween")
	for one in things.decorations.party.moving:
		var kind := "ghosts" if one is Ghosts else "bats"
		var spot := func(i: int, time: float) -> Vector3: return one.spot(i, time) if one is Ghosts else one.spot(one.bats[i], time)
		for i: int in one.copies.instance_count:
			for k in range(1, roundi(seconds * 15)): _look(kind, i, spot.call(i, SharedTime.exact + (k - 1) / 15.0), spot.call(i, SharedTime.exact + k / 15.0), mask)

func _tell(where: String) -> void:
	print(where)
	for kind: String in looks:
		var times := 0
		for one: int in went.get(kind, {}).values(): times += one
		var inside := 0
		for one: int in was_in.get(kind, {}).values(): inside += one
		var per_second := { fireflies = 4.0 }.get(kind, 15.0) as float
		var often: float = times / (looks[kind] / per_second / 60) * 100
		print("  %-12s through something %7.2f times a minute for 100 of them, touching %6.3f %% of the time. %s" % [kind, often, 100.0 * inside / looks[kind], went.get(kind, {})])
		is_true(often <= ALLOWED, "%s go through things on %s" % [kind, where])
	if not tells: return
	print("    touched: ", was_in)
	var most := places.keys()
	most.sort_custom(func(a: String, b: String) -> bool: return places[a][0] > places[b][0])
	for one: String in most.slice(0, 25): print("    ", one, " ", places[one])
