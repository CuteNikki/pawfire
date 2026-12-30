extends "res://tests/checks.gd"
# A page that's open while a phone is turned, or a window gets another size, looks like one that's opened after that

const PAGES: Array[StringName] = [&"list", &"catches", &"map", &"camps", &"friends", &"party", &"camp", &"new-camp", &"own-camp", &"moderation", &"settings", &"character", &"account"]
const QUESTIONS := ["block", "report", "camp-moderator", "game-moderator"]
const WIDE := Vector2i(1280, 720)
const NARROW := Vector2i(320, 568)
# The same phone
const UPRIGHT := Vector2i(390, 844)
const ON_ITS_SIDE := Vector2i(844, 390)

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	root.min_size = Vector2i(200, 200)
	for page in PAGES:
		var tabs := await _tabs(page)
		for tab: String in tabs if tabs else [""]: await _both("%s %s" % [page, tab], _open.bind(page, tab))
	for about: String in QUESTIONS: await _both("asks " + about, func() -> void: UiState.the.change({ &"asking": { about = about, id = "p2", name = "Biscuit", look = UiExample.fox, camp = "Quiet corner", since = null } }))
	await _newcomer()
	for page: StringName in [&"", &"camps", &"character"]: await _both("before joining, " + page, _open_at_home.bind(page))
	await _typing()
	await _both("players", func() -> void: ui.hud.act(&"players", true))

func _begin(wide: Vector2i) -> void:
	game.fill("signed-in", "playing")
	UiState.the.change({ &"players": UiState.the.players.merged({ UiState.the.you: UiState.the.players[UiState.the.you].merged({ isOwner = true }, true) }, true) })
	root.size = wide
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"touch")
	ui.hud._follow_camp()
	await _settle()

func _end() -> void:
	UiState.the.change({ &"asking": {} })
	ui.queue_free()
	await process_frame

func _tabs(page: StringName) -> Array:
	await _begin(WIDE)
	ui.show_page(page)
	await _settle()
	var tabs := ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return String(one.theme_type_variation).begins_with("Tab") and one.is_visible_in_tree()).map(func(one: UiButton) -> String: return one.text)
	await _end()
	return tabs

func _open(page: StringName, tab: String) -> void:
	ui.show_page(page)
	await _settle()
	for one: UiButton in ui.menu.find_children("*", "UiButton", true, false):
		if one.is_visible_in_tree() and one.text and one.text in [tab, Tabs.SHORTER.get(tab, tab)] and String(one.theme_type_variation).begins_with("Tab"):
			one.pressed.emit()
			return

func _both(what: String, open: Callable) -> void:
	# As it was opened with each size, and then with the other one
	var opened := {}
	var turned := {}
	for sizes: Array in [[WIDE, NARROW], [NARROW, WIDE]]:
		await _begin(sizes[0])
		await open.call()
		await _settle()
		opened[sizes[0]] = _places()
		await _turn(what, sizes[1])
		turned[sizes[1]] = _places()
		await _end()
	await _begin(UPRIGHT)
	await open.call()
	await _settle()
	await _turn(what, ON_ITS_SIDE)
	await _turn(what, UPRIGHT)
	await _end()
	for wide: Vector2i in opened:
		var wanted: Array = opened[wide]
		var got: Array = turned[wide]
		var other := range(mini(got.size(), wanted.size())).filter(func(i: int) -> bool: return got[i] != wanted[i])
		is_true(wanted.size() > 0 and got.size() == wanted.size() and not other, "%s: %d wide is as if it was opened there: %s" % [what, wide.x, [got[other[0]], wanted[other[0]]] if other else [got.size(), wanted.size()]])

# Whoever is at something with a controller or types into it stays there, so all of that has to be the same as before
func _turn(what: String, next: Vector2i) -> void:
	var before := _within(func(one: Control) -> bool: return one.focus_mode == Control.FOCUS_ALL)
	var names := before.map(func(one: Control) -> String: return one.accessibility_name if one.accessibility_name else one.name)
	root.size = next
	await _settle()
	var lost := range(before.size()).filter(func(i: int) -> bool: return not is_instance_valid(before[i]) or not before[i].is_visible_in_tree())
	is_true(not lost, "%s: at %d wide, all there is to pick is still the same: lost %d of %d: %s" % [what, next.x, lost.size(), before.size(), lost.map(func(i: int) -> String: return names[i])])

func _open_at_home(page: StringName) -> void:
	UiState.the.change({ &"phase": &"menu" })
	if page: ui.show_page(page)

# Half of a name isn't one yet
func _typing() -> void:
	await _begin(UPRIGHT)
	await _open(&"camp", "Camp")
	await _settle()
	var had: String = UiState.the.about().name
	var field: SettledField = _within(func(one: Control) -> bool: return one is SettledField)[0]
	field.edit()
	field.text = "Mossy Ho"
	field.caret_column = 5
	field.text_changed.emit(field.text)
	for next: Vector2i in [ON_ITS_SIDE, UPRIGHT]:
		root.size = next
		await _settle()
		is_true(is_instance_valid(field) and field.has_focus() and field.is_editing(), "turned to %d wide, whoever types can go on" % next.x)
		if not is_instance_valid(field): break
		is_equal([field.text, field.caret_column, UiState.the.about().name], ["Mossy Ho", 5, had], "where they were, and nobody else sees it yet")
	await _end()
	# Further down than there's room for on its side
	await _begin(UPRIGHT)
	await _open(&"camp", "Island")
	await _settle()
	var number: SettledField = _within(func(one: Control) -> bool: return one is SettledField)[0]
	var around: Node = number
	while not around is UiScroll: around = around.get_parent()
	number.edit()
	for next: Vector2i in [ON_ITS_SIDE, UPRIGHT]:
		root.size = next
		await _settle()
		is_true((around as UiScroll).get_global_rect().encloses(number.get_global_rect()), "at %d wide, they see what they type" % next.x)
	await _end()
	# In the chat as well
	await _begin(UPRIGHT)
	ui.hud.act(&"chat", true)
	await _settle()
	var writes: LineEdit = root.gui_get_focus_owner() as LineEdit
	is_true(writes != null, "the chat is open to write")
	for next: Vector2i in [ON_ITS_SIDE, UPRIGHT]:
		root.size = next
		await _settle()
		is_true(is_instance_valid(writes) and writes.has_focus() and writes.is_editing(), "and stays that way at %d wide" % next.x)
	await _end()

# Beside each other, the buttons above the one to join with only have an icon
func _newcomer() -> void:
	var words := []
	for sizes: Array in [[UPRIGHT], [ON_ITS_SIDE, UPRIGHT]]:
		await _begin(sizes[0])
		game.fill("menu", "new")
		UiState.the.change({ &"phase": &"menu", &"my_name": "" })
		ui.menu.join({ name = "" })
		await _settle()
		for size: Vector2i in sizes: await _turn("introducing", size)
		words.append(_places() + _said())
		await _end()
	is_true(words[0].any(func(one: String) -> bool: return one.begins_with("Presets")), "a newcomer picks a character first")
	is_equal(words[1].filter(func(one: String) -> bool: return one not in words[0]), [], "and turning the phone meanwhile leaves its buttons as they are")

# What buttons say themselves
func _said() -> Array: return ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree()).map(func(one: UiButton) -> String: return "%s: %s" % [one.accessibility_name, one.text])

# Where all the words are, and what's to type into, which may be a number that's new each time
func _places() -> Array:
	return _within(func(one: Control) -> bool: return one is Label or one is LineEdit).map(func(one: Control) -> String: return "%s at %s, %s" % [one.text.left(20) if one is Label else "a field", one.global_position.round(), one.size.round()])

func _within(is_wanted: Callable) -> Array[Control]:
	var there: Array[Control] = []
	for part: Node in [ui.menu, ui.asking, UiPopover.opened]:
		if part: there.assign(there + part.find_children("*", "Control", true, false).filter(func(one: Control) -> bool: return one.is_visible_in_tree() and is_wanted.call(one)))
	return there

func _settle() -> void: for i in 6: await process_frame
