extends "res://tests/checks.gd"
# What someone changes about a camp, one thing right after the other: none of it takes back another

# Answers like a server does, a moment later
class Far extends UiExample:
	var sent: Array[Dictionary] = []
	var own: Array[Dictionary] = []
	var refused := ""
	func change_details(details: Dictionary) -> void: sent.append(details.duplicate(true))
	func change_own_camp(details: Dictionary, _events: Array) -> bool:
		own.append(details.duplicate(true))
		UiState.the.change({ &"bad_name": "" })
		await Engine.get_main_loop().create_timer(0.1).timeout
		if refused and details.get("name") == refused: UiState.the.change({ &"bad_name": refused })
		return UiState.the.bad_name == ""
	func answer() -> void: news(sent.back())
	# As it comes from a server, where every number has a point
	func news(details: Dictionary) -> void: super.change_details(JSON.parse_string(JSON.stringify(details)))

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
	await _together()
	await _own()
	await _recode()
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
	is_equal(CampDetails.only(last).size(), last.size() - 1, "with everything else about the camp")
	is_equal(last.changed, ["accountsOnly"], "and with what of it was changed")
	is_equal(_field("Name").text, "Mossy Hollow", "and shown")
	game.answer()
	await _settle()
	is_equal([UiState.the.about().name, _field("Name").text], ["Mossy Hollow", "Mossy Hollow"], "once it has as well")
	# The server doesn't want it
	_press("Voice chat")
	await _settle()
	await create_timer(CampPage.ANSWERED + 0.1).timeout
	_press("Only players with an account")
	is_equal([game.sent.back().voice, game.sent.back().name], [not had, "Mossy Hollow"], "what it never took isn't sent again")

# Two who may change the same camp
func _together() -> void:
	ui.show_page(&"camp")
	await _settle()
	game.answer()
	await _settle()
	var had: bool = UiState.the.about().voice
	_press("Voice chat")
	game.answer()
	await _settle()
	game.news({ voice = had })
	await _settle()
	is_equal(_hears(), had, "what somebody else changes back is seen")
	_press("Only players with an account")
	is_equal(game.sent.back().voice, had, "and stays, whatever is changed next")
	# Back and forth before the first of it is known
	game.answer()
	await _settle()
	var before := game.sent.size()
	_press("Voice chat")
	await _settle()
	_press("Voice chat")
	await _settle()
	game.news(game.sent[before])
	await _settle()
	_press("Only players with an account")
	is_equal(game.sent.back().voice, had, "the last one counts, also while only the first one is known")
	game.answer()
	await _settle()
	await _quick()

# Three times in a row, before the first of it is known
func _quick() -> void:
	var had := _hears()
	var before := game.sent.size()
	for i in 3:
		_press("Voice chat")
		await _settle()
	var seen := [_hears()]
	for i in 3:
		game.news(game.sent[before + i])
		await _settle()
		seen.append(_hears())
	is_equal(seen, [not had, not had, not had, not had], "pressed quickly, it stays as it was left while the answers come in")
	game.news({ voice = had })
	await _settle()
	is_equal(_hears(), had, "and somebody else can change it after that")
	# The server never told about the second one
	before = game.sent.size()
	for i in 3:
		_press("Voice chat")
		await _settle()
	for i: int in [0, 2]:
		game.news(game.sent[before + i])
		await _settle()
	await create_timer(CampPage.ANSWERED + 0.1).timeout
	game.news({ voice = had })
	await _settle()
	is_equal(_hears(), had, "also when the server left one out")
	# The same for a number
	for size: int in [8, 12]:
		_press(str(size))
		await _settle()
	for i: int in [-2, -1]:
		game.news(game.sent[i])
		await _settle()
	game.news({ size = 20 })
	await _settle()
	_press("Voice chat")
	is_equal(int(game.sent.back().size), 20, "what somebody else makes of the size counts at once")
	game.answer()
	await _settle()

func _own() -> void:
	ui.show_page(&"own-camp")
	await _settle()
	_type("Name", "Fern Nook")
	_press("Voice chat")
	await create_timer(0.4).timeout
	is_equal([game.own.size(), game.own.back().name], [2, "Fern Nook"], "the same for one's own from elsewhere")
	game.refused = "Something bad"
	_type("Name", "Something bad")
	_press("Voice chat")
	await create_timer(0.4).timeout
	_type("Name", "Something bad")
	_field("Name").release_focus()
	await create_timer(0.2).timeout
	is_equal([_says(NameCalls.PROBLEM), _says(OwnCamp.PROBLEM)], [true, false], "a name that isn't allowed")
	_press("Voice chat")
	await _settle()
	is_equal([_says(NameCalls.PROBLEM), _says(OwnCamp.PROBLEM)], [false, false], "is over with the next change, and never was about the connection")
	await create_timer(0.4).timeout

# Everyone stays who they are there, and what they have open
func _recode() -> void:
	ui.show_page(&"camp")
	await _settle()
	game.news({ code = "WWXXZZ" })
	await _settle()
	is_equal([ui.menu.page, _says("WWXXZZ")], [&"camp", true], "a new code closes nothing")
	UiState.the.change({ &"you": "p9", &"players": UiState.the.players.merged({ p9 = UiState.the.players.p1 }) })
	game.news({ code = "BCDFGH" })
	await _settle()
	is_equal(ui.menu.page, &"", "another camp does")

func _says(text: String) -> bool:
	return ui.menu.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.replace(EvenLines.UNBROKEN, " ") == text and label.is_visible_in_tree())

# What the switch says
func _hears() -> bool:
	return ui.menu.find_children("*", "UiButton", true, false).any(func(one: UiButton) -> bool: return one.accessibility_name == "Voice chat" and one.is_visible_in_tree() and one.clicks == &"switch_off")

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
