class_name Birds
extends Flock
# They hop around and peck, and fly on after a while, or when someone comes too close

const TINTS: Array[String] = ["#8fbdf0", "#f3a58f", "#f6d27a", "#c7b2ea", "#b9a18c"]
const SEEN := 42.0
const ROOM := 0.3
const FLIES := Vector3(0.15, 0.9, 26)
# Folded against its sides, and the same while it pecks
const FOLDED := Vector3(-1.25, 0, 0)
const PECKS := Vector3(-1.25, -0.55, 9)
# From how close someone scares one, in metres, and one who has been still for so many seconds
const SCARED := 3.2
const SCARED_BY_CALM := 1.3
const CALM := 3.0
# A hop: how likely, how far and high in metres, for how long, how fast at most, in m/s, and when it starts to peck
# after it, in seconds
const HOPS := 0.6
const HOP_FAR := Vector2(0.15, 0.4)
const HOP_HIGH := 0.07
const HOP_FOR := 0.22
const HOP_PACE := 2.0
const PECKS_AFTER := 0.5
const HOPS_EVERY := Vector2(0.7, 2.6)
# In how many hops it goes around a spot, over and over
const HOPS_AROUND := 12
const HOP_TURN := 1.4
# How far it gets from where it landed, in metres: whatever is in the way is looked for from there
const HOPS_WITHIN := 0.8
const HOP_TURNS_BY := 14.0
# Birds hop around above this height, where no wave gets, in metres, and land and live above the next one
const DRY := 0.3
const MEADOW := 1.1
# How much room there has to be next to where one hops and lands, and how far from any camp, in metres
const HOP_ROOM := 0.4
const LAND_ROOM := 0.8
const FROM_CAMPS := 2.4
# In how many places it stays, for how long, in seconds, and how fast it gets to the next one, in metres a second
const STOPS := 7
const STAYS_FOR := Vector2(45, 130)
const GETS_THERE := 4.6
# How far one flies, how far from everyone, in metres, and in how many ways it looks for a spot
const FLIES_OFF := Vector2(8, 26)
const FROM_PEOPLE := 7.0
const FROM_PEOPLE_AT_LEAST := 4.0
# If there's none that it gets to without flying much higher than usual, higher will do, then further away, and in the end it lives
# somewhere else altogether
const TRIES := 24
const FURTHER: Array[float] = [1.0, 1.0, 1.6]
const CLIMBS_FIRST := 1.4
const HOMES := 6
const STOPS_LEAST := 4
# So many spots someone scared looks at, if it can't get to any of its own
const ESCAPES := 30
# And so many of those it tries to get to. All birds together do that so many times in a frame, and one that stopped for this long, in
# seconds, starts over.
const ESCAPES_TRIED := 8
const LOOKS_AT_ONCE := 1
const LOOKS_ANEW := 0.3
const PACE := 6.5
const HIGHEST := 7.5
const TURNS_BY := 7.0
# This close to where it's going it sees who is there, stops turning, and lands, in metres
const LOOKS_FROM := 8.0
const LANDS := 0.12
const TOUCHES := 0.03
# Further than this from where it hops, in metres, it has to fly there
const GONE := 1.0
# How much higher it flies than usual if something is in its way, until nothing is anymore
const CLIMBS: Array[float] = [1.0, 1.4, 1.9, 2.6]
# How far from everything it flies, and at least when it starts and lands, how quickly that gets more, and how close it gets when it
# left its way, in metres
const CLEAR := 0.45
const CLEAR_AT_ENDS := 0.12
const CLEARS_BY := 0.3
const CLOSEST := 0.2
# How far apart the spots on its way are looked at, in metres, and how quickly it gets as high as it should be
const LOOKS_EVERY := 0.4
const LIFTS := 6.0
# It can't go up or down faster than this, in m/s, and has to be this close to the ground when it lands, in metres
const RISES := 6.5
const LANDS_FROM := 0.15
# How far ahead on its way it looks, in metres
const LOOKS_AHEAD := 2.0
# How high above the ground it has to be, once it's so far from where it starts and lands, in metres
const OVER_GROUND := 0.35
const NEAR_GROUND := 2.0
# How much room there has to be where it hops, and how high up its middle is, in metres
const BODY_ROOM := 0.15
const MIDDLE := 0.12

# How it hops around at each of its stops, by the bird and the stop. Where those go who were scared, and for which stop.
var _hops: Dictionary[Vector3, Trip] = {}
var _scared_to: Dictionary[Critter, Vector3] = {}
var _scared_at: Dictionary[Critter, int] = {}
# Those who look for somewhere else to go, how many more of these spots they can look at in this update, and how high the way is that
# `_start_of` found
var _escapes: Dictionary[Critter, Escape] = {}
var _looked_at := -1.0
var _looks_left := 0
var _climb := 0.0

enum Sent { NOWHERE, LOOKING, GONE }

# How far one got with looking for somewhere else to go, the best spot so far, and one there's no way to
class Escape:
	extends RefCounted
	var time := 0.0
	var next := 0
	var tries := 0
	var goal := Vector3.INF
	var start := Vector3.INF
	var climb := 0.0
	var unreachable := Vector3.INF

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("birds", its_creatures, SEEN, ROOM, material)

# Takes the longest of all animals: with `pause` it goes on in the next frame if it has to
func plan(number: int, pause: Pause) -> Trip:
	var random := chances_of([name, number])
	var best: Array[Vector3] = []
	for i in HOMES:
		var places := await _places_from(creatures.find_meadow(random), random, pause)
		if places.size() > best.size(): best = places
		if best.size() >= STOPS_LEAST: break
	var trip := Trip.new()
	for place in best: trip.add(place, random.between(STAYS_FOR.x, STAYS_FOR.y))
	return trip.finish(GETS_THERE, random.next())

# One after the other, from each of which it gets to the next one
func _places_from(from: Vector3, random: PawRandom, pause: Pause) -> Array[Vector3]:
	var places: Array[Vector3] = [from]
	while places.size() < STOPS:
		var next := await _place_next_to(places[-1], random, pause)
		if next == Vector3.INF: break
		places.append(next)
	return places

func _place_next_to(from: Vector3, random: PawRandom, pause: Pause) -> Vector3:
	for round_now in FURTHER.size():
		var most := CLIMBS[-1] if round_now else CLIMBS_FIRST
		for k in TRIES:
			if pause.is_due(): await pause.over()
			var turn := random.next() * TAU
			var far := random.between(FLIES_OFF.x, FLIES_OFF.y) * FURTHER[round_now]
			var spot := creatures.on_ground(from.x + sin(turn) * far, from.z + cos(turn) * far)
			if spot.y <= MEADOW or not creatures.is_free(spot, LAND_ROOM, FROM_CAMPS) or not has_room(spot): continue
			# It comes back the same way
			if climb_to(from, spot, most) and climb_to(spot, from, most): return spot
	return Vector3.INF

# The hops around a spot: some on the spot, for it to look around
func _hops_around(critter: Critter, spot: Vector3) -> Trip:
	var random := chances_of([name, critter.number, roundi(spot.x * 10), roundi(spot.z * 10)])
	var trip := Trip.new()
	var from := spot
	var way := random.next() * TAU
	for i in HOPS_AROUND:
		var hops := random.next() < HOPS
		var turn := random.between(-HOP_TURN, HOP_TURN)
		var far := random.between(HOP_FAR.x, HOP_FAR.y)
		var there := creatures.on_ground(from.x + sin(way + turn) * far, from.z + cos(way + turn) * far)
		if i and hops and there.y > DRY and creatures.is_free(there, HOP_ROOM, FROM_CAMPS) and there.distance_to(spot) < HOPS_WITHIN and has_room(there) and has_room(from.lerp(there, 0.5)):
			from = there
			way += turn
		trip.add(from, random.between(HOPS_EVERY.x, HOPS_EVERY.y))
	return trip.finish(INF, random.next())

# Where one wants to be: at its stop, or where it went when someone scared it, until it's time for the next one
func _goal(critter: Critter) -> Vector3:
	if _scared_at.get(critter, critter.trip.count) == critter.trip.count: return _scared_to.get(critter, critter.trip.stop)
	_scared_at.erase(critter)
	_scared_to.erase(critter)
	return critter.trip.stop

# How it hops around where it wants to be, by now
func _hopping(critter: Critter) -> Trip:
	var goal := _goal(critter)
	if not _hops.has(goal): _hops[goal] = _hops_around(critter, goal)
	var hops := _hops[goal]
	hops.follow(SharedTime.exact)
	return hops

# How high up it is on its way, in metres: over the treetops, if it goes far
static func _height(done: float, whole: float, climb: float) -> float: return sin(PI * sqrt(done)) * minf(HIGHEST, whole * 0.35) * climb

# How fast it is on its way, in m/s
static func _pace(done: float, distance: float) -> float: return PACE * minf(minf(1, 0.35 + done * 4), 0.12 + distance * 0.35)

# How much higher or lower it gets in so many seconds, if it should be so much higher
static func _lift(up: float, seconds: float) -> float: return clampf(up * (1 - exp(-LIFTS * seconds)), -RISES * seconds, RISES * seconds)

# Whether nothing is where it hops, neither a bush nor a lantern
func has_room(spot: Vector3) -> bool: return creatures.obstacles.is_open(spot + Vector3.UP * MIDDLE, BODY_ROOM)

# How much higher than usual it has to fly for nothing to be in its way, or 0 if there always is
func climb_to(from: Vector3, to: Vector3, most := CLIMBS[-1]) -> float:
	var way := Vector2(to.x - from.x, to.z - from.z)
	var whole := maxf(1, way.length())
	var steps := ceili(whole / LOOKS_EVERY)
	# What it comes past in each step
	var passes := {}
	for body in creatures.obstacles.along(from, to, CLEAR):
		var a := Vector2(from.x - body.x, from.z - body.z)
		var middle := -a.dot(way) / maxf(way.length_squared(), 0.0001)
		var half := sqrt(maxf(0, (body.reach + CLEAR) ** 2 - (a + way * middle).length_squared())) / whole
		for i in range(floori(clampf(middle - half, 0, 1) * steps), ceili(clampf(middle + half, 0, 1) * steps) + 1):
			if passes.has(i): passes[i].append(body)
			else: passes[i] = [body]
	var ground := PackedFloat32Array()
	for climb in CLIMBS: if climb <= most and _is_way_open(from, to, whole, steps, climb, ground, passes): return climb
	return 0

# Flies there step by step. `ground` is how high that is in each one, as far as it's known already.
func _is_way_open(from: Vector3, to: Vector3, whole: float, steps: int, climb: float, ground: PackedFloat32Array, passes: Dictionary) -> bool:
	var y := from.y
	for i in steps + 1:
		var done := i / float(steps)
		var spot := from.lerp(to, done)
		if ground.size() == i: ground.append(maxf(0, creatures.land.terrain_height(spot.x, spot.z)))
		if i:
			var takes := whole / steps / _pace(done, whole * (1 - done))
			y += _lift(maxf(_height(done, whole, climb) + lerpf(from.y, to.y, done), ground[i]) - y, takes)
		var aside := minf(done, 1 - done) * whole
		if aside > NEAR_GROUND and y < ground[i] + OVER_GROUND: return false
		if i: y = maxf(y, ground[i])
		spot.y = y
		if i and i < steps and creatures.land.is_by_planks(spot.x, spot.z) and creatures.obstacles.is_in_planks(spot, CLOSEST): return false
		if not passes.has(i): continue
		spot.y += MIDDLE
		for body: Obstacles.Thing in passes[i]: if body.depth(spot, minf(CLEAR, CLEAR_AT_ENDS + aside * CLEARS_BY)) > 0: return false
	return y <= to.y + LANDS_FROM

func put(critter: Critter) -> void:
	super(critter)
	var trip := critter.trip
	critter.from = trip.from
	critter.is_resting = trip.done() == 1
	if critter.is_resting: return
	if critter.climbs_for != trip.count:
		critter.climbs_for = trip.count
		critter.climb = maxf(1, climb_to(trip.from, trip.stop))
	critter.at.y += _height(trip.done(), trip.way * GETS_THERE, critter.climb)

func move(critter: Critter, seconds: float) -> bool:
	var hops := _hopping(critter)
	if not critter.is_resting: return _fly(critter, seconds)
	var is_scared := critter.around.any(func(one: Visitor) -> bool: return one.beside(critter.at) < (SCARED_BY_CALM if one.still > CALM else SCARED))
	# On to the next stop, which is further away than any hop
	var is_late := critter.at.distance_to(hops.stop) > GONE
	if (is_scared and _send_away(critter) == Sent.GONE) or (is_late and _set_off(critter)):
		hold(critter, FLIES)
		creatures.took_off.emit(critter.at)
		return true
	if is_late: return false
	hold(critter, PECKS if hops.since > PECKS_AFTER else FOLDED)
	# It stays where it is until the next hop
	var share := minf(1, hops.since / HOP_FOR)
	if share == 1 and critter.at == hops.stop and critter.heading == hops.heading: return false
	var spot := hops.from.lerp(hops.stop, share)
	if share < 1: spot.y += sin(share * PI) * HOP_HIGH
	var aside := Vector2(critter.at.x - spot.x, critter.at.z - spot.z)
	# It landed next to where it would be by now, and hops there
	if aside.length() > HOP_PACE * seconds + TOUCHES:
		aside -= aside.limit_length(HOP_PACE * seconds)
		spot = creatures.on_ground(spot.x + aside.x, spot.z + aside.y)
		spot.y += absf(sin(aside.length() / HOP_FAR.y * PI)) * HOP_HIGH
	critter.at = spot
	critter.pitch = 0
	critter.turn_to(hops.heading, seconds * HOP_TURNS_BY)
	return true

# From where it is to where it wants to be, as high as it takes. Returns false while it still looks for a way.
func _set_off(critter: Critter) -> bool:
	var goal := _goal(critter)
	var start := critter.at
	var climb := 0.0
	if not _is_looking(critter):
		start = _start_of(critter, goal)
		climb = _climb
	# Someone made it land where it can't get on from: it goes somewhere else first
	if not climb and not _scared_at.has(critter):
		var sent := _send_away(critter)
		if sent != Sent.NOWHERE: return sent == Sent.GONE
	_begin_flight(critter, start, climb if climb else CLIMBS[-1])
	return true

func _begin_flight(critter: Critter, start: Vector3, climb: float) -> void:
	critter.is_resting = false
	critter.climbs_for = -1
	critter.from = start
	critter.climb = climb

# Where it starts to fly somewhere: where it is, or if something is in the way from there, one of its stops, if it only hopped a little
# away from that. `_climb` is how high it flies then, or 0 if there's no way.
func _start_of(critter: Critter, goal: Vector3) -> Vector3:
	for start: Vector3 in [critter.at, critter.trip.from, critter.trip.stop]:
		if critter.at.distance_to(start) > GONE: continue
		_climb = climb_to(start, goal)
		if _climb: return start
	_climb = 0
	return critter.at

# It keeps to the straight way to its goal, where nothing is
func _fly(critter: Critter, seconds: float) -> bool:
	critter.target = _goal(critter)
	var line := Vector2(critter.target.x - critter.from.x, critter.target.z - critter.from.z)
	var whole := maxf(1, line.length())
	var got := Vector2(critter.at.x - critter.from.x, critter.at.z - critter.from.z).dot(line) / whole
	var aim := critter.from.lerp(critter.target, minf(1, (got + LOOKS_AHEAD) / whole))
	var way := Vector2(aim.x - critter.at.x, aim.z - critter.at.z)
	var distance := Vector2(critter.target.x - critter.at.x, critter.target.z - critter.at.z).length()
	var done := clampf(1 - distance / whole, 0, 1)
	var step := way.limit_length(_pace(done, distance) * seconds)
	critter.at.x += step.x
	critter.at.z += step.y
	var height := _height(done, whole, critter.climb) + lerpf(critter.from.y, critter.target.y, done)
	var ground := creatures.land.terrain_height(critter.at.x, critter.at.z)
	critter.at.y = maxf(ground, critter.at.y + _lift(maxf(height, ground) - critter.at.y, seconds))
	if distance > LANDS: critter.turn_to(atan2(way.x, way.y), seconds * TURNS_BY)
	hold(critter, FLIES)
	stay_out(critter, seconds, minf(CLOSEST, minf(maxf(0, got), distance) * CLEARS_BY))
	go_around(critter, seconds)
	if critter.around: critter.at.y = maxf(critter.at.y, creatures.land.terrain_height(critter.at.x, critter.at.z))
	# Someone got to where it was going to land
	if distance < LOOKS_FROM and creatures.is_taken(critter.target, room * STAYS):
		_send_away(critter)
	elif distance < TOUCHES and critter.at.y - critter.target.y < TOUCHES:
		critter.at = critter.target
		critter.is_resting = true
		hold(critter, FOLDED)
	return true

func _is_looking(critter: Critter) -> bool: return _escapes.has(critter) and creatures.time - _escapes[critter].time < LOOKS_ANEW

# Off to the first of its next stops where nobody is and nothing in the way, or anywhere else like that. Finding that takes some frames.
func _send_away(critter: Critter) -> Sent:
	if _looked_at != creatures.time:
		_looked_at = creatures.time
		_looks_left = LOOKS_AT_ONCE
	if not _is_looking(critter): _escapes[critter] = Escape.new()
	var escape := _escapes[critter]
	escape.time = creatures.time
	var now := _goal(critter)
	var close := creatures.people.filter(func(one: Visitor) -> bool: return one.beside(critter.at) < FLIES_OFF.y + FROM_PEOPLE)
	var known := critter.trip.places.size()
	while escape.next < known + ESCAPES and escape.tries < ESCAPES_TRIED and (escape.next < known or not escape.climb):
		if not _looks_left: return Sent.LOOKING
		var i := escape.next
		escape.next += 1
		var there := critter.trip.next(i)
		if i >= known:
			var random := chances_of([name, critter.number, critter.trip.count, i])
			var turn := random.next() * TAU
			var far := random.between(FLIES_OFF.x, FLIES_OFF.y)
			there = creatures.on_ground(critter.at.x + sin(turn) * far, critter.at.z + cos(turn) * far)
			if there.y <= MEADOW or not creatures.is_free(there, LAND_ROOM, FROM_CAMPS) or not has_room(there): continue
		if there == now or Vector2(there.x - critter.at.x, there.z - critter.at.z).length() < FLIES_OFF.x / 2: continue
		var room_there := FROM_PEOPLE if i < known else FROM_PEOPLE_AT_LEAST
		if close.any(func(one: Visitor) -> bool: return one.beside(there) < room_there): continue
		if escape.unreachable == Vector3.INF: escape.unreachable = there
		escape.tries += 1
		_looks_left -= 1
		var start := _start_of(critter, there)
		if not _climb: continue
		var climb := _climb
		# It has to get to its next stop from there
		var after := critter.trip.next(1)
		if there == after or climb_to(there, after): return _go_to(critter, there, start, climb)
		if escape.climb: continue
		escape.goal = there
		escape.start = start
		escape.climb = climb
	if escape.climb: return _go_to(critter, escape.goal, escape.start, escape.climb)
	# Even close to someone, from where it flies on, rather than through a tree
	for i: int in [1, known - 1]:
		var there := critter.trip.next(i)
		if there == now: continue
		var start := _start_of(critter, there)
		if _climb: return _go_to(critter, there, start, _climb)
	if escape.unreachable != Vector3.INF: return _go_to(critter, escape.unreachable, critter.at, CLIMBS[-1])
	_escapes.erase(critter)
	return Sent.NOWHERE

func _go_to(critter: Critter, there: Vector3, start: Vector3, climb: float) -> Sent:
	_escapes.erase(critter)
	_scared_to[critter] = there
	_scared_at[critter] = critter.trip.count
	_begin_flight(critter, start, climb)
	return Sent.GONE
