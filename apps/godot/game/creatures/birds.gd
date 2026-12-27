class_name Birds
extends Flock
# They hop around and peck, and fly off when someone comes too close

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
const STAYS_FOR := Vector2(0.7, 2.6)
const HOP_TURN := 1.4
# Birds hop around above this height, where no wave gets, in metres, and land and live above the next one
const DRY := 0.3
const MEADOW := 1.1
# How much room there has to be next to where one hops and lands, and how far from any camp, in metres
const HOP_ROOM := 0.4
const LAND_ROOM := 0.8
const FROM_CAMPS := 2.4
# How far one flies off, how far from everyone, in metres, and in how many ways it looks for a spot at once
const FLIES_OFF := Vector2(8, 26)
const FROM_PEOPLE := 7.0
const TRIES := 12
const ASIDE := 2.0
const PACE := 6.5
const HIGHEST := 7.5
const TURNS_BY := 7.0
# This close to where it's going it sees who is there, and lands, in metres
const LOOKS_FROM := 8.0
const LANDS := 0.12

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("birds", its_creatures, SEEN, ROOM, material)

func move(critter: Critter, seconds: float) -> bool:
	if not critter.is_resting: return _fly(critter, seconds)
	for visitor in critter.around:
		if visitor.beside(critter.at) < (SCARED_BY_CALM if visitor.still > CALM else SCARED) and _send_away(critter, visitor): return true
	critter.left -= seconds
	critter.since += seconds
	if critter.left <= 0: _think(critter)
	if critter.since > PECKS_AFTER: hold(critter, PECKS)
	var share := minf(1, critter.since / HOP_FOR)
	# It stays where it is from the frame on in which it lands
	if critter.is_resting and critter.at == critter.target: return false
	critter.at = critter.from.lerp(critter.target, share)
	critter.at.y += sin(share * PI) * HOP_HIGH
	if share == 1: critter.at = critter.target
	return true

func _think(critter: Critter) -> void:
	critter.left = randf_range(STAYS_FOR.x, STAYS_FOR.y)
	critter.since = 0
	hold(critter, FOLDED)
	critter.from = critter.at
	if randf() > HOPS: return
	critter.heading += randf_range(-HOP_TURN, HOP_TURN)
	var there := critter.at + Vector3(sin(critter.heading), 0, cos(critter.heading)) * randf_range(HOP_FAR.x, HOP_FAR.y)
	there.y = creatures.land.terrain_height(there.x, there.z)
	if there.y > DRY and creatures.is_free(there, HOP_ROOM, FROM_CAMPS): critter.target = there

func _fly(critter: Critter, seconds: float) -> bool:
	var way := Vector2(critter.target.x - critter.at.x, critter.target.z - critter.at.z)
	var distance := way.length()
	var whole := maxf(1, Vector2(critter.target.x - critter.from.x, critter.target.z - critter.from.z).length())
	var done := clampf(1 - distance / whole, 0, 1)
	var pace := PACE * minf(minf(1, 0.35 + done * 4), 0.12 + distance * 0.35)
	way /= maxf(distance, 0.01)
	critter.at.x += way.x * pace * seconds
	critter.at.z += way.y * pace * seconds
	# Over the treetops, if it goes far
	var height := sin(PI * sqrt(done)) * minf(HIGHEST, whole * 0.35) + lerpf(critter.from.y, critter.target.y, done)
	critter.at.y += (maxf(height, creatures.land.terrain_height(critter.at.x, critter.at.z)) - critter.at.y) * (1 - exp(-6 * seconds))
	critter.turn_to(atan2(way.x, way.y), seconds * TURNS_BY)
	go_around(critter, seconds)
	# Someone got to where it was going to land
	if distance < LOOKS_FROM and creatures.is_taken(critter.target, room * STAYS): _send_away(critter, null)
	elif distance < LANDS:
		critter.at = critter.target
		critter.home = critter.at
		critter.from = critter.at
		critter.is_resting = true
		critter.left = 1
		critter.since = 0
		hold(critter, FOLDED)
	return true

# Mostly away from whoever scared it. Returns false if it finds nowhere to go for now.
func _send_away(critter: Critter, from: Visitor) -> bool:
	var away := atan2(critter.at.x - from.at.x, critter.at.z - from.at.z) if from else randf() * TAU
	for i in TRIES:
		var turn := away + randf_range(-ASIDE, ASIDE)
		var there := critter.at + Vector3(sin(turn), 0, cos(turn)) * randf_range(FLIES_OFF.x, FLIES_OFF.y)
		there.y = creatures.land.terrain_height(there.x, there.z)
		if there.y < MEADOW or not creatures.is_free(there, LAND_ROOM, FROM_CAMPS): continue
		if creatures.people.any(func(one: Visitor) -> bool: return one.beside(there) < FROM_PEOPLE) or not creatures.is_clear(critter.at, there): continue
		critter.from = critter.at
		critter.target = there
		critter.is_resting = false
		hold(critter, FLIES)
		creatures.took_off.emit(critter.at)
		return true
	return false
