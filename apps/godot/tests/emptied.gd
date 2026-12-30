extends "res://tests/checks.gd"
# Fields that can't be empty say what counts again once somebody has emptied them and gone on

var ui: GameUi

func run() -> void:
	Ui.is_calm = true
	var game := UiExample.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	UiState.the.change({ &"players": UiState.the.players.merged({ UiState.the.you: UiState.the.players[UiState.the.you].merged({ isOwner = true }, true) }, true) })
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	await _emptied(&"camp")
	await _emptied(&"new-camp")
	await _seed()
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

func _field(called: String) -> SettledField:
	for one: SettledField in ui.menu.find_children("*", "SettledField", true, false): if one.accessibility_name == called and one.is_visible_in_tree(): return one
	return null

func _settle() -> void: for i in 4: await process_frame
