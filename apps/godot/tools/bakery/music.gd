extends SceneTree
# Makes made/music out of what tools/music/make.sh put into build/music/out, which runs this

const FROM := "res://build/music/out"
const TO := "res://made/music"
const LOOPS: Array[StringName] = [Music.HOME]
# How much more there is of those at both ends, in seconds, as in tools/bakery/sounds.gd
const PADDING := 0.1

func _init() -> void:
	for name: StringName in [Music.HOME, Music.SUNRISE, Music.NIGHTFALL, Music.SNOW]:
		var stream := AudioStreamOggVorbis.load_from_file(FROM.path_join(name + ".ogg"))
		stream.loop = name in LOOPS
		stream.loop_offset = PADDING * 2 if stream.loop else 0.0
		var problem := ResourceSaver.save(stream, Music.MADE % name)
		print("%s %.1f s %.2f MB %s" % [name, stream.get_length(), FileAccess.get_file_as_bytes(Music.MADE % name).size() / 1e6, error_string(problem)])
	quit()
