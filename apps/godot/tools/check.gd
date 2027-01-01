extends SceneTree
# For check.py: loads every script it is given, in one process. Mistakes go to the output, and the last line says that it got to the end.
func _init() -> void:
	var paths := OS.get_cmdline_user_args()
	for path in paths: ResourceLoader.load(path)
	print("CHECKED ", paths.size())
	quit()
