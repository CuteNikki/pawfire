class_name Ladybugs
extends Flock
# One walks a little over its log or rock, and stops to think, for as long as it likes

const TINTS: Array[String] = ["#e5453c", "#ef8a30", "#d63a52"]
const SEEN := 14.0
const ROOM := 0.03
const SMOOTH_TO := 2.5
# In m/s, and in radians per second
const PACE := 0.07
const TURNS_BY := 4.0
const FAR := Vector2(0.05, 0.3)
# How likely it stops to think, and for how long, in seconds
const THINKS := 0.5
const THINKS_FOR := Vector2(1, 9)
# To how many places it goes
const STOPS := 14
const TRIES := 12
# How much quicker it walks to catch up, and how far ahead it feels how steep it is, in metres
const HURRIES := 2.0
const AHEAD := 0.03
# How much room it needs on what it lives on, below what else is there, in metres
const UNDER := 0.05

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void:
	super("ladybugs", its_creatures, SEEN, ROOM, material)
	smooth_to = SMOOTH_TO

func plan(prop: Prop, random: PawRandom) -> Trip:
	var trip := Trip.new()
	var top := creatures.top_of(prop, prop.x, prop.z)
	var from := Vector3(prop.x, prop.y if is_nan(top) else top, prop.z)
	for i in STOPS:
		for k in TRIES:
			var turn := random.next() * TAU
			var far := random.between(FAR.x, FAR.y)
			var there := from + Vector3(sin(turn), 0, cos(turn)) * far
			there.y = creatures.top_of(prop, there.x, there.z)
			# Not where it gets steep, or ends
			if is_nan(there.y) or absf(there.y - from.y) > far or not creatures.obstacles.is_open(there + Vector3.UP * UNDER, UNDER, prop): continue
			from = there
			break
		var is_thinking := random.next() < THINKS
		var long := random.between(THINKS_FOR.x, THINKS_FOR.y)
		trip.add(from, long if is_thinking else 0.0)
	return trip.finish(PACE, random.next())

func move(critter: Critter, seconds: float) -> bool:
	if not critter.lives_on: return false
	var trip := critter.trip
	critter.target = trip.from.lerp(trip.stop, trip.done())
	var distance := Vector2(critter.target.x - critter.at.x, critter.target.z - critter.at.z).length()
	if trip.done() == 1 and distance < 0.001: return false
	critter.turn_to(trip.heading, seconds * TURNS_BY)
	# Not where someone sits. After that it catches up.
	if critter.around.is_empty() or not creatures.is_taken(critter.target, room): critter.at = critter.at.move_toward(critter.target, seconds * PACE * HURRIES)
	var top := creatures.top_of(critter.lives_on, critter.at.x, critter.at.z)
	if not is_nan(top): critter.at.y = top
	var ahead := creatures.top_of(critter.lives_on, critter.at.x + sin(critter.heading) * AHEAD, critter.at.z + cos(critter.heading) * AHEAD)
	critter.pitch = lerpf(critter.pitch, 0.0 if is_nan(ahead) else -atan2(ahead - critter.at.y, AHEAD), 1 - exp(-TURNS_BY * seconds))
	return true
