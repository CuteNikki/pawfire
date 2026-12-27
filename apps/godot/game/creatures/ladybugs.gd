class_name Ladybugs
extends Flock
# One walks a little over its log or rock, and stops to think, for as long as it likes

const TINTS: Array[String] = ["#e5453c", "#ef8a30", "#d63a52"]
const SEEN := 14.0
const ROOM := 0.03
# In m/s, and in radians per second
const PACE := 0.07
const TURNS_BY := 4.0
const FAR := Vector2(0.05, 0.3)
# How likely it stops to think, and for how long, in seconds
const THINKS := 0.5
const THINKS_FOR := Vector2(1, 9)
# How many heights it knows on its way
const HEIGHTS := 6

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("ladybugs", its_creatures, SEEN, ROOM, material)

func move(critter: Critter, seconds: float) -> bool:
	critter.left -= seconds
	if critter.left <= 0: _think(critter)
	var way := Vector2(critter.target.x - critter.from.x, critter.target.z - critter.from.z)
	var far := way.length()
	# `since` is how much of the way it went, from 0 to 1
	if critter.since >= 1 or critter.heights.is_empty(): return false
	var heading := atan2(way.x, way.y)
	critter.turn_to(heading, seconds * TURNS_BY)
	critter.since = minf(1, critter.since + maxf(0, cos(heading - critter.heading)) * PACE * seconds / far)
	critter.at = critter.from.lerp(critter.target, critter.since)
	var along := minf(critter.since * (HEIGHTS - 1), HEIGHTS - 1.001)
	var step := int(along)
	critter.at.y = lerpf(critter.heights[step], critter.heights[step + 1], along - step)
	var steep := atan2(critter.heights[step + 1] - critter.heights[step], far / (HEIGHTS - 1))
	critter.pitch = lerpf(critter.pitch, -steep, 1 - exp(-TURNS_BY * seconds))
	return true

func _think(critter: Critter) -> void:
	critter.left = 0.1
	if not critter.lives_on: return
	var turn := randf() * TAU
	var far := randf_range(FAR.x, FAR.y)
	var there := critter.at + Vector3(sin(turn), 0, cos(turn)) * far
	var heights := PackedFloat32Array()
	for i in HEIGHTS:
		var spot := critter.at.lerp(there, i / (HEIGHTS - 1.0))
		var height := creatures.top_of(critter.lives_on, spot.x, spot.z)
		# Not where it gets steep, or ends
		if is_nan(height) or (heights and absf(height - heights[-1]) > far / (HEIGHTS - 1)): return
		heights.append(height)
	there.y = heights[-1]
	if creatures.is_taken(there, room * STAYS): return
	critter.heights = heights
	critter.from = critter.at
	critter.target = there
	critter.since = 0
	critter.left = far / PACE + (randf_range(THINKS_FOR.x, THINKS_FOR.y) if randf() < THINKS else 0.0)
