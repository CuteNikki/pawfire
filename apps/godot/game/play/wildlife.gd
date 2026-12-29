class_name Wildlife
extends RefCounted
# Where the animals and ghosts of a camp are by the server's clock, for characters to look at. `Creatures` and `Decorations` are what
# the player sees, who may have picked another season for their own eyes. This is the same on every screen that shows animals: without
# them nobody there looks at any.

# How long it thinks about where butterflies go each time, in ms
const PLANS := 1.0
# How fast a bird flies off, and how fast and how high it rises, in m/s and metres, for those who don't see where it really goes
const FLIES := 5.0
const RISES := 1.8
const RISES_TO := 6.0
# Whoever is slower than this doesn't scare any, in m/s
const STILL := 0.1

# A bird that someone scared
class Flight:
	var critter: Critter
	# Which of its stops it left, the same on every screen
	var key := ""
	# On the server's clock, in seconds
	var since := 0.0
	var from := Vector3.ZERO
	var way := Vector3.ZERO

	# As it is in the picture, or about there if it isn't in this one
	func place() -> Vector3:
		if critter.slot >= 0 and not critter.is_resting: return critter.at
		var time := maxf(0.0, SharedTime.exact - since)
		return from + way * (time * FLIES) + Vector3.UP * minf(time * RISES, RISES_TO)

# Those that are out, or null
var _at_once := Pause.new(INF)
var ghosts: Ghosts
var _camp: CampNow
var _creatures: Creatures
var _growing: Plants
# Made here if the player doesn't see any
var _own_ghosts: Ghosts
var _makes_ghosts := false
# Where butterflies fly in the camp's season if the player sees another one, and which season that's for
var _trips: Array[Trip] = []
var _trips_for := ""
var _flowers: FlowerMap
# Which of its stops each bird left the last time
var _left: Dictionary[int, int] = {}


func _init(camp: CampNow) -> void: _camp = camp


func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE and is_instance_valid(_own_ghosts): _own_ghosts.free()


# There are others on every island
func settle(creatures: Creatures, growing: Plants) -> void:
	_creatures = creatures
	_growing = growing
	_trips.clear()
	_trips_for = ""
	_left.clear()
	ghosts = null
	if is_instance_valid(_own_ghosts): _own_ghosts.free()


# Now and then is enough
func update(decorations: Decorations) -> void:
	_find_ghosts(decorations)
	_plan()


func _find_ghosts(decorations: Decorations) -> void:
	ghosts = null
	if _camp.season != "halloween" or _camp.dark <= Ghosts.FROM: return
	if decorations.party: for one: Node in decorations.party.moving: if one is Ghosts: ghosts = one
	if ghosts: return
	if not is_instance_valid(_own_ghosts):
		if not _makes_ghosts: _make_ghosts()
		return
	ghosts = _own_ghosts


func _make_ghosts() -> void:
	_makes_ghosts = true
	var land := Here.land
	var made := Ghosts.new()
	await Later.arrives(Later.THINGS)
	await made.make(land, Here.extras.in_season(&"halloween"), ThingShelf.open("halloween"), Pause.new(PLANS))
	_makes_ghosts = false
	if land == Here.land: _own_ghosts = made
	else: made.free()


func _sees_the_same() -> bool: return _creatures.season == _camp.nature


func _plan() -> void:
	if not are_shown() or not _creatures.is_made or _sees_the_same(): return
	if _trips_for != _camp.nature:
		var flowers := _growing.flowers_in(StringName(_camp.nature))
		if flowers.is_empty(): return
		_flowers = FlowerMap.new(flowers)
		_trips.clear()
		_trips_for = _camp.nature
	if _trips.size() == _creatures.butterflies.critters.size(): return
	# They plan with the flowers the player sees, so none may take a break before those are back
	var seen := _creatures.flower_map
	_creatures.flower_map = _flowers
	var until := Time.get_ticks_usec() + PLANS * 1000
	while _trips.size() < _creatures.butterflies.critters.size() and Time.get_ticks_usec() < until: _trips.append(await _creatures.butterflies.plan(_trips.size(), _at_once))
	_creatures.flower_map = seen


# The way of the butterfly that is the closest to a spot at a time in seconds, within so many metres, or null
func butterfly_near(spot: Vector3, time: float, within: float) -> Trip:
	if not are_shown() or not _creatures.is_made: return null
	var tired := maxf(_camp.dark, _camp.shelters())
	var is_same := _sees_the_same()
	var critters := _creatures.butterflies.critters
	var best: Trip
	var least := within * within
	for i in critters.size() if is_same else _trips.size():
		if tired >= critters[i].bedtime: continue
		var trip := critters[i].trip if is_same else _trips[i]
		if not trip: continue
		var at := place_on(trip, time)
		var away := Vector2(at.x - spot.x, at.z - spot.z).length_squared()
		if away >= least: continue
		least = away
		best = trip
	return best


# Where one is on its way at a time in seconds. The trip itself stays where it was, as others follow it as well.
static func place_on(trip: Trip, time: float) -> Vector3:
	trip.follow(time)
	var at := trip.from.lerp(trip.stop, trip.done())
	trip.follow(SharedTime.exact)
	return at


# Those that have to fly off now, as someone gets too close to where they stay. Each of them once, until it goes on by itself.
func scared(people: Dictionary, now: float) -> Array[Flight]:
	var found: Array[Flight] = []
	if not are_shown() or not _creatures.is_made: return found
	var walkers := PackedVector2Array()
	for one: Avatar in people.values(): if one.pose.speed > STILL: walkers.append(Vector2(one.pose.x, one.pose.z))
	if walkers.is_empty(): return found
	for critter in _creatures.all_birds.critters:
		if _camp.dark >= critter.bedtime: continue
		var trip := critter.trip
		trip.follow(now)
		if _left.get(critter.number, -1) == trip.count or trip.done() < 1.0: continue
		var stop := trip.stop
		if not _is_close(walkers, Vector2(stop.x, stop.z)): continue
		_left[critter.number] = trip.count
		var one := Flight.new()
		one.critter = critter
		one.key = "bird %d %d" % [critter.number, trip.count]
		one.since = now
		one.from = stop
		var to := trip.next(1)
		one.way = Vector3(to.x - stop.x, 0, to.z - stop.z).normalized()
		found.append(one)
	return found


static func _is_close(walkers: PackedVector2Array, stop: Vector2) -> bool:
	for at in walkers: if at.distance_squared_to(stop) < Birds.SCARED * Birds.SCARED: return true
	return false


# Whether the player sees the animals
func are_shown() -> bool: return _creatures != null and _creatures.are_shown
