extends SceneTree
# Makes made/sounds out of what tools/bakery/sounds.ts put into build/sounds, which runs this

const FROM := "res://build/sounds"
# Those that are needed right away are part of the game, and the browser gets the others once it runs
const TO := "res://made/sounds"
const LATER := "res://made/sounds/later"
const FIRST: Array[String] = ["menus", "messages"]
const QOA := { "compress/mode" = 2 }
# How much more there is of those that go on at both ends, in seconds. As many samples from the end are the same as those from
# the beginning, so going back to twice as far as that isn't heard.
const PADDING := 0.1

func _init() -> void:
	var total := { TO: 0, LATER: 0 }
	for name in DirAccess.get_directories_at(FROM):
		var recipe := SoundRecipes.ALL[StringName(name)]
		var cooked := Cooked.new()
		for i in DirAccess.get_files_at(FROM.path_join(name)).size():
			var ogg := FROM.path_join(name).path_join("%d.ogg" % i)
			if not FileAccess.file_exists(ogg):
				cooked.variants.append(AudioStreamWAV.load_from_file(ogg.replace(".ogg", ".wav"), QOA))
				continue
			var stream := AudioStreamOggVorbis.load_from_file(ogg)
			stream.loop = recipe.has("loops")
			stream.loop_offset = PADDING * 2 if stream.loop else 0.0
			cooked.variants.append(stream)
		var folder := TO if recipe.group in FIRST else LATER
		var path := folder.path_join(name + ".res")
		var problem := ResourceSaver.save(cooked, path, ResourceSaver.FLAG_COMPRESS)
		if problem != OK: printerr(path, " ", error_string(problem))
		total[folder] += FileAccess.get_file_as_bytes(path).size()
	for folder: String in total: print("%s %.2f MB" % [folder, total[folder] / 1e6])
	quit()
