extends SceneTree
# godot --headless --path . --script tools/sound/pack.gd -- build/web/sounds.pck: puts everything the browser gets once the game
# runs into a file next to its page. The export for the browser leaves it out.

const FROM: Array[String] = ["res://made/sounds/later", "res://made/music"]

func _init() -> void:
	var pack := PCKPacker.new()
	var to: String = OS.get_cmdline_user_args()[0]
	var problem := pack.pck_start(to)
	for folder in FROM:
		for file in DirAccess.get_files_at(folder): problem = maxi(problem, pack.add_file(folder.path_join(file), folder.path_join(file)))
	problem = maxi(problem, pack.flush())
	if problem == OK: print("%s: %.2f MB" % [to, FileAccess.get_file_as_bytes(to).size() / 1e6])
	else: printerr(to, " failed: ", error_string(problem))
	quit(0 if problem == OK else 1)
