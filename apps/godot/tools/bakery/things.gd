extends SceneTree
# godot --headless --path . --script tools/bakery/things.gd: puts what tools/bakery/things.ts and pictures.ts wrote into
# made/things/*.res. With an override.cfg of `compression/formats/zstd/compression_level=19` they get smallest: see things.sh.

const FROM := "res://build/bake/things/"
const TO := "res://made/things/"
const LAYER := Vector2i(1024, 512)
const GRIN := Vector2i(256, 256)
const SIGNS := Vector2i(1024, 1024)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	for file in DirAccess.get_files_at(FROM):
		if not file.ends_with(".bin"): continue
		var name := file.get_basename()
		var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FROM + name + ".json"))
		var bytes := FileAccess.get_file_as_bytes(FROM + file)
		var shelf := ThingShelf.new()
		shelf.packed = bytes.compress(FileAccess.COMPRESSION_ZSTD)
		shelf.unpacked_size = bytes.size()
		shelf.errors = PackedFloat32Array(about.errors)
		for entry: Dictionary in about.entries: shelf.entries[entry.name] = entry
		if FileAccess.file_exists(FROM + name + "-0.rgba"): shelf.pictures = pictures(name)
		if name == "halloween":
			var grin := Image.create_from_data(GRIN.x, GRIN.y, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(FROM + "grin-0.rgba"))
			grin.generate_mipmaps()
			shelf.picture = ImageTexture.create_from_image(grin)
		# It is packed already, but for the pictures
		ResourceSaver.save(shelf, TO + name + ".res", ResourceSaver.FLAG_COMPRESS if shelf.pictures else ResourceSaver.FLAG_NONE)
		print(name, " ", shelf.entries.size(), " ", shelf.packed.size())
	save_signs()
	quit()


# The names on signs, with where each is in their picture
func save_signs() -> void:
	var shelf := ThingShelf.new()
	var cells: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FROM + "signs.cells.json"))
	for name: String in cells: shelf.entries[name] = cells[name]
	var ink := Image.create_from_data(SIGNS.x, SIGNS.y, false, Image.FORMAT_R8, FileAccess.get_file_as_bytes(FROM + "signs.r8"))
	ink.generate_mipmaps()
	shelf.picture = ImageTexture.create_from_image(ink)
	ResourceSaver.save(shelf, TO + "signs.res", ResourceSaver.FLAG_COMPRESS)


func pictures(name: String) -> Texture2DArray:
	var layers: Array[Image] = []
	while FileAccess.file_exists(FROM + "%s-%d.rgba" % [name, layers.size()]):
		var data := FileAccess.get_file_as_bytes(FROM + "%s-%d.rgba" % [name, layers.size()])
		var layer := Image.create_from_data(LAYER.x, LAYER.y, false, Image.FORMAT_RGBA8, data)
		layer.generate_mipmaps()
		layers.append(layer)
	var made := Texture2DArray.new()
	made.create_from_images(layers)
	return made
