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
# Someone who stays a bit further away for a moment scares it, too. Others may see them stop where it hasn't noticed them yet, while it's
# gone already on their own screen. How far, in metres, and for how long, in seconds.
const WARY := 4.4
const WARY_FOR := 0.35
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
const FROM_PEOPLE_AT_LEAST := 4.5
# If there's none that it gets to without flying much higher than usual, higher will do, then further away, and in the end it lives
# somewhere else altogether. It does that at once if there's nothing close to its home.
const TRIES := 24
const FURTHER: Array[float] = [1.0, 1.0, 1.6]
const CLIMBS_FIRST := 1.25
const HOMES := 14
const STOPS_LEAST := 4
# Where one could go if someone scares it: to its stops, and if there aren't this many that it gets to, somewhere else around, for which
# it looks at so many spots
const WAYS_OUT := 3
const ESCAPES := 30
# How often it looks whether it can go back to where it should be, in seconds, and how far everyone has to be from there, in metres. All
# screens do that at the same time, so if they showed it in different places, they don't for long.
const RETURNS_EVERY := 10.0
const RETURNS_FROM := 12.0
const PACE := 6.5
const HIGHEST := 7.5
const TURNS_BY := 7.0
# This close to where it's going it sees who is there, stops turning, and lands, in metres
const LOOKS_FROM := 8.0
const LANDS := 0.12
const TOUCHES := 0.03
# How much higher it flies than usual if something is in its way, until nothing is anymore
const CLIMBS: Array[float] = [1.0, 1.25, 1.5]
# How far from everything it flies, and at least when it starts and lands, how quickly that gets more, and how close it gets when it
# left its way, in metres
const CLEAR := 0.45
const CLEAR_AT_ENDS := 0.12
const CLEARS_BY := 0.3
const CLOSEST := 0.2
# How far apart the spots on its way are looked at, in metres, and how quickly it gets as high as it should be
const LOOKS_EVERY := 0.4
const LIFTS := 6.0
# How many steps it flies on at once until it looks whether anything is in the way
const LOOKS_ON := 4
# And how many of them are its start
const STARTS_FOR := 12
# How many metres it goes up or down at most for each one ahead, how high it is at most for each one it still has to go, and how close to
# the ground it has to be when it lands, in metres
const STEEPEST := 1.3
const GLIDES := 0.9
const LANDS_FROM := 0.15
# How far ahead on its way it looks, in metres
const LOOKS_AHEAD := 2.0
# How high above the ground it has to be, once it's so far from where it starts and lands, in metres
const OVER_GROUND := 0.35
const NEAR_GROUND := 2.0
# How much room there has to be where it hops, and how high up its middle is, in metres
const BODY_ROOM := 0.15
const MIDDLE := 0.12

# What each of them is up to
var _minds: Dictionary[Critter, Mind] = {}
var _arc := Arc.new(1)

class Mind:
	extends RefCounted
	# Where it stays, or where it came from, and how it hops around there
	var spot := Vector3.INF
	var hops: Trip
	# Where it flies to, or will once it hopped back to its spot, from where the way is free
	var goal := Vector3.INF
	var hops_back := false
	# For how long someone has been almost too close, in seconds
	var wary := 0.0
	# Where someone sent it, and for which stop of its trip it stays there instead
	var sent_to := Vector3.INF
	var sent_for := -1
	var sent_at := 0
	# And when it last found out that it can't get to where it should be
	var stuck_at := -1
	# The ways out of all spots where it was, or will be
	var ways: Dictionary[Vector3, Known] = {}
	# Whether that's enough of them from each of its stops, and which goal it is for sure
	var knows_stops := false
	var knows := Vector3.INF
	# Which of its stops it tries next while someone is where it was going to land
	var tries := 0

	# Lands, or is put there
	func settle(its_spot: Vector3) -> void:
		if spot != its_spot: hops = null
		spot = its_spot
		goal = its_spot
		hops_back = false
		wary = 0
		tries = 0

# Where one gets to from a spot, and how much higher than usual it has to fly for that
class Known:
	extends RefCounted
	var places := PackedVector3Array()
	var climbs := PackedFloat32Array()
	# How many spots it looked at so far, and how high it has to fly to the one it's looking at
	var looked_at := 0
	var climb := 0.0
	var are_all := false

	func add(place: Vector3, its_climb: float) -> void:
		places.append(place)
		climbs.append(its_climb)

	func climb_to(place: Vector3) -> float:
		var i := places.find(place)
		return climbs[i] if i >= 0 else 0.0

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

# The ways out of a spot, or null if none are known. Which of its stops it gets to from each of them is only looked for once it's needed.
func _ways_from(critter: Critter, mind: Mind, spot: Vector3) -> Known:
	if mind.ways.has(spot): return mind.ways[spot]
	# The second half of its trip is the way back
	var stops := critter.trip.places.slice(0, critter.trip.places.size() / 2 + 1)
	if not stops.has(spot): return null
	var ways := Known.new()
	mind.ways[spot] = ways
	for to in stops:
		if Vector2(to.x - spot.x, to.z - spot.z).length() < FLIES_OFF.x / 2: continue
		var climb := climb_to(spot, to)
		if climb: ways.add(to, climb)
	ways.are_all = ways.places.size() >= WAYS_OUT
	return ways

# One after the other, from each of which it gets to the next one
func _places_from(from: Vector3, random: PawRandom, pause: Pause) -> Array[Vector3]:
	var places: Array[Vector3] = [from]
	while places.size() < STOPS:
		var next := await _place_next_to(places[-1], random, pause, places.size() == 1)
		if next == Vector3.INF: break
		places.append(next)
	return places

func _place_next_to(from: Vector3, random: PawRandom, pause: Pause, is_first: bool) -> Vector3:
	for round_now in 2 if is_first else FURTHER.size():
		var most := CLIMBS[-1] if round_now else CLIMBS_FIRST
		for k in TRIES:
			if pause.is_due(): await pause.over()
			var turn := random.next() * TAU
			var far := random.between(FLIES_OFF.x, FLIES_OFF.y) * FURTHER[round_now]
			var spot := creatures.on_ground(from.x + sin(turn) * far, from.z + cos(turn) * far)
			if spot.y <= MEADOW or not creatures.is_free(spot, LAND_ROOM, FROM_CAMPS) or not has_room(spot): continue
			# It comes back the same way
			if _gets_there(from, spot, most): return spot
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

func _mind_of(critter: Critter) -> Mind:
	var mind: Mind = _minds.get(critter)
	if mind: return mind
	mind = Mind.new()
	_minds[critter] = mind
	return mind

# Where one should be by now: at its stop, or where it went when someone scared it, until it's time for the next one
static func _wants(critter: Critter, mind: Mind) -> Vector3: return mind.sent_to if mind.sent_for == critter.trip.count else critter.trip.stop

# How high above the line from its start to its goal it should be `rest` metres before that
static func _height(rest: float, whole: float, climb: float) -> float: return sin(PI * sqrt(1 - rest / whole)) * minf(HIGHEST, whole * 0.35) * climb

# How fast it is on its way, in m/s
static func _pace(rest: float, whole: float) -> float: return PACE * minf(minf(1, 0.35 + (1 - rest / whole) * 4), 0.12 + rest * 0.35)

# A way it may fly, and what is known about it so far
class Flight:
	extends RefCounted
	var from: Vector3
	var to: Vector3
	var whole: float
	var steps: int
	# What it comes past, the first one first, and from which step to which
	var passes: Array[Obstacles.Thing]
	var firsts := PackedInt32Array()
	var lasts := PackedInt32Array()
	var has_planks: bool
	# The ground in each step, however high it flies
	var ground := PackedFloat32Array()
	# With how much climb it flies, how high it is in each step, and at the last one
	var climb := 0.0
	var heights := PackedFloat32Array()
	var y := 0.0
	# What was in the way last, and in which step
	var blocks: Obstacles.Thing
	var blocked_at := 0
	# In how many steps from the start on it goes up as steeply as it can. What's in the way there is with any higher climb, too.
	var rises_for := 0
	var is_closed := false

# What's the same in each step of all flights that are as long as this one, there and back, and however high: see `_next_height`
class Arc:
	extends RefCounted
	var whole: float
	var steps: int
	# How far from its closer end it is, in metres, and how much room it needs there
	var asides := PackedFloat64Array()
	var rooms := PackedFloat64Array()
	# How high above the line it should be, how much of the way is left by then, and how high above its end it may be for that
	var arcs := PackedFloat64Array()
	var shares := PackedFloat64Array()
	var glides := PackedFloat64Array()
	# How much closer to that it gets, and how many metres at most
	var eases := PackedFloat64Array()
	var steepest := PackedFloat64Array()

	func _init(its_whole: float) -> void:
		whole = its_whole
		steps = ceili(whole / LOOKS_EVERY)

	# Works it out up to a step
	func reach(last: int) -> void:
		for i in range(arcs.size(), last + 1):
			var done := i / float(steps)
			var rest := whole * (1 - done)
			var pace := Birds._pace(rest, whole)
			var seconds := whole / steps / pace
			var soon := maxf(0, rest - pace / LIFTS)
			asides.append(minf(done, 1 - done) * whole)
			rooms.append(minf(CLEAR, CLEAR_AT_ENDS + asides[i] * CLEARS_BY))
			arcs.append(Birds._height(soon, whole, 1))
			shares.append(soon / whole)
			glides.append(soon * GLIDES)
			eases.append(1 - exp(-LIFTS * seconds))
			steepest.append(pace * STEEPEST * seconds)

# How high it is after so many seconds: over the treetops if it goes far, and gliding down to where it lands. It takes a moment to get to
# where it should be, so it looks ahead.
static func _next_height(y: float, from: float, to: float, rest: float, whole: float, climb: float, ground: float, seconds: float) -> float:
	var pace := _pace(rest, whole)
	var soon := maxf(0, rest - pace / LIFTS)
	var should := minf(_height(soon, whole, climb) + lerpf(to, from, soon / whole), to + soon * GLIDES)
	var most := pace * STEEPEST * seconds
	return maxf(ground, y + clampf((maxf(should, ground) - y) * (1 - exp(-LIFTS * seconds)), -most, most))

# Whether nothing is where it hops, neither a bush nor a lantern
func has_room(spot: Vector3) -> bool: return creatures.obstacles.is_open(spot + Vector3.UP * MIDDLE, BODY_ROOM)

# How much higher than usual it has to fly for nothing to be in its way, or 0 if there always is
func climb_to(from: Vector3, to: Vector3) -> float: return _climb_of(_flight(from, to), CLIMBS[-1])

# Whether it gets there and back without flying much higher than `most`
func _gets_there(from: Vector3, to: Vector3, most: float) -> bool:
	# Most ways that are closed are that where they start, so it looks there first, on both sides
	var there := _flight(from, to)
	if _is_closed(there): return false
	var back := _flight(to, from)
	return not _is_closed(back) and _climb_of(there, most) > 0 and _climb_of(back, most) > 0

func _flight(from: Vector3, to: Vector3) -> Flight:
	var flight := Flight.new()
	flight.from = from
	flight.to = to
	flight.whole = maxf(1, Vector2(to.x - from.x, to.z - from.z).length())
	flight.steps = ceili(flight.whole / LOOKS_EVERY)
	flight.passes = creatures.obstacles.along(from, to, CLEAR)
	for body in flight.passes:
		flight.firsts.append(floori(body.begins * flight.steps))
		flight.lasts.append(ceili(body.ends * flight.steps))
	flight.has_planks = creatures.obstacles.comes_by_planks(from, to, CLOSEST)
	return flight

func _is_closed(flight: Flight) -> bool: return not _comes_past(flight, CLIMBS[0], mini(STARTS_FOR, flight.steps)) and flight.is_closed

func _climb_of(flight: Flight, most: float) -> float:
	for climb in CLIMBS:
		if climb > most: break
		if _comes_past(flight, climb, flight.steps) and _fly_on(flight, climb, flight.steps) and flight.y <= flight.to.y + LANDS_FROM: return climb
		if flight.is_closed: break
	return 0

# Whether nothing is in its way up to a step. It looks at what it comes past, the first one first, and flies only as far as it has to
# for that.
func _comes_past(flight: Flight, climb: float, until: int) -> bool:
	if flight.climb != climb:
		flight.climb = climb
		flight.heights.clear()
		# What was in the way last time mostly still is
		if flight.blocks and (not _fly_on(flight, climb, flight.blocked_at) or _is_in_way(flight, flight.blocks, flight.blocked_at)): return false
	for number in flight.passes.size():
		var last := mini(flight.lasts[number], until)
		var body := flight.passes[number]
		var bottom := body.y + body.low - MIDDLE - Obstacles.ROUNDS
		var top := body.y + body.high - MIDDLE + Obstacles.ROUNDS
		for i in range(flight.firsts[number], last + 1):
			if i >= flight.heights.size() and not _fly_on(flight, climb, mini(i + LOOKS_ON, last)): return false
			if flight.heights[i] > top + CLEAR or flight.heights[i] < bottom - CLEAR or not _is_in_way(flight, body, i): continue
			flight.blocks = body
			flight.blocked_at = i
			flight.is_closed = i < flight.rises_for
			return false
	return true

func _is_in_way(flight: Flight, body: Obstacles.Thing, step: int) -> bool:
	var spot := flight.from.lerp(flight.to, step / float(flight.steps))
	spot.y = flight.heights[step]
	spot.y += MIDDLE
	return body.depth(spot, _arc.rooms[step]) > 0

# Step by step up to one of them. Returns whether nothing is in the way there, neither the ground nor any planks.
func _fly_on(flight: Flight, climb: float, last: int) -> bool:
	var first := flight.heights.size()
	if first > last: return true
	var steps := flight.steps
	if _arc.whole != flight.whole: _arc = Arc.new(flight.whole)
	var ground := flight.ground
	if ground.size() <= last: creatures.land.add_heights(ground, flight.from, flight.to, steps, ground.size(), last)
	_arc.reach(last)
	var from := flight.from.y
	var to := flight.to.y
	var y := flight.y if first else from
	var heights := flight.heights
	var arcs := _arc.arcs
	var shares := _arc.shares
	var glides := _arc.glides
	var eases := _arc.eases
	var steepest := _arc.steepest
	var asides := _arc.asides
	if not first: flight.rises_for = 1
	for i in range(first, last + 1):
		var floor_now := maxf(0, ground[i])
		if i:
			var should := maxf(minf(arcs[i] * climb + lerpf(to, from, shares[i]), to + glides[i]), floor_now)
			var most := steepest[i]
			var rises := (should - y) * eases[i]
			if rises >= most:
				rises = most
				if flight.rises_for == i: flight.rises_for = i + 1
			y = maxf(floor_now, y + maxf(-most, rises))
		if asides[i] > NEAR_GROUND and y < floor_now + OVER_GROUND: return false
		heights.append(y)
	flight.y = y
	if not flight.has_planks: return true
	for i in range(maxi(first, 1), mini(last + 1, steps)):
		var spot := flight.from.lerp(flight.to, i / float(steps))
		spot.y = flight.heights[i]
		if creatures.land.is_by_planks(spot.x, spot.z) and creatures.obstacles.is_in_planks(spot, CLOSEST): return false
	return true

func put(critter: Critter) -> void:
	super(critter)
	var trip := critter.trip
	var mind := _mind_of(critter)
	mind.sent_for = -1
	critter.is_resting = trip.done() == 1
	mind.settle(trip.stop if critter.is_resting else trip.from)
	mind.goal = trip.stop
	critter.from = trip.from
	if critter.is_resting: return
	if critter.climbs_for != trip.count:
		critter.climbs_for = trip.count
		critter.climb = maxf(1, climb_to(trip.from, trip.stop))
	var whole := maxf(1, trip.way * GETS_THERE)
	critter.at.y += minf(_height(whole * (1 - trip.done()), whole, critter.climb), whole * (1 - trip.done()) * GLIDES)

func update(seconds: float, eye: Vector3, tired: float) -> void:
	super(seconds, eye, tired)
	if near: _look_ahead()

# Looks for one more way in each frame for those that don't get to enough of their stops, long before they need it
func _look_ahead() -> void:
	for critter in near:
		if critter.awake == 0: continue
		var mind := _mind_of(critter)
		if mind.knows_stops and mind.knows == mind.goal: continue
		if not _knows(critter, mind, mind.goal): return _look_from(critter, mind.goal)
		mind.knows = mind.goal
		if mind.knows_stops: continue
		for place in critter.trip.places:
			var is_new := not mind.ways.has(place)
			if not _knows(critter, mind, place): return _look_from(critter, place)
			if is_new: return
		mind.knows_stops = true

func _knows(critter: Critter, mind: Mind, spot: Vector3) -> bool:
	var ways := _ways_from(critter, mind, spot)
	return ways != null and ways.are_all

func move(critter: Critter, seconds: float) -> bool:
	var mind := _mind_of(critter)
	if not critter.is_resting: return _fly(critter, mind, seconds)
	if mind.hops_back:
		if not _hop_to(critter, mind.spot, seconds): _begin_flight(critter, mind.goal, critter.climb)
		return true
	var wants := _wants(critter, mind)
	if critter.around and _is_scared(critter, mind, seconds) and _flee(critter, mind): return true
	if mind.sent_for == critter.trip.count and _turn_of(critter) != mind.sent_at:
		# It can go back, now that they are gone
		mind.sent_at = _turn_of(critter)
		var climb := climb_to(mind.spot, critter.trip.stop) if critter.trip.stop != mind.spot and not _is_someone_at(critter.trip.stop, RETURNS_FROM) else 0.0
		if climb:
			mind.sent_for = -1
			_set_off(critter, mind, critter.trip.stop, climb)
			return true
	if wants != mind.spot and mind.stuck_at != _turn_of(critter):
		var climb := climb_to(mind.spot, wants)
		if climb:
			_set_off(critter, mind, wants, climb)
			return true
		# Someone made it land where it can't get on from: it goes somewhere else first, or stays
		if _flee(critter, mind): return true
		mind.stuck_at = _turn_of(critter)
	if not mind.hops: mind.hops = _hops_around(critter, mind.spot)
	var hops := mind.hops
	hops.follow(SharedTime.exact)
	hold(critter, PECKS if hops.since > PECKS_AFTER else FOLDED)
	# It stays where it is until the next hop
	var share := minf(1, hops.since / HOP_FOR)
	if share == 1 and critter.at == hops.stop and critter.heading == hops.heading: return false
	critter.pitch = 0
	critter.turn_to(hops.heading, seconds * HOP_TURNS_BY)
	var spot := hops.from.lerp(hops.stop, share)
	# It landed next to where it would be by now
	if Vector2(critter.at.x - spot.x, critter.at.z - spot.z).length() > HOP_PACE * seconds + TOUCHES: return _hop_to(critter, spot, seconds) or true
	if share < 1: spot.y += sin(share * PI) * HOP_HIGH
	critter.at = spot
	return true

func _is_scared(critter: Critter, mind: Mind, seconds: float) -> bool:
	var is_wary := false
	for one in critter.around:
		var far := one.beside(critter.at)
		if far < (SCARED_BY_CALM if one.still > CALM else SCARED): return true
		if far < WARY and one.still < CALM: is_wary = true
	mind.wary = mind.wary + seconds if is_wary else 0.0
	return mind.wary > WARY_FOR

# Closer to a spot on the ground in small hops. Returns whether it isn't there yet.
func _hop_to(critter: Critter, spot: Vector3, seconds: float) -> bool:
	var aside := Vector2(critter.at.x - spot.x, critter.at.z - spot.z)
	aside -= aside.limit_length(HOP_PACE * seconds)
	critter.at = creatures.on_ground(spot.x + aside.x, spot.z + aside.y)
	critter.at.y += absf(sin(aside.length() / HOP_FAR.y * PI)) * HOP_HIGH
	return aside.length() > 0

# Off to a goal that it gets to from its spot. It hops around that, so it goes back there first if the way isn't free from where it is.
func _set_off(critter: Critter, mind: Mind, goal: Vector3, climb: float) -> void:
	creatures.took_off.emit(critter.at)
	mind.goal = goal
	critter.climb = climb
	if critter.at.distance_to(mind.spot) < TOUCHES: return _begin_flight(critter, goal, climb)
	var direct := climb_to(critter.at, goal)
	if direct: return _begin_flight(critter, goal, direct)
	mind.hops_back = true

func _begin_flight(critter: Critter, goal: Vector3, climb: float) -> void:
	var mind := _mind_of(critter)
	mind.goal = goal
	mind.hops_back = false
	mind.tries = 0
	critter.is_resting = false
	critter.climbs_for = -1
	critter.from = critter.at
	critter.climb = climb
	hold(critter, FLIES)

# It keeps to the straight way to its goal, where nothing is
func _fly(critter: Critter, mind: Mind, seconds: float) -> bool:
	critter.target = mind.goal
	var line := Vector2(critter.target.x - critter.from.x, critter.target.z - critter.from.z)
	var whole := maxf(1, line.length())
	var got := Vector2(critter.at.x - critter.from.x, critter.at.z - critter.from.z).dot(line) / whole
	var aim := critter.from.lerp(critter.target, minf(1, (got + LOOKS_AHEAD) / whole))
	var way := Vector2(aim.x - critter.at.x, aim.z - critter.at.z)
	var distance := Vector2(critter.target.x - critter.at.x, critter.target.z - critter.at.z).length()
	var rest := minf(distance, whole)
	var step := way.limit_length(_pace(rest, whole) * seconds)
	critter.at.x += step.x
	critter.at.z += step.y
	critter.at.y = _next_height(critter.at.y, critter.from.y, critter.target.y, rest, whole, critter.climb, creatures.land.terrain_height(critter.at.x, critter.at.z), seconds)
	if distance > LANDS: critter.turn_to(atan2(way.x, way.y), seconds * TURNS_BY)
	stay_out(critter, seconds, minf(CLOSEST, minf(maxf(0, got), distance) * CLEARS_BY))
	go_around(critter, seconds)
	if critter.around: critter.at.y = maxf(critter.at.y, creatures.land.terrain_height(critter.at.x, critter.at.z))
	# Someone got to where it was going to land
	if distance < LOOKS_FROM and creatures.is_taken(critter.target, room * STAYS): _turn_away(critter, mind, distance)
	elif distance < TOUCHES and critter.at.y - critter.target.y < TOUCHES:
		critter.at = critter.target
		critter.is_resting = true
		mind.settle(critter.target)
		hold(critter, FOLDED)
	return true

# On to the first of its next stops where nobody is and nothing in the way, one of which it looks at in each frame. If there is none it flies
# on until it's almost there, from where it knows some ways.
func _turn_away(critter: Critter, mind: Mind, distance: float) -> void:
	for i in range(mind.tries, critter.trip.places.size()):
		mind.tries = i + 1
		var there := critter.trip.next(i)
		if there == mind.goal or Vector2(there.x - critter.at.x, there.z - critter.at.z).length() < FLIES_OFF.x / 2 or _is_someone_at(there, FROM_PEOPLE): continue
		var climb := climb_to(critter.at, there)
		if not climb: return
		_send(critter, mind, there)
		return _begin_flight(critter, there, climb)
	if distance > HOPS_WITHIN: return
	var other := _way_from(critter, mind, mind.goal)
	if other == Vector3.INF: return
	mind.spot = mind.goal
	_send(critter, mind, other)
	_begin_flight(critter, other, mind.ways[mind.goal].climb_to(other))

func _send(critter: Critter, mind: Mind, there: Vector3) -> void:
	mind.sent_to = there
	mind.sent_for = critter.trip.count
	mind.sent_at = _turn_of(critter)

static func _turn_of(critter: Critter) -> int: return floori(SharedTime.exact / RETURNS_EVERY + critter.phase)

func _is_someone_at(spot: Vector3, within: float) -> bool:
	for one in creatures.people: if one.beside(spot) < within: return true
	return false

# The first place out of those it gets to from a spot where nobody is, or else the one that's the furthest from everyone. Which one comes
# first is up to its trip, and not to how it got here, for it to be the same on every screen. Vector3.INF if there's none.
func _way_from(critter: Critter, mind: Mind, spot: Vector3) -> Vector3:
	var ways := _ways_from(critter, mind, spot)
	if not ways: return Vector3.INF
	for i in critter.trip.places.size():
		var stop := critter.trip.next(i)
		if ways.places.has(stop) and not _is_someone_at(stop, FROM_PEOPLE): return stop
	var best := Vector3.INF
	var most := FROM_PEOPLE_AT_LEAST
	for place in ways.places:
		var far := FROM_PEOPLE
		for one in creatures.people: far = minf(far, one.beside(place))
		if far <= most: continue
		most = far
		best = place
	return best

func _flee(critter: Critter, mind: Mind) -> bool:
	var there := _way_from(critter, mind, mind.spot)
	if there == Vector3.INF: return false
	_send(critter, mind, there)
	_set_off(critter, mind, there, mind.ways[mind.spot].climb_to(there))
	return true

# Looks at the next spot around another one that isn't one of its stops, and that it gets to and back. That's only up to its number and
# that spot.
func _look_from(critter: Critter, from: Vector3) -> void:
	var mind := _mind_of(critter)
	if not mind.ways.has(from): mind.ways[from] = Known.new()
	var ways := mind.ways[from]
	while ways.looked_at < ESCAPES and ways.places.size() < WAYS_OUT:
		var there := _spot_around(critter, from, ways.looked_at)
		if there == Vector3.INF:
			ways.looked_at += 1
			continue
		if not ways.climb:
			ways.climb = climb_to(from, there)
			if ways.climb: return
		else:
			var back := climb_to(there, from)
			if back:
				ways.add(there, ways.climb)
				if not mind.ways.has(there): mind.ways[there] = Known.new()
				mind.ways[there].add(from, back)
			ways.climb = 0
		ways.looked_at += 1
		return
	ways.are_all = true

# Some other spot close to one, or Vector3.INF if it's no good
func _spot_around(critter: Critter, from: Vector3, number: int) -> Vector3:
	var random := chances_of([name, critter.number, roundi(from.x * 10), roundi(from.z * 10), number])
	var turn := random.next() * TAU
	var far := random.between(FLIES_OFF.x, FLIES_OFF.y)
	var there := creatures.on_ground(from.x + sin(turn) * far, from.z + cos(turn) * far)
	return there if there.y > MEADOW and creatures.is_free(there, LAND_ROOM, FROM_CAMPS) and has_room(there) else Vector3.INF
