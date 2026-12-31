class_name CharacterPart
extends Resource
## The numbers of one part of a character, to be joined with others: see `CharacterShapes`. Not a mesh, as getting these back
## from the graphics card takes long in a browser.

var positions: PackedVector3Array
var normals: PackedVector3Array
## What only its paint knows: see `character.gdshaderinc`.
var own: PackedByteArray
## How round it is at each corner, for the line around it: see `outline.gdshaderinc`. Four numbers each: that, how much it's knitted, how far strips of ink are brought forward, and how far down it hangs.
var rounds: PackedByteArray
## Four joints for each corner, and how much each of them has to say.
var joints: PackedInt32Array
var weights: PackedFloat32Array
## Which corners it has under something worn over it, by its name: from where to where, as pairs. The triangles there count only those.
var under_corners: Dictionary[String, PackedInt32Array]
# The triangles, and by its name those that can still be seen under something, unless all can. Each number is only what it's more than
# the one before, as that repeats itself a lot and takes a third of the room.
var _steps: Dictionary[String, PackedInt32Array]

# Where corners are and where they face is written down in whole steps of 16 bits, from the least there is. Pictures are what can turn
# those into other numbers all at once, which takes no time.
const FINE := 1.0 / 16384.0
const LEAST := -2.0
const ROUGH := 1.0 / 512.0
const LEAST_FACING := -4.0

## All of it in one piece, for files that are a third of Godot's own: how much it is, and then that, packed.
@export var packed: PackedByteArray:
	get:
		var all := var_to_bytes([_shorts(positions, FINE, LEAST), _shorts(normals, ROUGH, LEAST_FACING), own, joints, _bytes(weights), under_corners, _steps, rounds])
		var piece := PackedByteArray([0, 0, 0, 0])
		piece.encode_u32(0, all.size())
		return piece + all.compress(FileAccess.COMPRESSION_ZSTD)
	set(piece):
		var all: Array = bytes_to_var(piece.slice(4).decompress(piece.decode_u32(0), FileAccess.COMPRESSION_ZSTD))
		positions = _from_shorts(all[0], FINE, LEAST)
		normals = _from_shorts(all[1], ROUGH, LEAST_FACING)
		own = all[2]
		joints = all[3]
		weights = _from_bytes(all[4])
		under_corners = all[5]
		_steps = all[6]
		rounds = all[7]


static func _shorts(from: PackedVector3Array, step: float, least: float) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(from.size() * 6)
	for i in from.size(): for k in 3: all.encode_u16(i * 6 + k * 2, roundi((from[i][k] - least) / step))
	return all


static func _from_shorts(from: PackedByteArray, step: float, least: float) -> PackedVector3Array:
	if not from: return PackedVector3Array()
	var picture := Image.create_from_data(from.size() / 6, 1, false, Image.FORMAT_RGB16, from)
	picture.convert(Image.FORMAT_RGBF)
	return Transform3D(Basis.from_scale(Vector3.ONE * step * 65535.0), Vector3.ONE * least) * picture.get_data().to_vector3_array()


static func _bytes(from: PackedFloat32Array) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(from.size())
	for i in from.size(): all[i] = roundi(from[i] * 255.0)
	return all


static func _from_bytes(from: PackedByteArray) -> PackedFloat32Array:
	if not from: return PackedFloat32Array()
	var picture := Image.create_from_data(from.size() / 4, 1, false, Image.FORMAT_RGBA8, from)
	picture.convert(Image.FORMAT_RGBAF)
	return picture.get_data().to_float32_array()


## Its triangles, or those that can still be seen under something, for corners that begin at `from`.
func index(by := "", from := 0) -> PackedInt32Array:
	var all: PackedInt32Array = _steps.get(by, _steps[""]).duplicate()
	var corner := from
	for i in all.size():
		corner += all[i]
		all[i] = corner
	return all


func set_index(all: PackedInt32Array, by := "") -> void:
	var steps := all.duplicate()
	for i in range(1, all.size()): steps[i] = all[i] - all[i - 1]
	if not by or steps != _steps[""]: _steps[by] = steps
