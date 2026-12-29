class_name Rustle
extends RefCounted
# Where plants give way: around everyone's feet, for a moment behind them, and in bushes that rustle by themselves. rustle.ts of Pawfire. The shaders find the spots
# closest to the player in the globals `pushes_a` to `pushes_c`.

# How many spots push plants aside at once
const PUSHES := 10
# A plant that was brushed against swings for this many seconds
const SWING_SECONDS := 1.4
# How far away from the player plants give way, in metres, a little more than the shaders show
const SEEN := 24.0
# Whoever is faster than this walks, in m/s
const WALKS := 0.1
# Metres between two of those spots
const SPACING := 0.5
# How many bushes at most rustle by themselves at once, and how far that moves them, as a share of how far they give way
const STIRS := 2
const STIRRED := 1.0
# How quickly they shake, and turn from side to side meanwhile, in radians per second, and how far they turn
const SHAKES := 24.0
const WANDERS := 7.0
const ASIDE := 0.9
# The shaders only shake plants for less than this, and push them aside for more, and that at full strength from this far on, in metres
const STILL_SHAKES := 0.7
const FULL_FROM := 0.12
const GLOBALS := ["pushes_a", "pushes_b", "pushes_c"]

# Where someone stepped, and how many seconds ago in w
var trail: Array[Vector4] = []
var last: Dictionary[Variant, Vector3] = {}
var time := 0.0

# `visitors` has everyone as `Nature.update` says, and `stirs` the bushes that rustle by themselves
func update(seconds: float, visitors: Dictionary, eyes: Vector3, stirs: Array[Stirs.Stir] = []) -> void:
	time += seconds
	for i in range(trail.size() - 1, -1, -1):
		trail[i].w += seconds
		if trail[i].w >= SWING_SECONDS: trail.remove_at(i)
	for id: Variant in last.keys():
		if not visitors.has(id): last.erase(id)
	var stirring := stirs.filter(func(one: Stirs.Stir) -> bool: return Vector2(one.bush.x - eyes.x, one.bush.z - eyes.z).length() < SEEN)
	if stirring.size() > STIRS:
		stirring.sort_custom(func(a: Stirs.Stir, b: Stirs.Stir) -> bool: return a.middle.distance_squared_to(eyes) < b.middle.distance_squared_to(eyes))
		stirring.resize(STIRS)
	var most := PUSHES - stirring.size()
	# Only what's closest to the player is seen, so nobody else leaves a trail
	var near: Array[Variant] = []
	var aways := PackedFloat32Array()
	for id: Variant in visitors:
		var there: Vector3 = visitors[id].at
		var away := (there.x - eyes.x) * (there.x - eyes.x) + (there.z - eyes.z) * (there.z - eyes.z)
		if away > SEEN * SEEN or (near.size() == most and away >= aways[-1]): continue
		var place := aways.bsearch(away)
		aways.insert(place, away)
		near.insert(place, id)
		if near.size() > most:
			near.pop_back()
			aways.resize(most)
	var pushes: Array[Vector4] = []
	for id: Variant in near:
		var at: Vector3 = visitors[id].at
		# Whoever walks shakes them too
		pushes.append(Vector4(at.x, at.y, at.z, 1 + (sin(time * 24) * 0.25 if visitors[id].speed > WALKS else 0.0)))
		if last.has(id):
			var before := last[id]
			var went := Vector2(before.x - at.x, before.z - at.z).length()
			if went < SPACING: continue
			# Not from where someone was long ago, before they were among the closest again
			if went < SPACING * 2: trail.append(Vector4(before.x, at.y, before.z, 0))
		last[id] = at
	for one: Stirs.Stir in stirring: pushes.append(push_of(one, SharedTime.exact))
	# Then the steps they just took, the last ones first
	for i in range(trail.size() - 1, -1, -1):
		if pushes.size() >= PUSHES: break
		pushes.append(Vector4(trail[i].x, trail[i].y, trail[i].z, sin(trail[i].w * 15) * exp(-trail[i].w * 3) * 0.7))
	for i in GLOBALS.size():
		var four := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
		for k in 4: if i * 4 + k < mini(PUSHES, pushes.size()): four[k] = pushes[i * 4 + k]
		RenderingServer.global_shader_parameter_set(GLOBALS[i], four)

# What shakes a bush by itself. Each plant shakes in a direction of its own, so far, and away from the spot of the push as well, which is
# next to its root, a little to one side and then to the other.
static func push_of(stir: Stirs.Stir, time: float) -> Vector4:
	var bush := stir.bush
	var own := Vector2(cos(bush.x * 7.0), sin(bush.z * 7.0))
	var since := time - stir.shakes[0].from
	var way := Vector2.from_angle(own.angle() + sin(since * WANDERS) * ASIDE)
	var share := STIRRED * (Wind.CALMER if WeatherNow.less_motion else 1.0) * stir.at(time)
	var strength := minf(STILL_SHAKES, share / (1.0 + own.length())) * sin(since * SHAKES)
	return Vector4(bush.x - way.x * FULL_FROM, bush.y, bush.z - way.y * FULL_FROM, strength)
