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

var _mesh: ArrayMesh
var _shadow: ArrayMesh

const PAINT_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const MORE_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT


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
