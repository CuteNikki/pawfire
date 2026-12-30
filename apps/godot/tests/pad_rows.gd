extends "res://tests/checks.gd"
# What no button of a controller is left for is in the menu

func run() -> void:
	Ui.is_calm = true
	var game := UiExample.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	var ui := GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	UiState.the.change({ &"has_pad": false })
	ui.show_page(&"list")
	await _settle()
	is_equal([_row(ui, "Chat"), _row(ui, "Photo mode")], [null, null], "keys have both")
	ui.set_device(&"pad")
	UiState.the.change({ &"has_pad": true })
	await _settle()
	is_true(_row(ui, "Chat") and _row(ui, "Photo mode"), "both are there with a controller")
	_row(ui, "Chat").pressed.emit()
	await _settle()
	is_equal([ui.chat.is_open, ui.menu.page], [true, &""], "writes to everyone")
	ui.chat.close()
	ui.show_page(&"list")
	await _settle()
	_row(ui, "Photo mode").pressed.emit()
	await _settle()
	is_equal([UiState.the.is_photo, ui.menu.page, ui.layer()], [true, &"", null], "hides everything, the menu as well")
	for is_down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_START
		event.pressed = is_down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _settle()
	is_true(not UiState.the.is_photo, "and opening the menu brings it back")
	UiState.the.change({ &"phase": &"menu" })
	await _settle()
	is_equal(_row(ui, "Photo mode"), null, "there's nothing to take a picture of before the game")
	ui.queue_free()
	await process_frame

func _row(ui: GameUi, called: String) -> UiButton:
	for one: UiButton in ui.find_children("*", "UiButton", true, false): if one.accessibility_name == called and one.is_visible_in_tree(): return one
	return null

func _settle() -> void: for i in 5: await process_frame
