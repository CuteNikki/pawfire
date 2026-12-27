extends SceneTree
# Makes made/sounds out of what tools/bakery/sounds.ts put into build/sounds, which runs this

const FROM := "res://build/sounds"
const TO := "res://made/sounds"
const QOA := { "compress/mode" = 2 }

func _init() -> void:
	var total := 0
	for name in DirAccess.get_directories_at(FROM):
		var cooked := Cooked.new()
		var files := DirAccess.get_files_at(FROM.path_join(name))
		for i in files.size():
			var ogg := FROM.path_join(name).path_join("%d.ogg" % i)
			var stream: AudioStream
			if FileAccess.file_exists(ogg): stream = AudioStreamOggVorbis.load_from_file(ogg)
			else: stream = AudioStreamWAV.load_from_file(ogg.replace(".ogg", ".wav"), QOA)
			cooked.variants.append(stream)
			cooked.peaks.append(peaks_of(stream, cooked))
		var path := TO.path_join(name + ".res")
		var problem := ResourceSaver.save(cooked, path, ResourceSaver.FLAG_COMPRESS)
		if problem != OK: printerr(path, " ", error_string(problem))
		var size := FileAccess.get_file_as_bytes(path).size()
		total += size
		print("%s %d %.1f KB" % [name, files.size(), size / 1000.0])
	print("all %.2f MB" % (total / 1e6))
	quit()

func peaks_of(stream: AudioStream, cooked: Cooked) -> PackedByteArray:
	var rate := AudioServer.get_mix_rate()
	var playback := stream.instantiate_playback()
	playback.start()
	var frames := playback.mix_audio(1.0, int(stream.get_length() * rate))
	var steps := PackedByteArray()
	var step := int(rate / Cooked.STEPS)
	for from in range(0, frames.size(), step):
		var peak := 0.0
		for i in range(from, mini(from + step, frames.size())):
			peak = maxf(peak, maxf(absf(frames[i].x), absf(frames[i].y)))
			if absf(frames[i].x - frames[i].y) > 0.001: cooked.is_wide = true
		steps.append(clampi(roundi((1.0 - linear_to_db(maxf(peak, 1e-6)) / Cooked.QUIETEST) * 255.0), 0, 255))
	return steps
