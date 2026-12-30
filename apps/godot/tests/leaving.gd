extends "res://tests/checks.gd"
# What's left when the game goes, whatever it was in the middle of: nothing, and without a word about it

func run() -> void:
	await _after_the_sounds()

# The first one in the tree goes first, which is what plays the sounds
func _after_the_sounds() -> void:
	var log := SoundLog.new()
	root.add_child(log)
	await process_frame
	var sounds := Sounds.the()
	is_equal(sounds.played.get_connections().size(), 1, "it writes down what's played")
	sounds.free()
	log.free()
	is_true(not is_instance_valid(Sounds._the), "nothing plays sounds again once that's gone")
	# The other way around, nobody writes them down
	log = SoundLog.new()
	root.add_child(log)
	await process_frame
	log.free()
	is_equal(Sounds.the().played.get_connections().size(), 0, "nor does anything write them down after the log has gone")
	Sounds.the().free()
