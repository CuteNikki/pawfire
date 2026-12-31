extends "res://tests/checks.gd"
# Whoever has no name yet and wants to a camp can type it at once, and the button that can't join yet says what's missing

class Someone extends UiExample:
	var joined := 0
	func join(_target := {}) -> void: joined += 1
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
	for device: StringName in [&"keys", &"pad", &"touch"]: await _sends(device)
	await _types_on()
	await _goes_back()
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
		await _press(KEY_M)
		is_equal(field.text, "m", "what's typed goes in")
		field.text = ""
		await _press(KEY_ENTER)
		await _press(KEY_M)
		is_equal(field.text, "m", "also after Enter without a name")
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

# Enter joins at once, but on a phone that's how its keyboard is closed, and nobody has picked an animal before that
func _sends(device: StringName) -> void:
	ui.set_device(device)
	UiState.the.change({ &"my_name": "" })
	ui.menu.show_page(&"")
	await _settle()
	ui.menu.join(Camps.EVERYONES_CAMP)
	await _settle()
	var field := _field()
	field.grab_focus()
	field.edit()
	field.text = "Juniper"
	field.text_changed.emit("Juniper")
	await _settle()
	var game := Ui.game as Someone
	game.joined = 0
	field.text_submitted.emit("Juniper")
	await _settle()
	is_equal([game.joined, UiState.the.my_name], [0 if device == &"touch" else 1, "Juniper"], "%s: what Enter does after a name" % device)
	if device != &"touch": return
	is_true(field.is_visible_in_tree(), "touch: the page with the animals is still there")
	(ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and one.accessibility_name.begins_with("Join "))[0] as UiButton).pressed.emit()
	is_equal(game.joined, 1, "touch: the button joins")

# There's no camp with that code, so they want to change it
func _types_on() -> void:
	ui.set_device(&"keys")
	ui.show_page(&"camps")
	await _settle()
	var field: UiField = ui.menu.find_children("*", "UiField", true, false).filter(func(one: UiField) -> bool: return one.is_visible_in_tree())[0]
	field.grab_focus()
	field.edit()
	for key: Key in [KEY_A, KEY_ENTER, KEY_B]: await _press(key)
	is_equal([field.text, ui.menu.page], ["ab", &"camps"], "after Enter with a wrong code, what's typed goes in")
	# Steam's keyboard would stay in front of the page
	ui.set_device(&"pad")
	await _press(KEY_ENTER)
	is_equal([field.has_focus(), field.is_editing()], [true, false], "with a controller, Enter is the end of it")

# Whoever wants to play and changes their mind is where they were
func _goes_back() -> void:
	ui.set_device(&"keys")
	UiState.the.change({ &"my_name": "" })
	for way: Array in [[ui.menu.join.bind(Camps.EVERYONES_CAMP), "Play now"], [ui.show_page.bind(&"character"), "Character"]]:
		ui.show_page(&"")
		await _settle()
		way[0].call()
		await _settle()
		await _press(KEY_ESCAPE)
		is_equal([ui.menu.page, root.gui_get_focus_owner().accessibility_name], [&"", way[1]], "back at " + way[1])

func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	key.unicode = code + 32 if Keys.is_letter(code) else 0
	root.push_input(key)
	await _settle()

func _settle() -> void: for i in 6: await process_frame
func _field() -> UiField: return ui.menu.find_children("*", "UiField", true, false).filter(func(one: UiField) -> bool: return one.accessibility_name == "Name" and one.is_visible_in_tree()).pop_back()
func _button(words: String) -> UiButton: return ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == words and one.is_visible_in_tree()).pop_back()
