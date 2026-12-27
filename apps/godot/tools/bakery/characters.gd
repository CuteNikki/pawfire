extends SceneTree
# Makes Godot files of the shapes that tools/bakery/characters.ts converted: godot --headless --path . --script tools/bakery/characters.gd

const OUT := "res://made/characters/"
var bytes: PackedByteArray
var base := 0

func part(at: Array) -> PackedByteArray: return bytes.slice(base + int(at[0]), base + int(at[0]) + int(at[1]))

# Numbers with half the bits, which is plenty for something this small
func halves(from: PackedFloat32Array) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(from.size() * 2)
	for i in from.size(): all.encode_half(i * 2, from[i])
	return all

func _initialize() -> void:
	bytes = FileAccess.get_file_as_bytes(ProjectSettings.globalize_path("res://raw/characters/characters.bin"))
	base = 4 + bytes.decode_u32(0)
	var info: Dictionary = JSON.parse_string(bytes.slice(4, base).get_string_from_utf8())
	var corners := 0
	for name in info.meshes:
		var from: Dictionary = info.meshes[name]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part(from.position).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = part(from.normal).to_vector3_array()
		arrays[Mesh.ARRAY_CUSTOM0] = halves(part(from.own).to_float32_array())
		arrays[Mesh.ARRAY_BONES] = part(from.joints).to_int32_array()
		arrays[Mesh.ARRAY_WEIGHTS] = part(from.weights).to_float32_array()
		arrays[Mesh.ARRAY_INDEX] = part(from.index).to_int32_array()
		corners += arrays[Mesh.ARRAY_VERTEX].size()
		var mesh := ArrayMesh.new()
		var custom := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom)
		ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	info.erase("meshes")
	var kept := FileAccess.open(OUT + "characters.bytes", FileAccess.WRITE)
	kept.store_var(info)
	kept.close()
	print(corners, " corners")
	quit()
