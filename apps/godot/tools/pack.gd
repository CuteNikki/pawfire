extends SceneTree
# godot --headless --path . --script tools/pack.gd -- build/web: puts everything the browser gets once the game runs into files next
# to its page, one for each of `Later.PACKS`

func _init() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var problem := OK
	for name in Later.PACKS:
		var pack := PCKPacker.new()
		var to := folder.path_join(name)
		problem = maxi(problem, pack.pck_start(to))
		for file in Later.files(name): problem = maxi(problem, pack.add_file(file, file))
		problem = maxi(problem, pack.flush())
		if problem == OK: print("%s: %.2f MB" % [to, FileAccess.get_file_as_bytes(to).size() / 1e6])
		else: printerr(to, " failed: ", error_string(problem))
	quit(0 if problem == OK else 1)
