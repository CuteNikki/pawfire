class_name Bees
extends Flock
# They hover over a flower for a moment, and then over the next one

const TINTS: Array[String] = ["#ffffff"]
const SEEN := 16.0
const ROOM := 0.12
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
# How far from everything its way leads, and how close it gets when it left that, in metres
const CLEAR := 0.18
const CLOSEST := 0.08

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("bees", its_creatures, SEEN, ROOM, material)

# From one flower to the next
func plan(number: int) -> Trip:
	var random := chances_of([name, number])
	var home := creatures.find_flower(random)
	if home == Vector3.INF: return null
	var trip := Trip.new()
	var from := home + Vector3.UP * ABOVE
	for i in STOPS:
		var next := from
		var least := INF
		var seen_so_far := 0
		for k in TRIES:
			if seen_so_far == LOOKS_AT: break
			var x := home.x + random.between(-FAR, FAR)
			var z := home.z + random.between(-FAR, FAR)
			var flower := creatures.flower_map.closest(x, z, NEAR)
			if flower == Vector3.INF: continue
			var away := Vector2(flower.x - from.x, flower.z - from.z).length()
			if away < SAME or not creatures.obstacles.is_way_open(from, flower + Vector3.UP * ABOVE, CLEAR): continue
			seen_so_far += 1
			if away >= least: continue
			least = away
			next = flower + Vector3.UP * ABOVE
		from = next
		trip.add(from, random.between(STAYS_FOR.x, STAYS_FOR.y))
	return trip.finish(GETS_THERE, random.next())

func move(critter: Critter, seconds: float) -> bool:
	hold(critter, FLIES)
	head(critter)
	var hover := SharedTime.short() * 2 + critter.size * 40
	critter.target += Vector3(sin(hover), sin(hover * 1.7), cos(hover * 0.8)) * HOVERS
	critter.fly(seconds, PACE, AGILITY)
	stay_out(critter, seconds, CLOSEST)
	go_around(critter, seconds)
	return true
