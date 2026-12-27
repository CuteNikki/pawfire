extends SceneTree
# godot --headless --path . --script res://tools/bakery/nature.gd: turns what nature.ts wrote into made/nature.res

var bytes: PackedByteArray

func floats(part: Variant) -> PackedFloat32Array: return bytes.slice(part.at, part.at + part.count * 4).to_float32_array() if part else PackedFloat32Array()

# Godot draws the front of triangles the other way around
func turned(part: Dictionary) -> PackedInt32Array:
	var index := bytes.slice(part.at, part.at + part.count * 4).to_int32_array()
	for i in range(0, index.size(), 3):
		var b := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = b
	return index

func points(values: PackedFloat32Array) -> PackedVector3Array: return values.to_byte_array().to_vector3_array()

func _init() -> void:
	bytes = FileAccess.get_file_as_bytes("res://raw/nature.bin")
	var header: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://raw/nature.json"))
	var shapes := NatureShapes.new()
	for name: String in header:
		var part: Dictionary = header[name]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points(floats(part.position))
		arrays[Mesh.ARRAY_NORMAL] = points(floats(part.normal))
		var corners: int = arrays[Mesh.ARRAY_VERTEX].size()
		var color := floats(part.color)
		var cap := floats(part.cap)
		var halves := PackedByteArray()
		halves.resize(corners * 8)
		for i in corners:
			for k in 3: halves.encode_half(i * 8 + k * 2, color[i * 3 + k] if color else 1.0)
			halves.encode_half(i * 8 + 6, cap[i] if cap else 0.0)
		arrays[Mesh.ARRAY_CUSTOM0] = halves
		var flags := Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if part.root:
			arrays[Mesh.ARRAY_CUSTOM1] = floats(part.root)
			flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		arrays[Mesh.ARRAY_INDEX] = turned(part.index)
		var lods := {}
		for lod: Dictionary in part.lods: lods[float(lod.error)] = turned(lod.index)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
		mesh.resource_name = name
		shapes.meshes[name] = mesh
	print(ResourceSaver.save(shapes, "res://made/nature.res", ResourceSaver.FLAG_COMPRESS), " ", shapes.meshes.size(), " shapes")
	quit()
