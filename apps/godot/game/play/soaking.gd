class_name Soaking
extends RefCounted
# Where to sit in a hot spring. In its middle that's anywhere, and close to its edge with the back to that and the water ahead.

# From how far away from the middle on it's the edge, and how far from the middle they sit there, in metres
const EDGE := 1.35
const SITS := 1.62
# How much room everyone has, in metres, and how far around the edge to look for some more each time, in radians
const ROOM := 0.85
const LOOKS := 0.3

# { x, z, yaw }, or empty if that's right here
static func place(land: Land, at: Vector3, others: Array[Vector3]) -> Dictionary:
	for spring in land.springs:
		var away := Vector2(at.x - spring.x, at.z - spring.z)
		if away.length() < EDGE or land.in_spring(at.x, at.y, at.z) <= 0: continue
		for i in ceili(TAU / LOOKS):
			# To one side, then to the other, further and further
			var way := away.angle() + LOOKS * ((i + 1) / 2) * (1 if i % 2 else -1)
			var spot := Vector2(spring.x, spring.z) + Vector2.from_angle(way) * SITS
			if others.any(func(other: Vector3) -> bool: return Vector2(other.x, other.z).distance_to(spot) < ROOM): continue
			return { x = spot.x, z = spot.y, yaw = atan2(spring.x - spot.x, spring.z - spot.y) }
	return {}
