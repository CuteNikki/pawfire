class_name FlowerMap
extends RefCounted
# Finds flowers close to a spot, for bees and butterflies

const SQUARE := 2.0

var flowers := PackedVector3Array()
var _squares: Dictionary[Vector2i, PackedInt32Array] = {}

func _init(its_flowers := PackedVector3Array()) -> void:
	flowers = its_flowers
	for i in flowers.size():
		var square := _square(flowers[i])
		if not _squares.has(square): _squares[square] = PackedInt32Array()
		_squares[square].append(i)

static func _square(spot: Vector3) -> Vector2i: return Vector2i(floori(spot.x / SQUARE), floori(spot.z / SQUARE))

# The closest one to a spot, less than `within` metres away, or nothing if there is none
func closest(x: float, z: float, within: float) -> Vector3:
	var found := Vector3.INF
	var least := within * within
	for i in range(floori((x - within) / SQUARE), floori((x + within) / SQUARE) + 1):
		for k in range(floori((z - within) / SQUARE), floori((z + within) / SQUARE) + 1):
			for number: int in _squares.get(Vector2i(i, k), PackedInt32Array()):
				var flower := flowers[number]
				var away := (flower.x - x) * (flower.x - x) + (flower.z - z) * (flower.z - z)
				if away >= least: continue
				least = away
				found = flower
	return found

# Lives by some flower. Wherever there are many of them, there are many of those who live there.
func home(land: Land, random: PawRandom) -> Vector3:
	const NEAR := 1.5
	const HOMES := 400
	for i in HOMES:
		# The first spot is for those who would find none
		var spot := land.anywhere(random.next)
		var flower := closest(spot.x, spot.z, NEAR) if i else Vector3.INF
		if flower != Vector3.INF: return flower
	return flowers[0] if flowers else Vector3.INF
