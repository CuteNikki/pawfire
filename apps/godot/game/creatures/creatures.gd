class_name Creatures
extends Node3D
# Everything on an island that has a life of its own: butterflies, bees, ladybugs, dragonflies, birds and gulls (creatures.ts of
# Pawfire). It only looks nice, but everyone sees the same: where an animal goes is up to its `Trip` and `SharedTime`, and it only
# makes way for people.
#
#   var creatures := Creatures.new()
#   creatures.took_off.connect(...)                          # a bird flies off, for the sound of its wings
#   creatures.flowers = nature.growing.flowers               # the tops of all flowers. Again when the season or the setting changes them.
#   creatures.log_top = things.log_top                       # once those are made: how high a log is, for ladybugs to walk on it
#   add_child(creatures)
#   await creatures.make(Here.land)
#   # Before every picture, with a `Visitor` for everyone who's there:
#   creatures.update(seconds, visitors, dark, shelters, camera)
#
# To go to another island, free this one and make a new one. Only animals around the camera move. Everyone's `Visitor.head` may be
# a rough guess, except for `host`, who has a butterfly on their head or on its way there.

# A bird flies off, because someone came too close
signal took_off(at: Vector3)
# Which one, and to where. This one is for whoever wants to follow it.
signal flew_up(critter: Critter, to: Vector3)

# How many there are on an island with this much land, in square metres. Few enough ladybugs that it's nice to find one.
const LAND := 5000.0
const COUNTS := { butterflies = 26, bees = 18, ladybugs = 7, dragonflies = 12, birds = 14 }
# How far the small ones stay away from tents: where they go, and on the way there, and how closely they look at that, in metres
const ROOF_MARGIN := 0.35
const ROOF_WINGS := 0.12
const ROOF_STEP := 0.3
# Further than this from its middle no roof gets, for one that isn't scaled, and this close to one they watch out for it
const ROOF_REACH := 4.0
const ROOF_NEAR := 1.0
# Whoever is further from the camera than this has no animals around them that move, in metres
const MEETS := 55.0
# If the camera moved further than this between two pictures it's somewhere else, in metres
const JUMPS := 5.0
# When the time is suddenly another one by more than this, in seconds, all animals are put where they should be
const TIME_JUMPS := 1.0
# How long it thinks of other ways for them in each frame, in milliseconds, and how far away roofs matter, in metres
const PLANS := 1.0
const ROOF_FAR := 16.0
# After this long the time for shaders starts over, in seconds: all wings beat a multiple of 0.2 times in TAU seconds
const STARTS_OVER := TAU * 5
# How often it looks which birds are awake, in seconds
const LISTENS := 0.5
# A shore is this high, in metres, and it looks for one so many times
const SHORE := Vector2(-0.8, 0.3)
const TRIES := 400
# A log to those without `log_top`: where its middle is, how round and how long it is, in metres
const LOG_MIDDLE := 0.24
const LOG_RADIUS := 0.28
const LOG_HALF := 0.95
# Where those are who aren't anywhere yet
const NOWHERE := Vector3(0, -1000, 0)
# How long it works on them in each frame while they're made, in milliseconds
const WORKS := 8.0

var land: Land
# The nature of the season: 'spring', 'summer', 'fall' or 'winter', when only birds are out
var season := "summer"
# The setting `animals`
var are_shown := true:
	set(value):
		are_shown = value
		visible = value
var flowers: PackedVector3Array:
	get: return flower_map.flowers
	set(value):
		if value == flower_map.flowers: return
		flower_map = FlowerMap.new(value)
		if is_made: _plan_again()
var log_top := Callable()
var is_made := false
# Who has a butterfly on their head, or on its way there, or null
var host: Visitor:
	get: return butterflies.host
# The time everyone shares, as of the last update
var time := -INF

# For the flocks
var flower_map := FlowerMap.new()
var people: Array[Visitor] = []
var material := ShaderMaterial.new()
var butterflies := Butterflies.new(self, material)
var bees := Bees.new(self, material)
var ladybugs := Ladybugs.new(self, material)
var dragonflies := Dragonflies.new(self, material)
var all_birds := Birds.new(self, material)
var all_gulls := Gulls.new(self, material)
var _flocks: Array[Flock] = [butterflies, bees, ladybugs, dragonflies, all_birds, all_gulls]
var _roofs: Array[Prop] = []
# Those who have to go other ways, now that there are other flowers
var _unplanned: Array[Critter] = []
var _eye := Vector3.INF
var _listens_in := 0.0
var _awake_birds := PackedVector3Array()

static func shape(kind: String) -> ArrayMesh: return (load("res://made/creatures/creatures.res") as CreatureShapes).meshes[kind]

func _init() -> void:
	name = "Creatures"
	material.shader = load("res://game/creatures/creature.gdshader")
	for flock in _flocks: add_child(flock)

func make(its_land: Land, milliseconds := WORKS) -> void:
	land = its_land
	_roofs.assign(land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"tent" or prop.kind == &"shelter"))
	var pause := Pause.new(milliseconds)
	await _settle(dragonflies, dragonflies.plan, Dragonflies.TINTS, pause)
	await _settle(all_birds, all_birds.plan, Birds.TINTS, pause)
	var climbed := land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"log" or prop.kind == &"rock")
	if climbed:
		var chosen: Array[Prop] = []
		var plan := func(number: int) -> Trip:
			var random := Flock.chances_of(["ladybugs", number])
			chosen.append(climbed[int(random.next() * climbed.size())])
			return ladybugs.plan(chosen[-1], random)
		await _settle(ladybugs, plan, Ladybugs.TINTS, pause)
		for critter in ladybugs.critters: critter.lives_on = chosen[critter.number]
	var circles: Array[Trip] = []
	for i in Gulls.COUNT: circles.append(_standing(Vector3(0, Flock.chances_of(["gulls", i]).between(Gulls.HEIGHT.x, Gulls.HEIGHT.y), 0)))
	all_gulls.settle(circles, Gulls.TINTS)
	# Those who live by flowers aren't anywhere until it's known where that is
	for flock: Flock in [butterflies, bees]:
		var nowhere: Array[Trip] = []
		for i in _many(flock.name): nowhere.append(_standing(NOWHERE))
		flock.settle(nowhere, Butterflies.TINTS if flock == butterflies else Bees.TINTS)
	_plan_again()
	while _unplanned:
		_plan_one()
		if pause.is_due(): await pause.over()
	is_made = true

# Stays where it is
static func _standing(spot: Vector3) -> Trip:
	var trip := Trip.new()
	trip.add(spot, 60)
	return trip.finish(1)

func _many(kind: String) -> int: return roundi(COUNTS[kind] * land.area / LAND)

func _settle(flock: Flock, plan: Callable, tints: Array[String], pause: Pause) -> void:
	var trips: Array[Trip] = []
	for i in _many(flock.name):
		trips.append(plan.call(i))
		if pause.is_due(): await pause.over()
	flock.settle(trips, tints)

func on_ground(x: float, z: float) -> Vector3: return Vector3(x, land.terrain_height(x, z), z)

func find_shore(random: PawRandom) -> Vector3:
	for i in TRIES:
		var spot := land.anywhere(random.next)
		var there := on_ground(spot.x, spot.z)
		if there.y > SHORE.x and there.y < SHORE.y: return there
	return on_ground(land.spawn.x, land.spawn.z)

func find_meadow(random: PawRandom) -> Vector3:
	for i in TRIES:
		var spot := land.anywhere(random.next)
		var there := on_ground(spot.x, spot.z)
		if there.y > Birds.MEADOW and is_free(there, Birds.LAND_ROOM, Birds.FROM_CAMPS): return there
	return on_ground(land.spawn.x, land.spawn.z)

# There are others in each season, and fewer if the player wants less of them. It takes a few frames until everyone knows.
func _plan_again() -> void:
	if flower_map.flowers.is_empty(): return
	_unplanned = butterflies.critters + bees.critters

func _plan_one() -> void:
	var critter: Critter = _unplanned.pop_back()
	var is_bee := critter.number < bees.critters.size() and bees.critters[critter.number] == critter
	var trip := bees.plan(critter.number) if is_bee else butterflies.plan(critter.number)
	if trip: (bees if is_bee else butterflies).send(critter, trip)

# `dark` goes from 0 by day to 1 at night, and `shelters` from 0 in nice weather to 1 when small animals stay at home: the most of
# rain, snow, lying snow and winter
func update(seconds: float, visitors: Array[Visitor], dark: float, shelters: float, camera: Camera3D) -> void:
	if not is_made or not are_shown: return
	var is_other_time := absf(SharedTime.exact - time) > TIME_JUMPS
	time = SharedTime.exact
	material.set_shader_parameter("time", fmod(time, STARTS_OVER))
	var until := Time.get_ticks_usec() + PLANS * 1000
	while _unplanned and Time.get_ticks_usec() < until: _plan_one()
	if season == "winter": shelters = 1.0
	var eye := camera.global_position
	people.clear()
	for visitor in visitors:
		if visitor.at.distance_squared_to(eye) > MEETS * MEETS: continue
		visitor.settle()
		people.append(visitor)
	var tired := maxf(dark, shelters)
	butterflies.visit(tired >= Flock.BEDTIME.x / 2)
	var is_elsewhere := is_other_time or eye.distance_squared_to(_eye) > JUMPS * JUMPS
	_eye = eye
	for flock in _flocks:
		# Birds don't mind the weather, and ladybugs sleep where they are
		var minds := dark if flock == all_birds or flock == all_gulls else (shelters if flock == ladybugs else tired)
		if is_elsewhere: flock.look_again(eye, minds, is_other_time)
		flock.update(seconds, eye, minds)
	_listens_in -= seconds
	if _listens_in > 0: return
	_listens_in = LISTENS
	_awake_birds.clear()
	for critter in all_birds.critters: if dark < critter.bedtime: _awake_birds.append(critter.at)

# Whether a butterfly sits on this visitor's head right now
func sits_on(visitor: Visitor) -> bool: return are_shown and butterflies.sits_on(visitor)

# The butterfly that is closest to a spot at a time on the server's clock, in seconds, within so many metres, or null. That is up to
# their trips, as they never fly quite the same.
func butterfly_near(spot: Vector3, time: float, within: float) -> Critter:
	if not is_made or not are_shown: return null
	var best: Critter
	var least := within * within
	for critter in butterflies.critters:
		if critter.awake < 0.5: continue
		var trip := critter.trip
		trip.follow(time)
		var at := trip.from.lerp(trip.stop, trip.done())
		trip.follow(SharedTime.exact)
		var away := Vector2(at.x - spot.x, at.z - spot.z).length_squared()
		if away >= least: continue
		least = away
		best = critter
	return best

# Where those that are awake are, for their sounds
func birds() -> PackedVector3Array: return _awake_birds if are_shown else PackedVector3Array()

func gulls() -> PackedVector3Array:
	var found := PackedVector3Array()
	if are_shown: for critter in all_gulls.near: if critter.awake > 0.5: found.append(critter.at)
	return found

# The bee that is the closest to a spot, or null while they sleep. It doesn't know about those far from the camera.
func bee_near(ears: Vector3) -> Variant:
	var closest: Variant = null
	var least := INF
	if not are_shown: return null
	for critter in bees.near:
		var far := critter.at.distance_squared_to(ears)
		if critter.awake < 0.5 or far > least: continue
		least = far
		closest = critter.at
	return closest

# Whether nothing stands within `margin` metres of a spot, and it's `beyond` as many of any camp and off the ways
func is_free(spot: Vector3, margin: float, beyond: float) -> bool:
	if land.camp_distance(spot.x, spot.z) < beyond or land.is_on_path(spot.x, spot.z, margin): return false
	for prop in land.near(spot.x, spot.z):
		var apart := prop.radius + margin
		if (prop.x - spot.x) ** 2 + (prop.z - spot.z) ** 2 < apart * apart: return false
	return true

# Whether someone is so close to a spot that there's not that much room, in metres
func is_taken(spot: Vector3, room: float) -> bool:
	for visitor in people: if visitor.is_shown and visitor.away_from(spot) < room: return true
	return false

# Those a small one that lives somewhere has to watch out for
func roofs_near(home: Vector3) -> Array[Prop]:
	return _roofs.filter(func(roof: Prop) -> bool: return Vector2(roof.x - home.x, roof.z - home.z).length() < ROOF_FAR)

# Whether a small one gets from one spot to another without flying through a tent
func is_clear(from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var close: Array[Prop] = []
	for roof in _roofs:
		var middle := Vector2(roof.x, roof.z)
		if Geometry2D.get_closest_point_to_segment(middle, a, b).distance_to(middle) < ROOF_REACH * roof.scale + ROOF_NEAR: close.append(roof)
	for roof in close:
		var steps := ceili(a.distance_to(b) / ROOF_STEP)
		for i in range(1, steps + 1):
			var spot := a.lerp(b, i / float(steps))
			# It may be close to one already
			if Roofs.outside(roof, spot.x, spot.y, ROOF_MARGIN if i == steps else ROOF_WINGS) <= 0: return false
	return true

# How high the log or rock is that a ladybug lives on, or NAN next to it
func top_of(prop: Prop, x: float, z: float) -> float:
	if prop.kind == &"log" and log_top.is_valid(): return log_top.call(prop, x, z)
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var across := dx * cos(prop.rotation) - dz * sin(prop.rotation)
	var along := dx * sin(prop.rotation) + dz * cos(prop.rotation)
	if prop.kind == &"rock":
		var height := RockShapes.height_at(prop.shape, across, along)
		return prop.y + height * prop.scale if height > -INF else NAN
	if absf(across) > LOG_HALF or absf(along) > LOG_RADIUS: return NAN
	return prop.y + (LOG_MIDDLE + sqrt(LOG_RADIUS ** 2 - along ** 2)) * prop.scale
