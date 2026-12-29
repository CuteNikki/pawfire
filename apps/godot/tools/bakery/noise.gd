extends SceneTree
# Makes made/noise.res, which game/noise.gdshaderinc reads: any number for each corner of a grid. A pixel has those of all four corners
# of its cell, for them to be one look into the picture.
#   godot --headless --path . --script tools/bakery/noise.gd

const WIDE := 128

func _init() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var corners := PackedByteArray()
	for i in WIDE * WIDE: corners.append(random.randi_range(0, 255))
	var bytes := PackedByteArray()
	for y in WIDE: for x in WIDE: for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		bytes.append(corners[(y + corner.y) % WIDE * WIDE + (x + corner.x) % WIDE])
	var picture := ImageTexture.create_from_image(Image.create_from_data(WIDE, WIDE, false, Image.FORMAT_RGBA8, bytes))
	print(error_string(ResourceSaver.save(picture, "res://made/noise.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
