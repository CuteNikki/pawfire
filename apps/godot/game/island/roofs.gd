class_name Roofs
extends RefCounted
# Whether a spot has a tent or a shelter above it

const TENT := Vector2(1.7, 1.75)
# Half the width and depth of the roof of each kind of shelter, and how it falls: to the sides, to the front, or all around
const SHELTERS := [[2.15, 1.8, "sides"], [3.3, 2.15, "front"], [2.55, 2.55, "around"], [2.35, 2.35, "around"], [2.75, 1.6, "around"]]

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
	var roof: Array = SHELTERS[prop.shape if prop.shape < SHELTERS.size() else 0]
	if roof[2] == "around": return (sqrt((across / (roof[0] + margin)) ** 2 + (along / (roof[1] + margin)) ** 2) - 1) * minf(roof[0], roof[1])
	return maxf(across - roof[0], along - roof[1]) - margin
