class_name Roofs
extends RefCounted
# Whether a spot has a tent or a shelter above it, and where that keeps the ground free of snow

const TENT := Vector2(1.7, 1.75)
# Where no snow gets to the ground below those without a floor of their own: how far from the middle along the roof, and how far
# around that, in metres. The wind blows a little of it in below the edge.
const BARE: Dictionary[StringName, Array] = { &"mushroom": [Vector2(0, 2.1)], &"boat": [Vector2(-0.9, 1.4), Vector2(0.9, 1.4)] }

# All such places of an island: x, z and how far around those, as the ground's shader takes them
static func bare_below(land: Land) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for prop in land.props: found.append_array(_bare_at(prop))
	return found

static func _bare_at(prop: Prop) -> Array[Vector3]:
	var found: Array[Vector3] = []
	if prop.kind != &"shelter": return found
	for one: Vector2 in BARE.get(Shelters.NAMES[prop.shape], []):
		var along := one.x * prop.scale
		found.append(Vector3(prop.x + cos(prop.rotation) * along, prop.z - sin(prop.rotation) * along, one.y * prop.scale))
	return found

# Whether a roof keeps the snow off the ground at a spot
static func keeps_bare(land: Land, x: float, z: float, margin := 0.0) -> bool:
	for prop in land.near(x, z):
		for one in _bare_at(prop): if Vector2(x - one.x, z - one.y).length() < one.z + margin: return true
	return false

static func is_under(land: Land, x: float, z: float, margin := 0.0) -> bool:
	for prop in land.near(x, z): if (prop.kind == &"tent" or prop.kind == &"shelter") and outside(prop, x, z, margin) <= 0: return true
	return false

# About how many metres next to the edge of a roof a spot is, or below 0 under it or within `margin`
static func outside(prop: Prop, x: float, z: float, margin := 0.0) -> float:
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var across := absf(dx * cos(prop.rotation) - dz * sin(prop.rotation))
	var along := absf(dx * sin(prop.rotation) + dz * cos(prop.rotation))
	if prop.kind == &"tent": return maxf(across - TENT.x, along - TENT.y) - margin
	var roof: Dictionary = Shelters.KINDS[prop.shape].roof
	if roof.falls == &"around": return (sqrt((across / (roof.half + margin)) ** 2 + (along / (roof.depth + margin)) ** 2) - 1) * minf(roof.half, roof.depth)
	return maxf(across - roof.half, along - roof.depth) - margin
