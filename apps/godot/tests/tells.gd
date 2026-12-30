extends "res://tests/checks.gd"
# What the game tells someone to do is there under that name, and doesn't go wrong when they do it

func run() -> void:
	Ui.is_calm = true
	var game := UiExample.new()
	Ui.game = game
	game.fill("guest", "playing")
	var ui := GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	root.add_child(AboveWorld.new())
	await process_frame
	AboveWorld.offer_slot.visible = true
	for kind: StringName in [&"reel", &"hooked", &"cast"]:
		UiState.the.change({ &"offer": { kind = kind } })
		await _settle()
		var words: Array = ui.find_children("*", "OfferButton", true, false)[0].find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)
		is_equal(words, { &"reel": ["Wait for a bite"], &"hooked": ["F", "Reel in!"], &"cast": ["F", "Fish here"] }[kind], "with a key only once that's right")
	UiState.the.change({ &"offer": {} })
	UiState.the.change({ &"channels": UiState.the.channels.merged({ &"nearby": { &"is_connected": true, &"is_on": false, &"listens_only": true } }, true) })
	ui.show_page(&"settings")
	await _settle()
	for one: UiButton in ui.find_children("*", "UiButton", true, false): if one.text == "Audio" or one.accessibility_name == "Audio": one.pressed.emit()
	await _settle()
	var about: Array = ui.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text).filter(func(text: String) -> bool: return "Guests can only listen" in text)
	is_true(about.size() == 1 and "Sign in from the menu" in about[0].replace("\u00a0", " "), "guests read where that is: %s" % [about])
	ui.queue_free()
	await process_frame

func _settle() -> void: for i in 5: await process_frame
