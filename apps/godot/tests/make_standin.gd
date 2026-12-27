extends SceneTree
# godot --headless --path . --script tests/make_standin.gd: turns raw/land.json and raw/land.bin into tests/standin.res

func _init() -> void:
	var standin := Standin.new()
	standin.about = FileAccess.get_file_as_string("res://raw/land.json")
	var about: Dictionary = JSON.parse_string(standin.about)
	var bytes := FileAccess.get_file_as_bytes("res://raw/land.bin")
	var size := int(about.side * about.side * 4)
	var names := ["coast", "beach", "terrain", "trodden", "bare"]
	for i in names.size(): standin.fields[names[i]] = bytes.slice(i * size, (i + 1) * size).to_float32_array()
	print(ResourceSaver.save(standin, "res://tests/standin.res"))
	quit()
