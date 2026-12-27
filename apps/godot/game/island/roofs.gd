class_name Roofs
extends RefCounted
# Whether a spot has a tent or a shelter above it

const TENT := Vector2(1.7, 1.75)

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
