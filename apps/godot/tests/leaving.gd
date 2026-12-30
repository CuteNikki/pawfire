extends "res://tests/checks.gd"
# What's left when the game goes, whatever it was in the middle of: nothing, and without a word about it

# How many frames into it, in which the island is made, and how many more until that would be done
const ON_THE_WAY: Array[int] = [2, 10, 20]
const DONE := 100

func run() -> void:
	await _after_the_sounds()
	await _on_the_way()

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

# To another island, which another thread still makes then, and tells how far it is
func _on_the_way() -> void:
	for frames in ON_THE_WAY:
		var session := Session.new(Storage.new("user://test-leaving"), "http://127.0.0.1:1")
		root.add_child(session)
		var world := World.new(session)
		root.add_child(world)
		var far: Array[float] = [0.0]
		world.traveled.connect(func(progress: float) -> void: far[0] = progress)
		# One that's in no file
		world.travel("small", 1000 + frames)
		for i in frames: await process_frame
		is_true(world.scene == null and far[0] < 1.0, "after %d frames, it's still on the way" % frames)
		var before := errors.count
		world.free()
		session.free()
		for i in DONE: await process_frame
		is_equal(errors.count, before, "and nothing is told to a world that's gone")
