extends SceneTree
# godot --headless --path . --script tools/bakery/boards.gd: turns what boards.ts wrote into made/boards/boards.res

const FROM := "res://build/bake/boards.json"

func _init() -> void:
	var shapes := BoardShapes.new()
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FROM))
	for name: String in all:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points(all[name].places)
		arrays[Mesh.ARRAY_NORMAL] = points(all[name].normals)
		arrays[Mesh.ARRAY_CUSTOM0] = ThingBuilder.halves(PackedFloat32Array(all[name].paints))
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(all[name].index)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.resource_name = name
		shapes.meshes[name] = mesh
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BoardShapes.FILE.get_base_dir()))
	print(error_string(ResourceSaver.save(shapes, BoardShapes.FILE, ResourceSaver.FLAG_COMPRESS)), ", ", shapes.meshes.size(), " shapes")
	quit()

func points(numbers: Array) -> PackedVector3Array: return PackedFloat32Array(numbers).to_byte_array().to_vector3_array()
