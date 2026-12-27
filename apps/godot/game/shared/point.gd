class_name Point
extends RefCounted
## A spot on the ground. Never a Vector2: those only have half of the digits, and islands have to be the same everywhere.

var x: float
var z: float


func _init(at_x := 0.0, at_z := 0.0) -> void:
	x = at_x
	z = at_z


## How far away another one is, in metres.
func distance_to(other: Point) -> float:
	var dx := x - other.x
	var dz := z - other.z
	return sqrt(dx * dx + dz * dz)


## A spot `along` and `across` this one when it's turned by `rotation`, which looks along +z without that.
func beside(rotation: float, along: float, across := 0.0) -> Point:
	var ahead := Exact.sin(rotation)
	var aside := Exact.cos(rotation)
	return Point.new(x + ahead * along + aside * across, z + aside * along - ahead * across)
