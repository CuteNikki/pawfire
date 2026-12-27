class_name Creatures
extends Node3D
# Everything on an island that has a life of its own: butterflies, bees, ladybugs, dragonflies, birds and gulls (creatures.ts of
# Pawfire). It only looks nice: every player sees their own.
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

# How many there are on an island with this much land, in square metres. Few enough ladybugs that it's nice to find one.
const LAND := 5000.0
const COUNTS := { butterflies = 26, bees = 18, ladybugs = 7, dragonflies = 12, birds = 14 }
const SEED := 404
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
		if is_made: _move_to_flowers()
var log_top := Callable()
var is_made := false
# Who has a butterfly on their head, or on its way there, or null
var host: Visitor:
	get: return butterflies.host
# In seconds
var time := 0.0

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
var _random := PawRandom.new(SEED)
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
	await _settle(dragonflies, "dragonflies", Dragonflies.TINTS, _find_shore, pause)
	await _settle(all_birds, "birds", Birds.TINTS, _find_meadow, pause)
	var climbed := land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"log" or prop.kind == &"rock")
	if climbed:
		var chosen: Array[Prop] = []
		var tops := PackedVector3Array()
		for i in _many("ladybugs"):
			var prop: Prop = climbed[int(_random.next() * climbed.size())]
			chosen.append(prop)
			var top := top_of(prop, prop.x, prop.z)
			tops.append(Vector3(prop.x, prop.y if is_nan(top) else top, prop.z))
			if pause.is_due(): await pause.over()
		ladybugs.settle(tops, Ladybugs.TINTS, _random)
		for critter in ladybugs.critters: critter.lives_on = chosen[critter.number]
	var heights := PackedVector3Array()
	for i in Gulls.COUNT: heights.append(Vector3(0, _random.between(Gulls.HEIGHT.x, Gulls.HEIGHT.y), 0))
	all_gulls.settle(heights, Gulls.TINTS, _random)
	_move_to_flowers()
	is_made = true

func _many(kind: String) -> int: return roundi(COUNTS[kind] * land.area / LAND)

func _settle(flock: Flock, kind: String, tints: Array[String], find: Callable, pause: Pause) -> void:
	var homes := PackedVector3Array()
	for i in _many(kind):
		homes.append(find.call())
		if pause.is_due(): await pause.over()
	flock.settle(homes, tints, _random)

func _anywhere() -> Vector3:
	var spot := land.anywhere(_random.next)
	return Vector3(spot.x, land.terrain_height(spot.x, spot.z), spot.z)

func _find_shore() -> Vector3:
	for i in TRIES:
		var spot := _anywhere()
		if spot.y > SHORE.x and spot.y < SHORE.y: return spot
	return _at_spawn()

func _find_meadow() -> Vector3:
	for i in TRIES:
		var spot := _anywhere()
		if spot.y > Birds.MEADOW and is_free(spot, Birds.LAND_ROOM, Birds.FROM_CAMPS): return spot
	return _at_spawn()

func _at_spawn() -> Vector3: return Vector3(land.spawn.x, land.terrain_height(land.spawn.x, land.spawn.z), land.spawn.z)

# There are others in each season, and fewer if the player wants less of them. Whoever is around the camera flies there, and nobody
# sees where the rest of them are.
func _move_to_flowers() -> void:
	if flower_map.flowers.is_empty(): return
	for flock: Flock in [butterflies, bees]:
		if flock.critters.is_empty():
			var homes := PackedVector3Array()
			for i in _many(flock.name): homes.append(flower_map.anywhere(_random))
			flock.settle(homes, Butterflies.TINTS if flock == butterflies else Bees.TINTS, _random)
			continue
		for critter in flock.critters:
			critter.home = flower_map.anywhere(_random) if critter.slot < 0 else flower_map.pick(critter.at, flower_map.anywhere(_random))
			critter.left = 0
			if critter.slot < 0: critter.at = critter.home

# `dark` goes from 0 by day to 1 at night, and `shelters` from 0 in nice weather to 1 when small animals stay at home: the most of
# rain, snow, lying snow and winter
func update(seconds: float, visitors: Array[Visitor], dark: float, shelters: float, camera: Camera3D) -> void:
	if not is_made or not are_shown: return
	time += seconds
	material.set_shader_parameter("time", fmod(time, STARTS_OVER))
	if season == "winter": shelters = 1.0
	var eye := camera.global_position
	people.clear()
	for visitor in visitors:
		if visitor.at.distance_squared_to(eye) > MEETS * MEETS: continue
		visitor.settle()
		people.append(visitor)
	var tired := maxf(dark, shelters)
	butterflies.visit(seconds, tired >= Flock.BEDTIME.x / 2)
	var is_elsewhere := eye.distance_squared_to(_eye) > JUMPS * JUMPS
	_eye = eye
	for flock in _flocks:
		# Birds don't mind the weather, and ladybugs sleep where they are
		var minds := dark if flock == all_birds or flock == all_gulls else (shelters if flock == ladybugs else tired)
		if is_elsewhere: flock.look_again(eye, minds)
		flock.update(seconds, eye, minds)
	_listens_in -= seconds
	if _listens_in > 0: return
	_listens_in = LISTENS
	_awake_birds.clear()
	for critter in all_birds.critters: if dark < critter.bedtime: _awake_birds.append(critter.at)

# Whether a butterfly sits on this visitor's head right now
func sits_on(visitor: Visitor) -> bool: return are_shown and butterflies.sits_on(visitor)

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

# Whether a small one gets from one spot to another without flying through a tent. If so, `critter` knows which ones it has to
# watch out for.
func is_clear(from: Vector3, to: Vector3, critter: Critter = null) -> bool:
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
	if critter: critter.roofs = close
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
