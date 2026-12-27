class_name LandNoise
extends RefCounted
## Soft bumps between 0 and 1, about one a metre, always the same for the same seed.

const BITS := 0xffffffff

var seed: int
## The numbers at whole metres around where it's asked for, as working them out takes longer than looking them up. All of
## those up to `reach` metres from `middle_x` and `middle_z` have a place here.
var _known: PackedFloat64Array
var _wide: int
var _from_x: int
var _from_z: int


func _init(its_seed: int, reach := 0, middle_x := 0, middle_z := 0) -> void:
	seed = its_seed & BITS
	_wide = reach * 2 + 2
	_from_x = middle_x - reach
	_from_z = middle_z - reach
	_known.resize(_wide * _wide)
	_known.fill(NAN)


## Between 0 and 1 for a whole number of metres.
func corner(x: int, z: int) -> float:
	var h := ((x * 0x27d4eb2d) ^ (z * 0x165667b1) ^ seed) & BITS
	h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & BITS
	h = ((h ^ (h >> 12)) * 0x297a2d39) & BITS
	return (h ^ (h >> 15)) / 4294967296.0


func at(x: float, z: float) -> float:
	var cell_x := floorf(x)
	var cell_z := floorf(z)
	x -= cell_x
	z -= cell_z
	x = x * x * (3 - 2 * x)
	z = z * z * (3 - 2 * z)
	var column := int(cell_x) - _from_x
	var row := int(cell_z) - _from_z
	var a: float
	var b: float
	var c: float
	var d: float
	if column >= 0 and row >= 0 and column < _wide - 1 and row < _wide - 1:
		var i := row * _wide + column
		a = _known[i]
		b = _known[i + 1]
		c = _known[i + _wide]
		d = _known[i + _wide + 1]
		if is_nan(a): a = _look_up(i)
		if is_nan(b): b = _look_up(i + 1)
		if is_nan(c): c = _look_up(i + _wide)
		if is_nan(d): d = _look_up(i + _wide + 1)
	else:
		a = corner(int(cell_x), int(cell_z))
		b = corner(int(cell_x) + 1, int(cell_z))
		c = corner(int(cell_x), int(cell_z) + 1)
		d = corner(int(cell_x) + 1, int(cell_z) + 1)
	return (a * (1 - x) + b * x) * (1 - z) + (c * (1 - x) + d * x) * z


func _look_up(i: int) -> float:
	var value := corner(i % _wide + _from_x, i / _wide + _from_z)
	_known[i] = value
	return value
