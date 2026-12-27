class_name Rustle
extends RefCounted
# Where plants give way: around everyone's feet, and for a moment behind them. rustle.ts of Pawfire. The shaders find the spots
# closest to the player in the globals `pushes_a` to `pushes_c`.

# How many spots push plants aside at once
const PUSHES := 10
# A plant that was brushed against swings for this many seconds
const SWING_SECONDS := 1.4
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
	var pushes: Array[Vector4] = []
	for id: Variant in visitors:
		var at: Vector3 = visitors[id].at
		# Whoever walks shakes them too
		pushes.append(Vector4(at.x, at.y, at.z, 1 + (sin(time * 24) * 0.25 if visitors[id].speed > WALKS else 0.0)))
		if last.has(id):
			var before := last[id]
			if Vector2(before.x - at.x, before.z - at.z).length() < SPACING: continue
			trail.append(Vector4(before.x, at.y, before.z, 0))
		last[id] = at
	for step in trail: pushes.append(Vector4(step.x, step.y, step.z, sin(step.w * 15) * exp(-step.w * 3) * 0.7))
	if pushes.size() > PUSHES:
		var away := func(one: Vector4) -> float: return Vector2(one.x - eyes.x, one.z - eyes.z).length_squared()
		pushes.sort_custom(func(a: Vector4, b: Vector4) -> bool: return away.call(a) < away.call(b))
	for i in GLOBALS.size():
		var four := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
		for k in 4: if i * 4 + k < mini(PUSHES, pushes.size()): four[k] = pushes[i * 4 + k]
		RenderingServer.global_shader_parameter_set(GLOBALS[i], four)
