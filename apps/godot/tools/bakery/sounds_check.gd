extends SceneTree
# Writes down what Godot makes out of every sound, for tools/bakery/sounds_check.ts, which runs this

const FROM := "res://made/sounds"
const TO := "res://build/heard"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TO)
	for name in SoundRecipes.ALL:
		var folder := FROM if ResourceLoader.exists(FROM.path_join(name + ".res")) else FROM.path_join("later")
		var cooked: Cooked = load(folder.path_join(name + ".res"))
		for i in cooked.variants.size():
			var stream := cooked.variants[i]
			var playback := stream.instantiate_playback()
			playback.start()
			var frames := playback.mix_audio(1.0, roundi(stream.get_length() * AudioServer.get_mix_rate()))
			FileAccess.open(TO.path_join("%s-%d.f32" % [name, i]), FileAccess.WRITE).store_buffer(frames.to_byte_array())
	quit()
