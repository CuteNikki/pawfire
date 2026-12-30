extends "res://tests/checks.gd"
# Whether all scripts of the game can be read

# What can't be read without the library for voices, which only those have who make the programs
const FOR_VOICES := "res://game/sound/voice_program.gd"

func run() -> void: look("res://game")

func look(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "gd": continue
		var path := folder.path_join(file)
		if path == FOR_VOICES and not ClassDB.class_exists(&"LiveKitTrack"):
			print("Left out, as the library for voices isn't here: ", path)
			continue
		var script: GDScript = load(path)
		is_true(script != null and (script.can_instantiate() or script.is_abstract()), path)
	for inner in DirAccess.get_directories_at(folder): look(folder.path_join(inner))
