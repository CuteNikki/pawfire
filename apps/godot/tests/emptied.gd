extends "res://tests/checks.gd"
# Fields that can't be empty say what counts again once somebody has emptied them and gone on

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	game.fill("signed-in", "playing")
	UiState.the.change({ &"players": UiState.the.players.merged({ UiState.the.you: UiState.the.players[UiState.the.you].merged({ isOwner = true }, true) }, true) })
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	# It arrived there before
	ui.hud._follow_camp()
	await _emptied(&"camp")
	await _emptied(&"new-camp")
	await _spaces()
	await _seed()
	await _character()
	ui.queue_free()
	await process_frame

func _emptied(page: StringName) -> void:
	ui.show_page(page)
	await _settle()
	var field := _field("Name")
	var before := field.text
	is_true(before != "", "%s: it's called %s" % [page, before])
	for typed: String in ["", "   "]:
		field.grab_focus()
		field.text = typed
		field.text_changed.emit(typed)
		await create_timer(field.after + 0.1).timeout
		is_equal(field.text, typed, "%s: nothing changes under someone's fingers" % page)
		field.release_focus()
		await _settle()
		is_equal(field.text, before, "%s: without a name, it's still called the same" % page)

func _seed() -> void:
	ui.show_page(&"new-camp")
	await _settle()
	for one: UiButton in ui.menu.find_children("*", "UiButton", true, false): if one.text == "Island": one.pressed.emit()
	await _settle()
	var field := _field("Seed")
	var before := field.text
	field.grab_focus()
	field.text = ""
	field.text_changed.emit("")
	field.release_focus()
	await _settle()
	is_equal(field.text, before, "nor is an island without its number")
	# Someone who types slowly
	field.grab_focus()
	_type(field, "007")
	await create_timer(field.after + 0.1).timeout
	is_equal([field.text, field.caret_column], ["007", 3], "a number isn't written another way while they type")
	field.release_focus()
	await _settle()
	is_equal(field.text, "7", "but after that")

# A pause after the first of two words
func _spaces() -> void:
	for page: StringName in [&"camp", &"new-camp"]:
		ui.show_page(page)
		await _settle()
		var field := _field("Name")
		field.grab_focus()
		_type(field, "Old ")
		await create_timer(field.after + 0.1).timeout
		is_equal([field.text, field.caret_column], ["Old ", 4], "%s: they can go on with the next word" % page)
		if page == &"camp": is_equal(UiState.the.about().name, "Old", "while others see the first one")
		_type(field, "Old Oak ")
		# Somebody else changes something about it, or an older answer comes in
		if page == &"camp":
			game.change_details({ name = "Old" })
			await _settle()
			is_equal([field.text, field.caret_column], ["Old Oak ", 8], "%s: whatever comes in meanwhile" % page)
		field.release_focus()
		await _settle()
		is_equal(field.text, "Old Oak", "%s: it's shown as others see it once they are done" % page)
	# Nobody types there, so it's what others make of it
	ui.show_page(&"camp")
	await _settle()
	_field("Name").grab_focus()
	game.change_details({ name = "Fern Nook" })
	await _settle()
	is_equal(_field("Name").text, "Fern Nook", "somebody else's name for it is seen")

func _character() -> void:
	ui.show_page(&"")
	UiState.the.change({ &"phase": &"menu" })
	ui.show_page(&"character")
	await _settle()
	var field: UiField = ui.menu.find_children("*", "UiField", true, false).filter(func(one: UiField) -> bool: return one.accessibility_name == "Name" and one.is_visible_in_tree())[0]
	field.grab_focus()
	_type(field, "Hazel ")
	# As the account has it
	UiState.the.change({ &"my_name": "Hazel" })
	await _settle()
	is_equal([field.text, field.caret_column], ["Hazel ", 6], "the same for one's own name")
	# The code of a color
	var mixer := ColorMixer.new()
	mixer.props = { &"value": func() -> String: return "#336699", &"on_pick": func(_picked: String) -> void: pass }
	root.add_child(mixer)
	await _settle()
	var code: UiField = mixer.find_children("*", "UiField", true, false)[0]
	code.grab_focus()
	_type(code, "")
	await _settle()
	is_equal(code.text, "", "a color can be taken out to type another one")
	code.release_focus()
	await _settle()
	is_equal(code.text, "#336699", "and is back if they don't")
	mixer.queue_free()

func _type(field: UiField, text: String) -> void:
	field.text = text
	field.caret_column = text.length()
	field.text_changed.emit(text)

func _field(called: String) -> SettledField:
	for one: SettledField in ui.menu.find_children("*", "SettledField", true, false): if one.accessibility_name == called and one.is_visible_in_tree(): return one
	return null

func _settle() -> void: for i in 4: await process_frame
