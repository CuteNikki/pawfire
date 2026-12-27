extends "res://tests/checks.gd"
# Whether all scripts of the game can be read

func run() -> void: look("res://game")

func look(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "gd": continue
		var script: GDScript = load(folder.path_join(file))
		is_true(script != null and (script.can_instantiate() or script.is_abstract()), folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder): look(folder.path_join(inner))
