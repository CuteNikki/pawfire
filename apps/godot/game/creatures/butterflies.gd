class_name Butterflies
extends Flock
# They flutter around their flowers, sit down on some, and now and then on the head of someone who has been still for a while

const TINTS: Array[String] = ["#ffb347", "#8fc7ff", "#ff9ec4", "#fff3a8", "#c9a7ff", "#ffffff"]
const SEEN := 24.0
const ROOM := 0.2
const SMOOTH_TO := 12.0
# Beating to fly, and slowly opening and closing
const FLIES := Vector3(0.3, 0.95, 24)
const RESTS := Vector3(0.75, 0.55, 2.4)
const PACE := 1.5
const PACE_TO_HOST := 2.4
const AGILITY := 2.6
# To how many places it goes, how far from where it lives, in metres, and how fast it gets there. It can fly faster, as it never flies
# quite straight. How likely it sits down next, for how long, and how long it flies around otherwise, in seconds.
const STOPS := 16
const FAR := 8.0
const GETS_THERE := 1.1
const SITS := 0.45
const SITS_FOR := Vector2(4, 8)
const FLIES_FOR := Vector2(0.3, 2)
# How far from a flower it flies, how high above the ground, how close to a spot one has to be, and how
# far the next place is at least, in metres
const ASIDE := 2.5
const HEIGHT := Vector2(0.6, 1.9)
const NEAR := 2.5
const SAME := 0.3
const TRIES := 18
# If there are fewer places than this that it gets to, it looks for somewhere else to live, so many times
const STOPS_LEAST := 9
const HOMES := 4
# How far from everything its way leads, and where it lands, and how close it gets when it left that, in metres
const CLEAR := 0.4
const CLEAR_AT_ENDS := 0.2
# And around a flower to rest on, as they flutter around it before they sit down
const CLEAR_TO_REST := 0.35
const CLOSEST := 0.12
# Whoever moved in the last so many seconds scares one that sits this close, in metres
const CALM := 0.5
const SCARED := 1.3
# It never flies quite straight: how fast it drifts to all sides, in m/s
const LOOSE := 0.5
# This close to what it lands on it's there, in metres
const LANDS := 0.05
# When it visits a head: after how long of holding still, how close to flowers in metres, how long it stays, and how often one of
# everyone gets a visit, in seconds
const STILL := 20.0
const FROM_FLOWERS := 4.0
const VISITS_FOR := Vector2(8, 25)
const VISITS_EVERY := 100.0
const MOVES := 0.3

# Who has one on their head, or on its way there
var host: Visitor
var _guest: Critter
# The last visit that is over, as there's only one each time
var _visited := -1

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void:
	super("butterflies", its_creatures, SEEN, ROOM, material)
	smooth_to = SMOOTH_TO

func sits_on(visitor: Visitor) -> bool: return host != null and host == visitor and _guest.is_resting and _guest.awake > 0

# Every now and then one comes to sit on the head of someone who has been still for a while. When, and on whose, is up to the time, so
# everyone sees the same one there.
func visit(is_bedtime: bool) -> void:
	var visit_now := floori(SharedTime.exact / VISITS_EVERY)
	var random := chances_of(["guest", visit_now])
	var since := SharedTime.exact - visit_now * VISITS_EVERY - random.next() * (VISITS_EVERY - VISITS_FOR.y)
	var is_time := since > 0 and since < random.between(VISITS_FOR.x, VISITS_FOR.y) and not is_bedtime
	if host:
		if is_time and host.still > MOVES and host in creatures.people: return
		# Off it goes, with a start, faster than whoever jumps up under it
		_guest.speed = Vector3(0, 2.5, 0)
		_guest.is_resting = false
		_guest = null
		host = null
		_visited = visit_now
		return
	if not is_time or _visited == visit_now: return
	var least := INF
	for visitor in creatures.people:
		# None of them leave their flowers for the beach, or the dock
		if visitor.still < STILL or not visitor.is_shown or creatures.flower_map.closest(visitor.at.x, visitor.at.z, FROM_FLOWERS) == Vector3.INF: continue
		if not creatures.obstacles.is_open(visitor.head, CLEAR): continue
		var chance := chances_of(["guest", visit_now, visitor.id]).next()
		if chance >= least: continue
		least = chance
		host = visitor
	if not host: return
	# The one that lives the closest
	for critter in critters: if not _guest or _away(critter) < _away(_guest): _guest = critter
	if not _guest: host = null

func _away(critter: Critter) -> float: return Vector2(critter.home.x - host.at.x, critter.home.z - host.at.z).length_squared()

# It flutters around its flowers, and sits down on some
func plan(number: int, pause: Pause) -> Trip:
	var random := chances_of([name, number])
	var best: Trip
	for i in HOMES:
		var home := creatures.find_flower(random)
		if home == Vector3.INF: return null
		var trip := await _trip_from(home, random, pause)
		if not best or trip.places.size() > best.places.size(): best = trip
		if best.places.size() >= STOPS_LEAST: break
	if best.places.is_empty(): best.add(creatures.find_flower(random), SITS_FOR.y, true)
	return best.finish(GETS_THERE, random.next())

func _trip_from(home: Vector3, random: PawRandom, pause: Pause) -> Trip:
	var trip := Trip.new()
	var from := home
	var rests := true
	for i in STOPS:
		if pause.is_due(): await pause.over()
		rests = not rests and random.next() < SITS
		var there := _place_next_to(from, home, rests, random)
		# It only sits down on flowers, or flies on if it gets to none
		if there == Vector3.INF and rests:
			rests = false
			there = _place_next_to(from, home, rests, random)
		if there == Vector3.INF: continue
		from = there
		trip.add(from, random.between(SITS_FOR.x, SITS_FOR.y) if rests else random.between(FLIES_FOR.x, FLIES_FOR.y), rests)
	return trip

# A flower, or next to one if it doesn't rest there, that it gets to, or Vector3.INF
func _place_next_to(from: Vector3, home: Vector3, rests: bool, random: PawRandom) -> Vector3:
	for k in TRIES:
		var there := creatures.flower_map.closest(home.x + random.between(-FAR, FAR), home.z + random.between(-FAR, FAR), NEAR)
		if there == Vector3.INF: continue
		there.y += 0.02
		if not rests:
			there.x += random.between(-ASIDE, ASIDE)
			there.z += random.between(-ASIDE, ASIDE)
			there.y = creatures.land.floor_height(there.x, there.z) + random.between(HEIGHT.x, HEIGHT.y)
		if there.distance_to(from) > SAME and creatures.obstacles.is_way_open(from, there, CLEAR, CLEAR_TO_REST if rests else CLEAR_AT_ENDS): return there
	return Vector3.INF

func move(critter: Critter, seconds: float) -> bool:
	var to := host if critter == _guest else null
	if to:
		critter.target = to.head
		critter.is_resting = critter.at.distance_to(critter.target) < LANDS
		if critter.is_resting: critter.at = critter.target
	else:
		var stop := critter.trip.stop
		var is_scared := critter.trip.is_rest and critter.around.any(func(one: Visitor) -> bool: return one.still < CALM and one.beside(stop) < SCARED)
		var waits := head(critter, is_scared)
		critter.is_resting = not waits and critter.trip.is_rest and critter.at.distance_to(critter.target) < LANDS
	if critter.is_resting:
		hold(critter, RESTS)
		critter.speed = Vector3.ZERO
		return to != null
	hold(critter, FLIES)
	var distance := critter.fly(seconds, PACE_TO_HOST if to else PACE, AGILITY)
	# Once it's on its way, until it's about to land
	var loose := minf(minf(1, distance), critter.trip.since) * LOOSE * seconds
	var time := SharedTime.short()
	critter.at += Vector3(sin(time * 3.1 + critter.number), cos(time * 12), cos(time * 2.7 + critter.number * 2)) * loose
	stay_out(critter, seconds, CLOSEST)
	# The closer it is to the head it sits down on, the less room it needs there
	go_around(critter, seconds, to, minf(room, (critter.at.distance_to(critter.target) - LANDS) / 2))
	return true
