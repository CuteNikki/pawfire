extends SceneTree
# godot --headless --path . --script res://tools/bakery/doing.gd: turns what doing.ts wrote into made/doing/*.res

const OUT := "res://made/doing/"
# How exact numbers have to be. The files get smaller with less.
const FINE := Vector3.ONE / 16384.0
const ROUGH := Vector3.ONE / 256.0
# How far outside of its shape something may be drawn, in metres: lines, and shoelaces, which hang off
const LINES := 0.05
const LACES := 0.8
var bytes: PackedByteArray

func floats(part: Dictionary) -> PackedFloat32Array: return bytes.slice(part.at, part.at + part.count * 4).to_float32_array()
func points(part: Dictionary, size: Vector3) -> PackedVector3Array:
	var all := floats(part).to_byte_array().to_vector3_array()
	for i in all.size(): all[i] = all[i].snapped(size)
	return all

func _init() -> void:
	bytes = FileAccess.get_file_as_bytes("res://raw/doing/doing.bin")
	var files: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://raw/doing/doing.json"))
	for file: String in files:
		var made := HeldShapes.new()
		for name: String in files[file].shapes: made.meshes[name] = mesh_of(name, files[file].shapes[name])
		for name: String in files[file].palettes:
			var styles: Array[PackedVector3Array] = []
			for numbers: Array in files[file].palettes[name]:
				var colors := PackedVector3Array()
				for i in range(0, numbers.size(), 3): colors.append(Vector3(numbers[i], numbers[i + 1], numbers[i + 2]))
				# Shaders want all of them
				colors.resize(HeldShapes.COLORS)
				styles.append(colors)
			made.palettes[name] = styles
		var info: Dictionary = files[file].info
		if info.has("picture"): made.picture = picture_of(info.picture)
		else: for name: String in info: made.lengths[name] = info[name]
		print(file, " ", error_string(ResourceSaver.save(made, OUT + file + ".res", ResourceSaver.FLAG_COMPRESS)), " ", made.meshes.size(), " shapes")
	quit()

func mesh_of(name: String, part: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points(part.position, FINE)
	arrays[Mesh.ARRAY_NORMAL] = points(part.normal, ROUGH)
	var paint := floats(part.paint)
	var halves := PackedByteArray()
	halves.resize(paint.size() * 2)
	for i in paint.size(): halves.encode_half(i * 2, paint[i])
	arrays[Mesh.ARRAY_CUSTOM0] = halves
	var flags := Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if part.more:
		arrays[Mesh.ARRAY_CUSTOM1] = floats(part.more)
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	# Godot draws the front of triangles the other way around. Lines are inside out, so they stay as they are.
	var index := bytes.slice(part.index.at, part.index.at + part.index.count * 4).to_int32_array()
	for i in range(0, index.size(), 3):
		var kind := int(paint[index[i] * 4 + 1])
		if kind == HeldShapes.LINE or kind == HeldShapes.LACE_LINE: continue
		var b := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = b
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	mesh.custom_aabb = mesh.get_aabb().grow(LACES if part.more else LINES)
	mesh.resource_name = name
	return mesh

func picture_of(from: Dictionary) -> ImageTexture:
	var data := bytes.slice(from.at, from.at + from.count * 4)
	var image := Image.create_from_data(from.width, from.width, false, Image.FORMAT_RGBA8, data)
	image.convert(Image.FORMAT_RGB8)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
