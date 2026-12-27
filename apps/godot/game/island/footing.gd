class_name Footing
extends RefCounted
# What someone stands on: ground.ts of Pawfire. For steps, prints, dust and sounds.

# Once this much of the ground is covered, people walk on snow
const DEEP := 0.6
# Below these heights there's sand, and wet sand, in metres. Rivers only have a thin line of it.
const SAND_COAST := 0.92
const SAND_RIVER := 0.26
const WET_SAND := 0.12
# How much the edges of each kind waver
const RAGGED_DIRT := 1.6
const RAGGED_SAND := 0.6
const RAGGED_WET := 0.15
# Someone this far above the ground stands on something else, in metres
const ABOVE := 0.12
# A fire keeps the ground around it free of snow, this far out in metres
const MELTED := 2.3
# How far away the snow can be that someone reaches for, and in how many ways around them to look
const SNOW_REACH := 0.7
const WAYS := 12

# Whether someone with their feet at `at` stands on the ground itself, instead of on something above it
static func is_on_ground(land: Land, at: Vector3) -> bool: return at.y <= land.terrain_height(at.x, at.z) + ABOVE

# Below this height there's sand at a spot
static func sand_line(land: Land, x: float, z: float) -> float:
	return lerpf(SAND_COAST, SAND_RIVER, smoothstep(8, 15, -land.coast_distance(x, z)) * (1 - land.on_strand(x, z)))

# The same as `ragged` in terrain.gdshader
static func _ragged(x: float, z: float) -> float:
	return (sin(x * 2.3 + z * 1.1) * 0.1 + sin(z * 3.1 - x * 1.7) * 0.1
		+ sin(x * 9 + sin(z * 7) * 1.5) * 0.035 + sin(z * 11 + sin(x * 8) * 1.5) * 0.035)

# What there is on the ground itself: 'grass', 'dirt', 'sand' or 'wetSand', or nothing in the water. What stands on it is up to
# whoever asks, by `is_on_ground`.
static func ground_at(land: Land, x: float, z: float) -> StringName:
	var height := land.terrain_height(x, z)
	if height < 0 or land.in_spring(x, height, z) > 0: return &""
	var wavers := _ragged(x, z)
	if height + wavers * RAGGED_WET < WET_SAND: return &"wetSand"
	if height + wavers * RAGGED_SAND < sand_line(land, x, z): return &"sand"
	return &"dirt" if land.bare_distance(x, z) + wavers * RAGGED_DIRT < 0 else &"grass"

# The same, but `on` is what someone stands on there, on snow once enough of it lies there, and in puddles after it poured
static func felt_at(land: Land, x: float, z: float, on: StringName, snow_cover: float, puddles: Puddles) -> StringName:
	if on == &"dirt" and puddles and puddles.is_in(x, z): return &"puddle"
	if snow_cover < DEEP or not on or on == &"wetSand" or on == &"dirt": return on
	# It flies up from rocks and logs as well, where it's too thin for prints
	var fire := Here.burning_near(x, z)
	return on if sqrt((x - fire.x) ** 2 + (z - fire.z) ** 2) < MELTED else &"snow"

# The closest way to where there's snow in winter, in radians around y, or NAN if there's none within reach. Right here is `yaw`.
static func way_to_snow(land: Land, x: float, z: float, yaw: float) -> float:
	var lies := func(at_x: float, at_z: float) -> bool:
		var fire := Here.burning_near(at_x, at_z)
		return sqrt((at_x - fire.x) ** 2 + (at_z - fire.z) ** 2) > MELTED + SNOW_REACH and ground_at(land, at_x, at_z) in [&"grass", &"sand"]
	if lies.call(x, z): return yaw
	# Straight ahead first, and then further and further to both sides
	for i in WAYS:
		var way := yaw + ceilf(i / 2.0) * (1 if i % 2 else -1) * TAU / WAYS
		if lies.call(x + sin(way) * SNOW_REACH, z + cos(way) * SNOW_REACH): return way
	return NAN
