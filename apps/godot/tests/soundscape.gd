extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/soundscape.gd: that all sounds hear from the session, the settings, the
# sky and the interface

var heard: Array[StringName] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, _volume: float) -> void: heard.append(name))
	await process_frame
	await process_frame
	var session := Session.new(Storage.new("user://test-soundscape"))
	root.add_child(session)
	var soundscape := Soundscape.new(session)
	root.add_child(soundscape)
	for name in [&"message", &"partyMessage", &"whisper", &"sent", &"joined", &"left", &"asked", &"friendly", &"wrong"]: session.sound_wanted.emit(name, 1.1)
	is_equal(heard, [&"message", &"party_message", &"whisper", &"sent", &"joined", &"left", &"asked", &"friendly", &"wrong"], "messages")
	Settings.change({ &"menu_volume": 40, &"hears_until": 30, &"silenced": [&"rain"] })
	await process_frame
	is_equal([Sounds.the().settings.menu_volume, soundscape.voice._settings.hears_until, Sounds.the().is_silenced(&"rain")], [40, 30, true], "settings")
	Settings.change({ &"menu_volume": 100, &"hears_until": 20, &"silenced": [] })
	await interface()
	Here.move_to(&"small", 7)
	var heaven := Heaven.new()
	heaven.season = "halloween"
	heaven.weather_now.rain = 1.0
	heaven.weather_now.wind = 1.0
	heaven.lightning = { ago = 5000.0, turn = 0.0, far = 0.5, shape = 1 }
	soundscape.follow(heaven)
	is_equal([soundscape.ambience.nature, soundscape.ambience.rain, soundscape.ambience.lightning.is_empty()], ["fall", 1.0, false], "the sky")
	var ada := Audible.new()
	soundscape.update(0.1, Vector3(3, 1, 3), 0.0, { "ada": ada })
	is_equal(Sounds.the().ears.position, Vector3(3, 1, 3), "where the player is")
	var from := Time.get_ticks_usec()
	for i in 100: soundscape.update(0.25, Vector3(i / 10.0, 1, 3), 0.0, { "ada": ada })
	print("  looking around on a real island takes %.2f ms, four times a second" % ((Time.get_ticks_usec() - from) / 100000.0))
	is_true(soundscape.ambience._rain._wanted == 1.0, "it rains")
	soundscape.stop()
	is_true(soundscape.ambience._rain._wanted == 0.0, "off the island")
	heaven.free()
	session.free()

func interface() -> void:
	var after := func(names: Array) -> Array[StringName]:
		await create_timer(0.2).timeout
		heard.clear()
		for name: StringName in names: InterfaceSounds.play(name)
		await process_frame
		await process_frame
		return heard
	is_equal(await after.call([&"tick"]), [&"tick"], "the mouse is on a button")
	is_equal(await after.call([&"click"]), [&"click"], "it's clicked")
	is_equal(await after.call([&"click", &"open"]), [&"open"], "a menu opens with it")
	is_equal(await after.call([&"switchOn", &"click"]), [&"switch_on"], "a switch")
	is_equal(await after.call([&"open", &"tick"]), [&"open"], "what comes up under the mouse")
	InterfaceSounds.play(&"tick")
	is_equal(heard, [&"open"], "for a moment")
	heard.clear()
	await after.call([&"click"])
	InterfaceSounds.play(&"close")
	is_equal(heard, [&"click"], "a menu that closes after its click")
