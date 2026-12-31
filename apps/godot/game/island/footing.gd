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
# How far below the sea the ground still only is wet, before anyone there stands in the water, in metres
const AWASH := 0.05
# Someone this far above the ground stands on something else, in metres
const ABOVE := 0.12
# How far from someone's middle their paws get, in metres
const PAW := 0.3
# A fire keeps the ground around it free of snow, this far out in metres
const MELTED := 2.3
# How far away the snow can be that someone reaches for, and in how many ways around them to look
const SNOW_REACH := 0.7
const WAYS := 12
# Where everyone walks, only patches of snow are left. All of this is as in terrain.gdshader: how much lies there, how much less where they
# walk, and once a blizzard has blown over that, and from where to where on next to the grass it's one of these. And how much there has to be
# for a paw, as the very edge of a patch is none.
const LIES := 1.06
const TRODDEN := 0.8
const BLOWN_OVER := 0.22
const TRODDEN_FROM := 0.45
const TRODDEN_ALL := -0.55
const FOR_A_PAW := 0.03

# The numbers of game/noise.gdshaderinc
static var _corners: Image

# Whether someone with their feet at `at` stands on the ground itself, instead of on something above it
static func is_on_ground(land: Land, at: Vector3) -> bool: return at.y <= land.terrain_height(at.x, at.z) + ABOVE

# Where a paw comes down of someone who stands at `body`, as high as they are. If it's next to what carries them, such as a log or a bench, that's
# in their middle.
static func paw_on(land: Land, paw: Vector3, body: Vector3) -> Vector3:
	paw.y = body.y
	var hangs := Surfaces.ground_at(land, paw.x, paw.z, paw.y, ABOVE) < paw.y - ABOVE
	return body if hangs and Surfaces.ground_at(land, body.x, body.z, body.y, ABOVE) >= body.y - ABOVE else paw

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
	if height < -AWASH or land.in_spring(x, height, z) > 0: return &""
	var wavers := _ragged(x, z)
	if height + wavers * RAGGED_WET < WET_SAND: return &"wetSand"
	if height + wavers * RAGGED_SAND < sand_line(land, x, z): return &"sand"
	return &"dirt" if land.bare_distance(x, z) + wavers * RAGGED_DIRT < 0 else &"grass"

# What someone with their feet at `at` stands on: that of the ground, 'cloth', 'wood', the 'hull' of a boat, a 'mushroom', 'stone', 'snow',
# 'puddle', or nothing in the water
static func felt_below(land: Land, at: Vector3, snow_cover: float, puddles: Puddles, snow_blown := 0.0) -> StringName:
	var on: StringName
	var prop := Surfaces.surface_at(land, at.x, at.z, at.y, ABOVE).prop
	# The step of a shelter is hardly higher than the ground
	if is_on_ground(land, at) and not (prop and prop.kind == &"shelter"):
		on = &"cloth" if Surfaces.is_under_tent(land, at.x, at.z) else ground_at(land, at.x, at.z)
		if snow_cover >= DEEP and _is_bare(land, at.x, at.z): snow_cover = 0.0
	else:
		if prop: on = PropKinds.KINDS[prop.kind].floor
		elif land.floor_height(at.x, at.z, at.y + ABOVE) > land.terrain_height(at.x, at.z) or _is_on_bench(land, at): on = &"wood"
		# Next to something nobody gets onto, or with a foot over a slope
		if not on: on = ground_at(land, at.x, at.z)
		# Snow never gets to all of a shelter but its roof
		if prop and prop.kind == &"shelter":
			var roof := Surfaces.top_of(prop, at.x, at.z)
			if roof == -INF or at.y < roof - ABOVE: return on
			on = Shelters.ROOF_FLOORS.get(Shelters.NAMES[prop.shape], on)
	return felt_at(land, at.x, at.z, on, snow_cover, puddles, snow_blown)

# Whether someone is on the bench of a table, which only those get onto who play there
static func _is_on_bench(land: Land, at: Vector3) -> bool:
	return land.near(at.x, at.z).any(func(prop: Prop) -> bool:
		return prop.kind == &"table" and absf(at.y - prop.y - TableRules.TABLE.bench.height) < ABOVE and Vector2(at.x - prop.x, at.z - prop.z).length() < TableRules.TABLE.bench.to + PAW)

# The same, but `on` is what someone stands on there, on snow once enough of it lies there, in a blizzard also on the ways, and in puddles
# after it poured
static func felt_at(land: Land, x: float, z: float, on: StringName, snow_cover: float, puddles: Puddles, snow_blown := 0.0) -> StringName:
	if on == &"dirt" and puddles and puddles.is_in(x, z): return &"puddle"
	if snow_cover < DEEP or not on or on == &"cloth" or on == &"wetSand" or on == &"dirt" and snow_blown < DEEP: return on
	# It flies up from rocks and logs as well, where it's too thin for prints
	return on if _is_by_fire(x, z) else &"snow"

static func _is_by_fire(x: float, z: float, margin := 0.0) -> bool:
	var fire := Here.burning_near(x, z)
	return sqrt((x - fire.x) ** 2 + (z - fire.z) ** 2) < MELTED + margin

# Whether no snow gets to the ground itself, or not within `margin` metres of a spot: below a roof without a floor, and around a
# hot spring, though it lies on the rocks there
static func _is_bare(land: Land, x: float, z: float, margin := 0.0) -> bool:
	for spring in land.springs:
		if sqrt((x - spring.x) ** 2 + (z - spring.z) ** 2) < Spot.SPRING.radius + Terrain.SPRING_MELTS + margin: return true
	return Roofs.keeps_bare(land, x, z, margin)

# The same as `noise_at` there, from 0 to 1
static func _noise_at(at: Vector2) -> float:
	if not _corners: _corners = (load("res://made/noise.res") as Texture2D).get_image()
	var cell := at.floor()
	var part := at - cell
	part = part * part * (Vector2(3, 3) - 2 * part)
	var any := _corners.get_pixel(posmod(int(cell.x), _corners.get_width()), posmod(int(cell.y), _corners.get_height()))
	return lerpf(lerpf(any.r, any.g, part.x), lerpf(any.b, any.a, part.x), part.y)

# Whether one of the patches that are left where everyone walks is at a spot, as `painted` in terrain.gdshader has it
static func _is_in_patch(land: Land, at: Vector2, snow_blown: float) -> bool:
	var turned := Vector2(at.x * 0.8 - at.y * 0.6, at.x * 0.6 + at.y * 0.8)
	var bits := _noise_at(turned * 0.7) * 0.5 + _noise_at(Vector2(turned.y, turned.x) * 1.9) * 0.35 + _noise_at(turned * 5.0) * 0.15
	var trodden := 1.0 - smoothstep(TRODDEN_ALL, TRODDEN_FROM, land.bare_distance(at.x, at.y) + (bits - 0.5) * 1.3)
	var drift := _noise_at(at * 0.45) * 0.6 + _noise_at(at * 1.7) * 0.28 + _noise_at(at * 7.0) * 0.12
	return LIES - lerpf(drift, bits, trodden) - trodden * lerpf(TRODDEN, BLOWN_OVER, snow_blown) > FOR_A_PAW

# Whether snow stays on the ground at a spot, unlike near a fire or a hot spring, below a roof, between the patches of it where everyone
# walks, where the waves get to, and on a step
static func keeps_snow(land: Land, x: float, z: float, snow_blown := 0.0) -> bool:
	if _is_by_fire(x, z, SNOW_REACH) or _is_bare(land, x, z, SNOW_REACH): return false
	var on := ground_at(land, x, z)
	if on != &"grass" and on != &"sand" and not (on == &"dirt" and _is_in_patch(land, Vector2(x, z), snow_blown)): return false
	var below := Surfaces.surface_at(land, x, z, land.terrain_height(x, z), ABOVE).prop
	return not (below and below.kind == &"shelter")

# The closest way to where there's snow in winter, in radians around y, or NAN if there's none within reach. Right here is `yaw`.
static func way_to_snow(land: Land, x: float, z: float, yaw: float, snow_blown := 0.0) -> float:
	if keeps_snow(land, x, z, snow_blown): return yaw
	# Straight ahead first, and then further and further to both sides
	for i in WAYS:
		var way := yaw + ceilf(i / 2.0) * (1 if i % 2 else -1) * TAU / WAYS
		# A patch may be smaller than that is far
		for far: float in [SNOW_REACH, SNOW_REACH / 2]: if keeps_snow(land, x + sin(way) * far, z + cos(way) * far, snow_blown): return way
	return NAN
