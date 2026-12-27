class_name FlowerMap
extends RefCounted
# Finds flowers close to a spot, for bees and butterflies

const SQUARE := 6.0
# Any of the squares around a spot may have none, so it looks at some more
const TRIES := 6

var flowers := PackedVector3Array()
var _squares: Dictionary[Vector2i, PackedInt32Array] = {}

func _init(its_flowers := PackedVector3Array()) -> void:
	flowers = its_flowers
	for i in flowers.size():
		var square := _square(flowers[i])
		if not _squares.has(square): _squares[square] = PackedInt32Array()
		_squares[square].append(i)

static func _square(spot: Vector3) -> Vector2i: return Vector2i(floori(spot.x / SQUARE), floori(spot.z / SQUARE))

# One of the flowers around a spot, or `otherwise` if there are hardly any
func pick(spot: Vector3, otherwise: Vector3) -> Vector3:
	var middle := _square(spot)
	for i in TRIES:
		var some: PackedInt32Array = _squares.get(middle + (Vector2i(randi_range(-1, 1), randi_range(-1, 1)) if i else Vector2i.ZERO), PackedInt32Array())
		if some and (i or randf() < 0.5): return flowers[some[randi() % some.size()]]
	return otherwise

func anywhere(random: PawRandom) -> Vector3: return flowers[int(random.next() * flowers.size())]

# Whether there are any less than `most` metres away, which can't be more than a square
func has_near(spot: Vector3, most: float) -> bool:
	var middle := _square(spot)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for i in _squares.get(middle + Vector2i(x, z), PackedInt32Array()):
				if Vector2(flowers[i].x - spot.x, flowers[i].z - spot.z).length_squared() < most * most: return true
	return false
