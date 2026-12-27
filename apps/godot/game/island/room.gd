class_name Room
extends RefCounted
# Who grows where, so that nothing grows inside something else: `Room` of scatter.ts

# How wide the squares are that spots are kept in, in metres. Nothing is wider than one of them.
const SQUARE := 2.0
# With what is wider made of circles, so many metres apart
const RESERVED := 0.6
# Three numbers for each: where, and how far around that
var taken: Dictionary[int, PackedFloat64Array] = {}

static func key(x: float, z: float) -> int: return floori(x / SQUARE) * 4096 + floori(z / SQUARE)

# Whether nothing is within `radius` metres of a spot
func is_free(x: float, z: float, radius: float) -> bool:
	var middle := key(x, z)
	for across: int in [-4096, 0, 4096]:
		for along in range(-1, 2):
			var there: PackedFloat64Array = taken.get(middle + across + along, NONE)
			for i in range(0, there.size(), 3):
				var dx := there[i] - x
				var dz := there[i + 1] - z
				var room := there[i + 2] + radius
				if dx * dx + dz * dz < room * room: return false
	return true
static var NONE := PackedFloat64Array()

# Takes a spot, unless it's too close to something
func take(x: float, z: float, radius: float) -> bool:
	if not is_free(x, z, radius): return false
	reserve(x, z, radius)
	return true

# Takes it whatever is there
func reserve(x: float, z: float, radius: float) -> void:
	var square := key(x, z)
	if not taken.has(square): taken[square] = PackedFloat64Array()
	taken[square].append_array([x, z, radius])

# Keeps a place free that's wider than what fits into the squares
func reserve_round(x: float, z: float, radius: float) -> void:
	var steps := ceili(radius / RESERVED)
	for i in range(-steps, steps + 1):
		for j in range(-steps, steps + 1):
			var away := sqrt((i * RESERVED) ** 2 + (j * RESERVED) ** 2)
			if away < radius: reserve(x + i * RESERVED, z + j * RESERVED, minf(RESERVED, radius - away))
