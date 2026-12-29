class_name ThingTop
extends RefCounted
# How high something made by hand is at a spot, for whoever walks on it. Its triangles are sorted by the squares of the ground they
# are over, so only a few have to be looked at. That's only done once someone asks.

# How wide those squares are, in metres
const SQUARE := 0.1

var _places: PackedVector3Array
var _index: PackedInt32Array
var _over: Dictionary[Vector2i, PackedVector3Array] = {}


# By what its shadow is made of, which has no lines. The rest of the shape isn't kept.
func _init(shape: ThingShape) -> void:
	_places = shape.cast_places
	_index = shape.cast_index


# Its highest spot below a height, as seen from itself, or NAN next to it
func at(x: float, below: float, z: float) -> float:
	if _index: _sort()
	var corners: PackedVector3Array = _over.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)), PackedVector3Array())
	var from := Vector3(x, below, z)
	var best := NAN
	for i in range(0, corners.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, corners[i], corners[i + 1], corners[i + 2])
		if hit != null and (is_nan(best) or hit.y > best): best = hit.y
	return best


func _sort() -> void:
	for i in range(0, _index.size(), 3):
		var triangle := PackedVector3Array([_places[_index[i]], _places[_index[i + 1]], _places[_index[i + 2]]])
		var least := triangle[0].min(triangle[1]).min(triangle[2])
		var most := triangle[0].max(triangle[1]).max(triangle[2])
		for across in range(floori(least.x / SQUARE), floori(most.x / SQUARE) + 1):
			for along in range(floori(least.z / SQUARE), floori(most.z / SQUARE) + 1):
				var its: PackedVector3Array = _over.get_or_add(Vector2i(across, along), PackedVector3Array())
				its.append_array(triangle)
				_over[Vector2i(across, along)] = its
	_places = PackedVector3Array()
	_index = PackedInt32Array()
