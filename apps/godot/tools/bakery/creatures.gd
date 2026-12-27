extends SceneTree
# godot --headless --path . --script res://tools/bakery/creatures.gd: turns what creatures.ts wrote into made/creatures/creatures.res

# Colors paler than this in all of red, green and blue are tinted differently on each animal
const TINTED := 0.7

func _init() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://raw/creatures.bin")
	var header: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://raw/creatures.json"))
	var numbers := func(part: Dictionary) -> PackedByteArray: return bytes.slice(part.at, part.at + part.count * 4)
	var shapes := CreatureShapes.new()
	for kind: String in header:
		var part: Dictionary = header[kind]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = numbers.call(part.position).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = numbers.call(part.normal).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = numbers.call(part.wing).to_vector2_array()
		var color: PackedFloat32Array = numbers.call(part.color).to_float32_array()
		var halves := PackedByteArray()
		halves.resize(color.size() / 3 * 8)
		for i in color.size() / 3:
			for k in 3: halves.encode_half(i * 8 + k * 2, color[i * 3 + k])
			halves.encode_half(i * 8 + 6, float(minf(color[i * 3], minf(color[i * 3 + 1], color[i * 3 + 2])) >= TINTED))
		arrays[Mesh.ARRAY_CUSTOM0] = halves
		# Godot draws the front of triangles the other way around
		var index: PackedInt32Array = numbers.call(part.index).to_int32_array()
		index.reverse()
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.resource_name = kind
		shapes.meshes[kind] = mesh
	DirAccess.make_dir_recursive_absolute("res://made/creatures")
	print(ResourceSaver.save(shapes, "res://made/creatures/creatures.res", ResourceSaver.FLAG_COMPRESS), " ", shapes.meshes.size(), " animals")
	quit()
