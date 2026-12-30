extends "res://tests/checks.gd"
# Whoever has no name yet and wants to a camp can type it at once, and the button that can't join yet says what's missing

class Someone extends UiExample:
	func change_name(name: String) -> void: UiState.the.change({ &"my_name": name })

var ui: GameUi

func run() -> void:
	var game := Someone.new()
	Ui.game = game
	game.fill("guest", "menu")
	UiState.the.change({ &"my_name": "", &"phase": &"menu", &"target": Camps.EVERYONES_CAMP })
	ui = GameUi.new()
	root.add_child(ui)
	for device: StringName in [&"keys", &"touch"]: await _asks(device)
	ui.queue_free()

func _asks(device: StringName) -> void:
	ui.set_device(device)
	UiState.the.change({ &"my_name": "" })
	ui.menu.show_page(&"")
	await _settle()
	ui.menu.join(Camps.EVERYONES_CAMP)
	await _settle()
	var field := _field()
	is_true(field != null, "%s: there's a field for the name" % device)
	# The keyboard of a phone would cover the rest
	is_equal(field.has_focus(), device == &"keys", "%s: ready to type at once" % device)
	if device == &"keys":
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_M
		key.unicode = "m".unicode_at(0)
		root.push_input(key)
		await _settle()
		is_equal(field.text, "m", "what's typed goes in")
		field.text = ""
		field.text_changed.emit("")
		await _settle()
	field.release_focus()
	var button := _button("Enter a name to join")
	is_true(button != null and not button.disabled, "%s: the button says what's missing" % device)
	if not button: return
	# Or an iPhone doesn't open its keyboard
	is_true(button.is_in_group(&"fields"), "%s: phones know that it leads to a field" % device)
	button.pressed.emit()
	is_true(field.has_focus() and field.is_editing(), "%s: it goes to the field" % device)
	field.text = "Mochi"
	field.text_changed.emit("Mochi")
	await _settle()
	is_true(_button("Enter a name to join") == null, "%s: with a name it joins" % device)
	field.release_focus()

func _settle() -> void: for i in 6: await process_frame
func _field() -> UiField: return ui.menu.find_children("*", "UiField", true, false).filter(func(one: UiField) -> bool: return one.accessibility_name == "Name" and one.is_visible_in_tree()).pop_back()
func _button(words: String) -> UiButton: return ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == words and one.is_visible_in_tree()).pop_back()
