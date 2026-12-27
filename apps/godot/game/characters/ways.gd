class_name Ways
extends RefCounted
## Tables by direction: a square whose middle is straight up and whose corners are straight down.

const CELLS := 32


static func way_of(cell: int) -> Vector3:
	var x := float(cell % CELLS) / (CELLS - 1) * 2.0 - 1.0
	var z := float(cell / CELLS) / (CELLS - 1) * 2.0 - 1.0
	var up := 1.0 - absf(x) - absf(z)
	if up >= 0.0: return Vector3(x, up, z).normalized()
	return Vector3((1.0 - absf(z)) * (-1.0 if x < 0.0 else 1.0), up, (1.0 - absf(x)) * (-1.0 if z < 0.0 else 1.0)).normalized()


## Where a direction is on the square, from 0 to the last cell each way.
static func spot_of(way: Vector3) -> Vector2:
	var all := absf(way.x) + absf(way.y) + absf(way.z)
	var x := way.x / all
	var z := way.z / all
	if way.y < 0.0:
		var folded := (1.0 - absf(z)) * (-1.0 if x < 0.0 else 1.0)
		z = (1.0 - absf(x)) * (-1.0 if z < 0.0 else 1.0)
		x = folded
	return Vector2(x + 1.0, z + 1.0) * 0.5 * (CELLS - 1)


static func nearest(way: Vector3) -> int:
	var spot := spot_of(way)
	return int(spot.y + 0.5) * CELLS + int(spot.x + 0.5)


## The number of a table in a direction, between those of the cells around it.
static func between(table: PackedFloat32Array, way: Vector3) -> float:
	var spot := spot_of(way)
	var x := mini(int(spot.x), CELLS - 2)
	var z := mini(int(spot.y), CELLS - 2)
	var at := z * CELLS + x
	return lerpf(lerpf(table[at], table[at + 1], spot.x - x), lerpf(table[at + CELLS], table[at + CELLS + 1], spot.x - x), spot.y - z)
