extends "res://tests/checks.gd"
# Whether all scripts of the game can be read, and every file they name by its path is there

# What can't be read without the library for voices, which only those have who make the programs
const FOR_VOICES := "res://game/sound/voice_program.gd"

# The first script of all, which names some of the others by their paths
const FIRST := "res://start.gd"

func run() -> void:
	look("res://game")
	find_named(FIRST)

func look(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "gd": continue
		var path := folder.path_join(file)
		if path == FOR_VOICES and not ClassDB.class_exists(&"LiveKitTrack"):
			print("Left out, as the library for voices isn't here: ", path)
			continue
		var script: GDScript = load(path)
		is_true(script != null and (script.can_instantiate() or script.is_abstract()), path)
		find_named(path)
	for inner in DirAccess.get_directories_at(folder): look(folder.path_join(inner))

# Nothing says so by itself when one of them has moved: the game only does without it, or loads it later
func find_named(script: String) -> void:
	for found in RegEx.create_from_string("res://game/[\\w/.-]+\\.\\w+").search_all(FileAccess.get_file_as_string(script)):
		if not ResourceLoader.exists(found.get_string()) and not FileAccess.file_exists(found.get_string()): is_true(false, "%s, which %s names" % [found.get_string(), script])
