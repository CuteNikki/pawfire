extends "res://tests/checks.gd"
# What someone changes about a camp, one thing right after the other: none of it takes back another

# Answers like a server does, a moment later
class Far extends UiExample:
	var sent: Array[Dictionary] = []
	var own: Array[Dictionary] = []
	func change_details(details: Dictionary) -> void: sent.append(details.duplicate(true))
	func change_own_camp(details: Dictionary, _events: Array) -> bool:
		own.append(details.duplicate(true))
		await Engine.get_main_loop().create_timer(0.1).timeout
		return true
	func answer() -> void: super.change_details(sent.back())

var ui: GameUi
var game := Far.new()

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
	await _here()
	await _own()
	ui.queue_free()
	await process_frame

func _here() -> void:
	ui.show_page(&"camp")
	await _settle()
	var had: bool = UiState.the.about().voice
	_type("Name", "Mossy Hollow")
	_press("Voice chat")
	_press("Only players with an account")
	await _settle()
	var last: Dictionary = game.sent.back()
	is_equal([last.name, last.voice], ["Mossy Hollow", not had], "all of it is sent, before the server has answered")
	is_equal(last.keys().size(), CampDetails.only(UiState.the.about()).size(), "with everything else about the camp")
	is_equal(_field("Name").text, "Mossy Hollow", "and shown")
	game.answer()
	await _settle()
	is_equal([UiState.the.about().name, _field("Name").text], ["Mossy Hollow", "Mossy Hollow"], "once it has as well")
	# The server doesn't want it
	_press("Voice chat")
	await _settle()
	ui.menu.find_children("*", "CampPage", true, false)[0]._answered.timeout.emit()
	await _settle()
	_press("Only players with an account")
	is_equal([game.sent.back().voice, game.sent.back().name], [not had, "Mossy Hollow"], "what it never took isn't sent again")

func _own() -> void:
	ui.show_page(&"own-camp")
	await _settle()
	_type("Name", "Fern Nook")
	_press("Voice chat")
	await create_timer(0.4).timeout
	is_equal([game.own.size(), game.own.back().name], [2, "Fern Nook"], "the same for one's own from elsewhere")

func _field(called: String) -> SettledField:
	for one: SettledField in ui.menu.find_children("*", "SettledField", true, false): if one.accessibility_name == called and one.is_visible_in_tree(): return one
	return null

func _type(called: String, text: String) -> void:
	var field := _field(called)
	field.grab_focus()
	field.text = text
	field.text_changed.emit(text)

# As a click does, which takes the keys first
func _press(called: String) -> void:
	for one: UiButton in ui.menu.find_children("*", "UiButton", true, false):
		if one.accessibility_name != called or not one.is_visible_in_tree(): continue
		one.grab_focus()
		one.pressed.emit()
		return

func _settle() -> void: for i in 4: await process_frame
