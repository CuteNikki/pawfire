extends Node3D
# What tools/sound/browser.ts runs: plays some sounds, and says when it's time to look at what came out of the browser

func _ready() -> void:
	add_child(Camera3D.new())
	var sounds := Sounds.the()
	Sounds.listen(Vector3.ZERO, 0.0)
	while not sounds._is_awake: await get_tree().process_frame
	while sounds.cooked(&"fire") == null: await get_tree().process_frame
	print("NOTE the later ones are there after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	while sounds._waiting or sounds._unpacking: await get_tree().process_frame
	print("NOTE all short ones are unpacked after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	for name: StringName in [&"thunder", &"strike", &"fire", &"wind", &"surf", &"bird"]:
		var from := Time.get_ticks_usec()
		AudioServer.register_stream_as_sample(sounds.cooked(name).variants[0])
		print("NOTE unpacking %s of %.0f s takes %.1f ms" % [name, sounds.cooked(name).variants[0].get_length(), (Time.get_ticks_usec() - from) / 1000.0])
	await hear("nothing", func() -> void: pass)
	await hear("click", func() -> void: Sounds.play(&"click"))
	await hear("right", func() -> void: Sounds.play_at(&"landing", Vector3(5, 0, 0), 13.0))
	await hear("left", func() -> void: Sounds.play_at(&"landing", Vector3(-5, 0, 0), 13.0))
	await hear("ahead", func() -> void: Sounds.play_at(&"landing", Vector3(0, 0, -5), 13.0))
	Sounds.change({ &"world_volume": 50 })
	await hear("ahead at half", func() -> void: Sounds.play_at(&"landing", Vector3(0, 0, -5), 13.0))
	Sounds.change({ &"world_volume": 100 })
	await hear("strike", func() -> void: Sounds.play_from(&"strike", Vector3(0, 0, -5)))
	await get_tree().create_timer(10.0).timeout
	var fire := Sounds.loop(&"fire", true)
	fire.set_volume(1.0, Vector3(-5, 0, 0))
	await hear("fire on the left", func() -> void: pass)
	fire.set_volume(0.0)
	await get_tree().create_timer(4.0).timeout
	await hear("no fire", func() -> void: pass)
	var frames := Engine.get_process_frames()
	var from := Time.get_ticks_msec()
	for i in 40: Sounds.play_at(SoundRecipes.ALL.keys()[17 + i], Vector3(3, 0, 0), 20.0)
	await hear("40 at once", func() -> void: pass)
	print("NOTE %.0f frames a second with 40" % ((Engine.get_process_frames() - frames) * 1000.0 / (Time.get_ticks_msec() - from)))
	print("DONE")

func hear(what: String, run: Callable) -> void:
	await get_tree().create_timer(0.9).timeout
	run.call()
	await get_tree().create_timer(0.5).timeout
	print("HEAR ", what)
	await get_tree().create_timer(0.2).timeout
