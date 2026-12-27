extends SceneTree
# Turns what tools/bakery/sky.ts wrote into Godot's own files: godot --headless --path . --script tools/bakery/sky.gd

# Clouds are far away: this share of their triangles is enough
const TRIANGLES := 0.2

var bytes: PackedByteArray
var base := 0

func _initialize() -> void:
	bytes = FileAccess.get_file_as_bytes(ProjectSettings.globalize_path("res://raw/sky.bin"))
	base = 4 + bytes.decode_u32(0)
	var info: Dictionary = JSON.parse_string(bytes.slice(4, base).get_string_from_utf8())
	make_clouds(info)
	make_islands(info.islands)
	quit()

func part(at: Array) -> PackedByteArray: return bytes.slice(base + int(at[0]), base + int(at[0]) + int(at[1]))

# Godot has the front of a triangle on the other side
func turned(index: PackedInt32Array) -> PackedInt32Array:
	for i in range(0, index.size(), 3):
		var one := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = one
	return index

func make_clouds(info: Dictionary) -> void:
	var all := CloudShapes.new()
	for i in info.shapes.size():
		var shape: Dictionary = info.shapes[i]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part(shape.position).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = part(shape.normal).to_vector3_array()
		arrays[Mesh.ARRAY_INDEX] = turned(part(shape.index).to_int32_array())
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, simpler(arrays), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		all.shapes.append(mesh)
		var places: Array[Transform3D] = []
		for cloud in info.clouds:
			if int(cloud.shape) != i: continue
			var m: Array = cloud.matrix
			places.append(Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14])))
		all.places.append(places)
	ResourceSaver.save(all, "res://made/clouds.res", ResourceSaver.FLAG_COMPRESS)

# With fewer triangles, and only the corners those need
func simpler(arrays: Array) -> Array:
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var whole := ImporterMesh.new()
	whole.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	whole.generate_lods(60, 25, [])
	for i in whole.get_surface_lod_count(0):
		var other := whole.get_surface_lod_indices(0, i)
		if other.size() >= arrays[Mesh.ARRAY_INDEX].size() * TRIANGLES: index = other
	print("%d of %d triangles" % [index.size() / 3, arrays[Mesh.ARRAY_INDEX].size() / 3])
	var kept: Dictionary[int, int] = {}
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in index.size():
		if not kept.has(index[i]):
			kept[index[i]] = places.size()
			places.append(arrays[Mesh.ARRAY_VERTEX][index[i]])
			normals.append(arrays[Mesh.ARRAY_NORMAL][index[i]])
		index[i] = kept[index[i]]
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays

func make_islands(shape: Dictionary) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = part(shape.position).to_vector3_array()
	var tones := part(shape.color).to_float32_array()
	var custom := PackedFloat32Array(tones)
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = part(shape.index).to_int32_array()
	var mesh := ArrayMesh.new()
	# Linear colors, finer than the 8 bits that `ARRAY_COLOR` has
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	ResourceSaver.save(mesh, "res://made/far-islands.res", ResourceSaver.FLAG_COMPRESS)
