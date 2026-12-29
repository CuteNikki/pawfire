class_name Bees
extends Flock
# They hover over a flower for a moment, and then over the next one

const TINTS: Array[String] = ["#ffffff"]
const SEEN := 16.0
const ROOM := 0.12
const SMOOTH_TO := 9.0
const FLIES := Vector3(0.35, 0.6, 70)
const PACE := 2.2
const AGILITY := 5.0
# To how many flowers it goes, how far from where it lives, in metres, how fast it gets there, and how long it stays, in seconds
const STOPS := 18
const FAR := 5.0
const GETS_THERE := 1.7
const STAYS_FOR := Vector2(1.5, 4)
# How far above a flower it hovers, and how far around that, in metres
const ABOVE := 0.09
const HOVERS := Vector3(0.09, 0.05, 0.09)
# It goes to the closest of so many, but not to the one it's at, and flowers this close to a spot count as being there, in metres
const LOOKS_AT := 3
const SAME := 0.3
const NEAR := 1.5
const TRIES := 20
# If there are fewer flowers than this that it gets to, it looks for somewhere else to live, so many times
const STOPS_LEAST := 9
const HOMES := 5
# How far from everything its way leads, and where it hovers, and how close it gets when it left that, in metres
const CLEAR := 0.22
const CLEAR_AT_ENDS := 0.16
const CLOSEST := 0.08

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void:
	super("bees", its_creatures, SEEN, ROOM, material)
	smooth_to = SMOOTH_TO

# From one flower to the next
func plan(number: int, pause: Pause) -> Trip:
	var random := chances_of([name, number])
	var best: Trip
	for i in HOMES:
		var home := creatures.find_flower(random)
		if home == Vector3.INF: return null
		var trip := await _trip_from(home, random, pause)
		if not best or trip.places.size() > best.places.size(): best = trip
		if best.places.size() >= STOPS_LEAST: break
	return best.finish(GETS_THERE, random.next())

func _trip_from(home: Vector3, random: PawRandom, pause: Pause) -> Trip:
	var trip := Trip.new()
	var from := home + Vector3.UP * ABOVE
	# Whether it gets to a flower from another one, as it comes across the same ones again and again
	var known: Dictionary[Vector3, Dictionary] = {}
	trip.add(from, random.between(STAYS_FOR.x, STAYS_FOR.y))
	for i in STOPS:
		if pause.is_due(): await pause.over()
		var next := Vector3.INF
		var least := INF
		var seen_so_far := 0
		if not known.has(from): known[from] = {}
		var gets_to := known[from]
		for k in TRIES:
			if seen_so_far == LOOKS_AT: break
			var flower := creatures.flower_map.closest(home.x + random.between(-FAR, FAR), home.z + random.between(-FAR, FAR), NEAR)
			if flower == Vector3.INF: continue
			var away := Vector2(flower.x - from.x, flower.z - from.z).length()
			if away < SAME: continue
			if not gets_to.has(flower): gets_to[flower] = creatures.obstacles.is_way_open(from, flower + Vector3.UP * ABOVE, CLEAR, CLEAR_AT_ENDS)
			if not gets_to[flower]: continue
			seen_so_far += 1
			if away >= least: continue
			least = away
			next = flower + Vector3.UP * ABOVE
		if next == Vector3.INF: continue
		from = next
		trip.add(from, random.between(STAYS_FOR.x, STAYS_FOR.y))
	return trip

func move(critter: Critter, seconds: float) -> bool:
	hold(critter, FLIES)
	head(critter)
	var hover := SharedTime.short() * 2 + critter.size * 40
	critter.target += Vector3(sin(hover), sin(hover * 1.7), cos(hover * 0.8)) * HOVERS
	critter.fly(seconds, PACE, AGILITY)
	stay_out(critter, seconds, CLOSEST)
	go_around(critter, seconds)
	return true
