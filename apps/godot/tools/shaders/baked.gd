extends SceneTree
# Writes down a material for each of the game's shaders: exporting only bakes those that one is made of, and ours all are in code. With
# those the first start with Vulkan doesn't have to translate them all. Run it after a shader has come or gone:
#   godot --headless --path . --script tools/shaders/baked.gd

const FOLDER := "res://made/baked"

func _initialize() -> void:
	if DirAccess.dir_exists_absolute(FOLDER): for name in DirAccess.get_files_at(FOLDER): DirAccess.remove_absolute(FOLDER.path_join(name))
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var all := ShaderKinds.shaders("spatial") + ShaderKinds.shaders("canvas_item")
	for path in all:
		var file := FileAccess.open(FOLDER.path_join(path.trim_prefix("res://game/").replace("/", "-").get_basename() + ".tres"), FileAccess.WRITE)
		file.store_string("[gd_resource type=\"ShaderMaterial\" format=3]\n\n[ext_resource type=\"Shader\" path=\"%s\" id=\"1\"]\n\n[resource]\nshader = ExtResource(\"1\")\n" % path)
	print("%d materials" % all.size())
	quit()
