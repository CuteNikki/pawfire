extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/soundscape.gd: that all sounds hear from the session, the settings and
# the interface

var heard: Array[StringName] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, _volume: float, _pitch: float, _place: Variant) -> void: heard.append(name))
	await process_frame
	await process_frame
	var session := Session.new(Storage.new("user://test-soundscape"))
	root.add_child(session)
	var soundscape := Soundscape.new(session)
	root.add_child(soundscape)
	for name in [&"message", &"partyMessage", &"whisper", &"sent", &"joined", &"left", &"asked", &"friendly", &"wrong"]: session.sound_wanted.emit(name, 1.1)
	is_equal(heard, [&"message", &"party_message", &"whisper", &"sent", &"joined", &"left", &"asked", &"friendly", &"wrong"], "messages")
	heard.clear()
	await create_timer(0.1).timeout
	session.you = "ada"
	session.play_sound_of({ type = "offer", id = "ben", to = "cleo" })
	is_equal(heard, [], "what someone offers to others")
	session.play_sound_of({ type = "offer", id = "ben", to = "ada" })
	is_equal(heard, [&"whisper"], "what someone offers to the player")
	Settings.change({ &"menu_volume": 40, &"hears_until": 30, &"silenced": [&"rain"] })
	await process_frame
	is_equal([Sounds.the().settings.menu_volume, soundscape.voice._settings.hears_until, Sounds.the().is_silenced(&"rain")], [40, 30, true], "settings")
	Settings.change({ &"menu_volume": 100, &"hears_until": 20, &"silenced": [] })
	await interface()
	soundscape.free()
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
	await after.call([&"tick"])
	for i in 2:
		await create_timer(0.03).timeout
		InterfaceSounds.play(&"tick")
	is_equal(heard, [&"tick"], "the mouse crosses a whole menu in a moment")
