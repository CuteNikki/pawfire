class_name ThingShape
extends Resource
# What something made by hand looks like, with the line around it in the same shape, for both to be drawn at once. Made by
# tools/bakery/things.gd. It keeps its corners in the open, for `ThingJoiner` to join several shapes into one.

@export var places: PackedVector3Array
@export var normals: PackedVector3Array
# The linear color of each corner and its kind, as four half floats: see game/island/thing.gdshaderinc. A line has its width there.
@export var paints: PackedByteArray
# Empty without a picture on it
@export var uvs: PackedVector2Array
# Four more numbers for what moves by itself, or empty
@export var more: PackedFloat32Array
@export var index: PackedInt32Array
# Fewer triangles, by how far off they are, in metres: from the finest to the coarsest
@export var lods: Dictionary[float, PackedInt32Array]
# What its shadow is made of, without any lines
@export var cast_places: PackedVector3Array
@export var cast_index: PackedInt32Array

# The same as `more` for its shadow, if that moves along
var cast_more := PackedFloat32Array()

var _mesh: ArrayMesh
var _shadow: ArrayMesh

# What the last number of `more` says, after where a corner is, seen from what it hangs on
const HANGS := 3.0
# How far away a simpler shape for the shadow may be from the real one, in metres
const ROUGHLY := 0.015
const FIRST_LINE := 6
const LAST_LINE := 9

const PAINT_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const MORE_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT


# Lets the wind swing whatever is below one of these spots, up to `wide` around and `long` down from it, in metres. Only before
# anything else is made of it.
func hang(spots: Array, wide: float, long: float) -> void:
	more = _seen_from(places, spots, wide, long)
	cast_more = _seen_from(cast_places, spots, wide, long)


static func _seen_from(corners: PackedVector3Array, spots: Array, wide: float, long: float) -> PackedFloat32Array:
	var numbers := PackedFloat32Array()
	numbers.resize(corners.size() * 4)
	var lowest := INF
	for spot: Vector3 in spots: lowest = minf(lowest, spot.y - long)
	for i in corners.size():
		var corner := corners[i]
		if corner.y < lowest: continue
		for spot: Vector3 in spots:
			var from := corner - spot
			if from.y > 0.0 or from.y < -long or absf(from.x) > wide or absf(from.z) > wide: continue
			for k in 3: numbers[i * 4 + k] = from[k]
			numbers[i * 4 + 3] = HANGS
			break
	return numbers


# What casts the shadow of something that moves in its shader, to be drawn with that one: a shape of its own, without any lines
func caster() -> ThingShape:
	var made := ThingShape.new()
	if cast_more:
		made.places = cast_places
		made.normals.resize(cast_places.size())
		made.normals.fill(Vector3.UP)
		made.paints.resize(cast_places.size() * 8)
		made.more = cast_more
		made.index = cast_index
		return made
	made.places = places
	made.normals = normals
	made.paints = paints
	made.more = more
	var simple: PackedInt32Array = lods.get(_error(), index)
	for i in range(0, simple.size(), 3):
		var kind := roundi(paints.decode_half(simple[i] * 8 + 6))
		if kind < FIRST_LINE or kind > LAST_LINE: made.index.append_array(simple.slice(i, i + 3))
	return made


# The coarsest that's still close enough
func _error() -> float:
	var best := 0.0
	for error: float in lods: if error <= ROUGHLY + 0.001: best = maxf(best, error)
	return best


func mesh() -> ArrayMesh:
	if _mesh: return _mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = paints
	if uvs: arrays[Mesh.ARRAY_TEX_UV] = uvs
	if more: arrays[Mesh.ARRAY_CUSTOM1] = more
	arrays[Mesh.ARRAY_INDEX] = index
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, PAINT_FORMAT | (MORE_FORMAT if more else 0))
	return _mesh


# What casts its shadow, or null if it has none
func shadow() -> ArrayMesh:
	if _shadow or cast_index.is_empty(): return _shadow
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = cast_places
	arrays[Mesh.ARRAY_INDEX] = cast_index
	_shadow = ArrayMesh.new()
	_shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _shadow
