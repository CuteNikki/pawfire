extends SceneTree
# Writes down what Godot makes out of every sound, for tools/compare/sounds.ts, which runs this

const FROM := "res://made/sounds"
const TO := "res://build/heard"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TO)
	for file in DirAccess.get_files_at(FROM):
		if file.get_extension() != "res": continue
		var cooked: Cooked = load(FROM.path_join(file))
		for i in cooked.variants.size():
			var stream := cooked.variants[i]
			var playback := stream.instantiate_playback()
			playback.start()
			var frames := playback.mix_audio(1.0, roundi(stream.get_length() * AudioServer.get_mix_rate()))
			FileAccess.open(TO.path_join("%s-%d.f32" % [file.get_basename(), i]), FileAccess.WRITE).store_buffer(frames.to_byte_array())
	quit()
