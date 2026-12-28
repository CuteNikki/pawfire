class_name CharacterPart
extends Resource
## The numbers of one part of a character, to be joined with others: see `CharacterShapes`. Not a mesh, as getting these back
## from the graphics card takes long in a browser.

var positions: PackedVector3Array
var normals: PackedVector3Array
## What only its paint knows: see `character.gdshader`.
var own: PackedByteArray
## How round it is at each corner, for the line around it: see `outline.gdshader`. Four numbers each: that, how much it's knitted, how far strips of ink are brought forward, and nothing.
var rounds: PackedByteArray
## Four joints for each corner, and how much each of them has to say.
var joints: PackedInt32Array
var weights: PackedFloat32Array
## Which corners it has under something worn over it, by its name: from where to where, as pairs. The triangles there count only those.
var under_corners: Dictionary[String, PackedInt32Array]
# The triangles, and by its name those that can still be seen under something, unless all can. Each number is only what it's more than
# the one before, as that repeats itself a lot and takes a third of the room.
var _steps: Dictionary[String, PackedInt32Array]

## All of it in one piece, for files that are half as big as Godot's own: how much it is, and then that, packed.
@export var packed: PackedByteArray:
	get:
		var all := var_to_bytes([positions, normals, own, joints, weights, under_corners, _steps, rounds])
		var piece := PackedByteArray([0, 0, 0, 0])
		piece.encode_u32(0, all.size())
		return piece + all.compress(FileAccess.COMPRESSION_ZSTD)
	set(piece):
		var all: Array = bytes_to_var(piece.slice(4).decompress(piece.decode_u32(0), FileAccess.COMPRESSION_ZSTD))
		positions = all[0]
		normals = all[1]
		own = all[2]
		joints = all[3]
		weights = all[4]
		under_corners = all[5]
		_steps = all[6]
		rounds = all[7]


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
