class_name Rustle
extends RefCounted
# Where plants give way: around everyone's feet, and for a moment behind them. rustle.ts of Pawfire. The shaders find the spots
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
const GLOBALS := ["pushes_a", "pushes_b", "pushes_c"]

# Where someone stepped, and how many seconds ago in w
var trail: Array[Vector4] = []
var last: Dictionary[Variant, Vector3] = {}
var time := 0.0

# `visitors` has everyone as `Nature.update` says
func update(seconds: float, visitors: Dictionary, eyes: Vector3) -> void:
	time += seconds
	for i in range(trail.size() - 1, -1, -1):
		trail[i].w += seconds
		if trail[i].w >= SWING_SECONDS: trail.remove_at(i)
	for id: Variant in last.keys():
		if not visitors.has(id): last.erase(id)
	# Only what's closest to the player is seen, so nobody else leaves a trail
	var near: Array[Variant] = []
	var aways := PackedFloat32Array()
	for id: Variant in visitors:
		var there: Vector3 = visitors[id].at
		var away := (there.x - eyes.x) * (there.x - eyes.x) + (there.z - eyes.z) * (there.z - eyes.z)
		if away > SEEN * SEEN or (near.size() == PUSHES and away >= aways[-1]): continue
		var place := aways.bsearch(away)
		aways.insert(place, away)
		near.insert(place, id)
		if near.size() > PUSHES:
			near.pop_back()
			aways.resize(PUSHES)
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
	# Then the steps they just took, the last ones first
	for i in range(trail.size() - 1, -1, -1):
		if pushes.size() >= PUSHES: break
		pushes.append(Vector4(trail[i].x, trail[i].y, trail[i].z, sin(trail[i].w * 15) * exp(-trail[i].w * 3) * 0.7))
	for i in GLOBALS.size():
		var four := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
		for k in 4: if i * 4 + k < mini(PUSHES, pushes.size()): four[k] = pushes[i * 4 + k]
		RenderingServer.global_shader_parameter_set(GLOBALS[i], four)
