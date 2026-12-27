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
# A hop: how likely, how far and high in metres, for how long, and when it starts to peck after it, in seconds
const HOPS := 0.6
const HOP_FAR := Vector2(0.15, 0.4)
const HOP_HIGH := 0.07
const HOP_FOR := 0.22
const PECKS_AFTER := 0.5
const HOPS_EVERY := Vector2(0.7, 2.6)
# In how many hops it goes around a spot, over and over
const HOPS_AROUND := 12
const HOP_TURN := 1.4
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
const TRIES := 24
const PACE := 6.5
const HIGHEST := 7.5
const TURNS_BY := 7.0
# This close to where it's going it sees who is there, and lands, in metres
const LOOKS_FROM := 8.0
const LANDS := 0.12
# Further than this from where it hops, in metres, it has to fly there
const GONE := 1.0

# How it hops around at each of its stops, by the bird and the stop. Where those go who were scared, and for which stop.
var _hops: Dictionary[Vector3, Trip] = {}
var _scared_to: Dictionary[Critter, Vector3] = {}
var _scared_at: Dictionary[Critter, int] = {}

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("birds", its_creatures, SEEN, ROOM, material)

func plan(number: int) -> Trip:
	var random := chances_of([name, number])
	var from := creatures.find_meadow(random)
	var trip := Trip.new()
	trip.add(from, random.between(STAYS_FOR.x, STAYS_FOR.y))
	for i in STOPS - 1:
		var there := Vector3.INF
		for k in TRIES:
			var turn := random.next() * TAU
			var far := random.between(FLIES_OFF.x, FLIES_OFF.y)
			var spot := creatures.on_ground(from.x + sin(turn) * far, from.z + cos(turn) * far)
			if spot.y <= MEADOW or not creatures.is_free(spot, LAND_ROOM, FROM_CAMPS): continue
			there = spot
			break
		if there == Vector3.INF: break
		from = there
		trip.add(from, random.between(STAYS_FOR.x, STAYS_FOR.y))
	return trip.finish(GETS_THERE, random.next())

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
		if i and hops and there.y > DRY and creatures.is_free(there, HOP_ROOM, FROM_CAMPS):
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
static func _height(done: float, whole: float) -> float: return sin(PI * sqrt(done)) * minf(HIGHEST, whole * 0.35)

func put(critter: Critter) -> void:
	super(critter)
	var trip := critter.trip
	critter.from = trip.from
	critter.is_resting = trip.done() == 1
	critter.at.y += _height(trip.done(), trip.way * GETS_THERE)

func move(critter: Critter, seconds: float) -> bool:
	var hops := _hopping(critter)
	if not critter.is_resting: return _fly(critter, hops.stop, seconds)
	var is_scared := critter.around.any(func(one: Visitor) -> bool: return one.beside(critter.at) < (SCARED_BY_CALM if one.still > CALM else SCARED))
	# On to the next stop, which is further away than any hop
	if (is_scared and _send_away(critter)) or critter.at.distance_to(hops.stop) > GONE:
		critter.from = critter.at
		critter.is_resting = false
		hold(critter, FLIES)
		creatures.took_off.emit(critter.at)
		creatures.flew_up.emit(critter, _goal(critter))
		return true
	hold(critter, PECKS if hops.since > PECKS_AFTER else FOLDED)
	# It stays where it is until the next hop
	var share := minf(1, hops.since / HOP_FOR)
	if share == 1 and critter.at == hops.stop and critter.heading == hops.heading: return false
	critter.at = hops.from.lerp(hops.stop, share)
	if share < 1: critter.at.y += sin(share * PI) * HOP_HIGH
	critter.pitch = 0
	critter.turn_to(hops.heading, seconds * HOP_TURNS_BY)
	return true

func _fly(critter: Critter, target: Vector3, seconds: float) -> bool:
	critter.target = target
	var way := Vector2(critter.target.x - critter.at.x, critter.target.z - critter.at.z)
	var distance := way.length()
	var whole := maxf(1, Vector2(critter.target.x - critter.from.x, critter.target.z - critter.from.z).length())
	var done := clampf(1 - distance / whole, 0, 1)
	var pace := PACE * minf(minf(1, 0.35 + done * 4), 0.12 + distance * 0.35)
	way /= maxf(distance, 0.01)
	critter.at.x += way.x * pace * seconds
	critter.at.z += way.y * pace * seconds
	var height := _height(done, whole) + lerpf(critter.from.y, critter.target.y, done)
	critter.at.y += (maxf(height, creatures.land.terrain_height(critter.at.x, critter.at.z)) - critter.at.y) * (1 - exp(-6 * seconds))
	critter.turn_to(atan2(way.x, way.y), seconds * TURNS_BY)
	hold(critter, FLIES)
	go_around(critter, seconds)
	# Someone got to where it was going to land
	if distance < LOOKS_FROM and creatures.is_taken(critter.target, room * STAYS): _send_away(critter)
	elif distance < LANDS:
		critter.at = critter.target
		critter.is_resting = true
		hold(critter, FOLDED)
	return true

# To the first of its next stops where nobody is. Returns false if there is none.
func _send_away(critter: Critter) -> bool:
	var now := _goal(critter)
	for i in critter.trip.places.size():
		var there := critter.trip.next(i)
		if there == now or Vector2(there.x - critter.at.x, there.z - critter.at.z).length() < FLIES_OFF.x / 2: continue
		if creatures.people.any(func(one: Visitor) -> bool: return one.beside(there) < FROM_PEOPLE): continue
		_scared_to[critter] = there
		_scared_at[critter] = critter.trip.count
		return true
	return false
