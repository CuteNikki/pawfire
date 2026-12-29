class_name ThingShelf
extends Resource
# The shapes of everything made by hand that belong together, by their names. `ThingShelf.open('easter')` has those of a season.
# They are packed into one piece, which makes them less than half as big as Godot's own files, and unpacked when needed.

@export var packed: PackedByteArray
@export var unpacked_size: int
# What is in there, one after the other: see tools/bakery/things.ts
@export var entries: Dictionary[String, Dictionary]
# How far off the simpler triangles of all of them are, in metres
@export var errors: PackedFloat32Array
# What else is known about them, such as where the lights on a tree are
@export var about: Dictionary
# What is painted on some of them, one layer for each design
@export var layers: Array[Image]
# A single picture, for the face of a tree
@export var picture: Texture2D

var pictures: Texture2DArray:
	get:
		if not pictures and layers:
			for layer in layers: layer.generate_mipmaps()
			pictures = Texture2DArray.new()
			pictures.create_from_images(layers)
			layers = []
		return pictures
var _bytes: PackedByteArray
var _at := 0
var _made := {}


static func open(name: String) -> ThingShelf: return load("res://made/things/%s.res" % name)


func has_shape(name: String) -> bool: return entries.has(name)


func shape(name: String) -> ThingShape:
	if _made.has(name): return _made[name]
	if _bytes.is_empty(): _bytes = packed.decompress(unpacked_size, FileAccess.COMPRESSION_ZSTD)
	var entry := entries[name]
	_at = entry.at
	var made := ThingShape.new()
	var corners: int = entry.corners
	made.places = _take(corners * 12).to_vector3_array()
	made.normals = _take(corners * 12).to_vector3_array()
	made.paints = _take(corners * 8)
	if entry.hasUv: made.uvs = _take(corners * 8).to_vector2_array()
	if entry.hasMore: made.more = _take(corners * 16).to_float32_array()
	made.index = _take(int(entry.index) * 4).to_int32_array()
	for i: int in entry.lods.size():
		if entry.lods[i] > 0: made.lods[errors[i]] = _take(int(entry.lods[i]) * 4).to_int32_array()
	made.cast_places = _take(int(entry.castCorners) * 12).to_vector3_array()
	made.cast_index = _take(int(entry.castIndex) * 4).to_int32_array()
	_made[name] = made
	return made


# Lets go of what isn't needed anymore once everything is made
func forget() -> void:
	_bytes = PackedByteArray()
	_made = {}


func _take(count: int) -> PackedByteArray:
	_at += count
	return _bytes.slice(_at - count, _at)
