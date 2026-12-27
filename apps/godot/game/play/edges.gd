class_name Edges
# Where there's an edge to sit on with one's legs over it (edge.ts)

# How far down it has to go for legs to dangle, in metres, and how far behind the edge that counts
const DROP := 0.2
const DROP_WITHIN := 0.3
# Round and uneven tops start to fall away here
const ROUNDED := 0.06
# What it takes to step onto something, which isn't an edge
const STEP := 0.2
const PRECISION := 0.02
# How far behind the edge someone sits, for their legs to have room
const SEAT := 0.05
# How far away an edge can be to sit down on, in metres, and how far around to look for one, in radians
const REACH := 0.8
const TURN := PI / 2
const STEPS := 8

# How far away the edge of what someone stands on is in a direction, or INF without one in `reach`
static func ahead(at: Vector3, yaw: float, reach: float) -> float:
	var way := Vector2(sin(yaw), cos(yaw))
	var highest := at.y
	var distance := 0.0
	while distance <= reach:
		var height := _height(at, way, distance)
		highest = maxf(highest, height)
		if height <= highest - ROUNDED and _height(at, way, distance + DROP_WITHIN) < highest - DROP: return distance
		distance += PRECISION
	return INF

static func _height(at: Vector3, way: Vector2, distance: float) -> float:
	return Surfaces.surface_at(Here.land, at.x + way.x * distance, at.z + way.y * distance, at.y, STEP).height

# Whether the legs of someone who sits there hang over an edge
static func dangles(at: Vector3, yaw: float) -> bool: return ahead(at, yaw, SEAT * 2 + PRECISION) < INF

# Where to sit down on the closest edge out of those someone faces: { x, z, yaw }, or empty if there is none
static func seat_nearby(at: Vector3, yaw: float) -> Dictionary:
	var least := INF
	var best := 0.0
	for i in range(-STEPS, STEPS + 1):
		var way := yaw + float(i) / STEPS * TURN
		var distance := ahead(at, way, minf(least, REACH))
		if distance < least:
			least = distance
			best = way
	if least == INF: return {}
	return { x = at.x + sin(best) * (least - SEAT), z = at.z + cos(best) * (least - SEAT), yaw = best }
