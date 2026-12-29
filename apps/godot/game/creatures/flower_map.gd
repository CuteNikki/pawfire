class_name FlowerMap
extends RefCounted
# Finds flowers close to a spot, for bees and butterflies

const SQUARE := 2.0

var flowers := PackedVector3Array()
# Their numbers, one square after the other, and where those of each square begin. There are so many squares in a column, the first of which
# is this one.
var _numbers := PackedInt32Array()
var _begins := PackedInt32Array()
var _first := Vector2i.ZERO
var _columns := 0
var _rows := 0

func _init(its_flowers := PackedVector3Array()) -> void:
	flowers = its_flowers
	if flowers.is_empty(): return
	var least := Vector2(INF, INF)
	var most := -least
	for flower in flowers:
		least = Vector2(minf(least.x, flower.x), minf(least.y, flower.z))
		most = Vector2(maxf(most.x, flower.x), maxf(most.y, flower.z))
	_first = Vector2i((least / SQUARE).floor())
	_columns = floori(most.x / SQUARE) - _first.x + 1
	_rows = floori(most.y / SQUARE) - _first.y + 1
	var squares := PackedInt32Array()
	_begins.resize(_columns * _rows + 1)
	for flower in flowers:
		var square := (floori(flower.x / SQUARE) - _first.x) * _rows + floori(flower.z / SQUARE) - _first.y
		squares.append(square)
		_begins[square + 1] += 1
	for square in _columns * _rows: _begins[square + 1] += _begins[square]
	var filled := _begins.duplicate()
	_numbers.resize(flowers.size())
	for i in flowers.size():
		_numbers[filled[squares[i]]] = i
		filled[squares[i]] += 1

# The closest one to a spot, less than `within` metres away, or nothing if there is none
func closest(x: float, z: float, within: float) -> Vector3:
	var found := Vector3.INF
	var least := within * within
	var from := maxi(floori((z - within) / SQUARE) - _first.y, 0)
	var to := mini(floori((z + within) / SQUARE) - _first.y, _rows - 1)
	if from > to: return found
	for column in range(maxi(floori((x - within) / SQUARE) - _first.x, 0), mini(floori((x + within) / SQUARE) - _first.x, _columns - 1) + 1):
		# Those of a column's squares are one after the other
		for i in range(_begins[column * _rows + from], _begins[column * _rows + to + 1]):
			var flower := flowers[_numbers[i]]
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
