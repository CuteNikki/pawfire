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
	await _scrolled()
	await _moved()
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

# These are below the list in a large window and at the end of it in a small one. What has the focus there is found by its name again.
const MOVES := ["nikki", "Quit", "Back to the fire", "Leave the camp", "Quit the game"]

# Whoever is at something with a controller or types into it stays there, so all of that has to be the same as before
func _turn(what: String, next: Vector2i) -> void:
	var before := _within(func(one: Control) -> bool: return one.focus_mode == Control.FOCUS_ALL)
	var names := before.map(func(one: Control) -> String: return one.accessibility_name if one.accessibility_name else one.name)
	root.size = next
	await _settle()
	var lost := range(before.size()).filter(func(i: int) -> bool: return not is_instance_valid(before[i]) or not before[i].is_visible_in_tree())
	var there := _within(func(one: Control) -> bool: return one.focus_mode == Control.FOCUS_ALL).map(func(one: Control) -> String: return one.accessibility_name)
	lost = lost.filter(func(i: int) -> bool: return not (names[i] in MOVES and names[i] in there))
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
	var around := _scroll_of(number)
	number.edit()
	for next: Vector2i in [ON_ITS_SIDE, UPRIGHT]:
		root.size = next
		await _settle()
		is_true(around.get_global_rect().encloses(number.get_global_rect()), "at %d wide, they see what they type" % next.x)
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

# Whoever has scrolled on goes on from there, also when they pressed something further up before
func _scrolled() -> void:
	await _begin(WIDE)
	await _open(&"settings", "Graphics")
	await _settle()
	var scroll := _scroll_of(_within(func(one: Control) -> bool: return one.accessibility_name == "Off")[0])
	var pressed: Control = _within(func(one: Control) -> bool: return one is UiButton and scroll.is_ancestor_of(one))[0]
	const DOWN := 600
	for focused: Control in [pressed, null]:
		var what := "with the focus further up" if focused else "without a focus"
		root.size = WIDE
		await _settle()
		if focused: focused.grab_focus()
		else: root.gui_release_focus()
		await _settle()
		scroll.scroll_vertical = DOWN
		await _settle()
		for i in 3:
			root.size -= Vector2i(2, 0)
			await _settle()
		is_equal(scroll.scroll_vertical, DOWN, "a window that's a little smaller is still at the same place, %s" % what)
		root.size = UPRIGHT
		await _settle()
		scroll.scroll_vertical = DOWN
		await _settle()
		var top := _first_in(scroll)
		var at := top.global_position.y - scroll.global_position.y
		root.size = ON_ITS_SIDE
		await _settle()
		is_near(top.global_position.y - scroll.global_position.y, at, "turned, \"%s\" is still at the top, %s" % [top.text, what], 1)
		root.size = UPRIGHT
		await _settle()
		is_near(scroll.scroll_vertical, DOWN, "and back, %s" % what, 1)
	# Someone with a controller, at the lowest there is to see
	var seen := _within(func(one: Control) -> bool: return one is UiButton and scroll.is_ancestor_of(one) and scroll.get_global_rect().encloses(one.get_global_rect()))
	seen.back().grab_focus()
	await _settle()
	for next: Vector2i in [ON_ITS_SIDE, UPRIGHT]:
		root.size = next
		await _settle()
		is_true(scroll.get_global_rect().encloses(seen.back().get_global_rect()), "at %d wide, a controller still is at something they see" % next.x)
	await _end()

func _scroll_of(inner: Node) -> UiScroll:
	while not inner is UiScroll: inner = inner.get_parent()
	return inner

func _first_in(scroll: UiScroll) -> Label:
	for one: Label in _within(func(one: Control) -> bool: return one is Label and scroll.is_ancestor_of(one)): if one.global_position.y >= scroll.global_position.y: return one
	return null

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

# Where all the words are, and what's to type into, which may be a number that's new each time. The clock may go on meanwhile.
var _clock := RegEx.create_from_string("\\d+:\\d+")
# With a controller on something that has another place after that
func _moved() -> void:
	await _begin(WIDE)
	ui.set_device(&"pad")
	ui.show_page(&"list")
	await _settle()
	for next: Vector2i in [NARROW, WIDE]:
		for one in _within(func(one: Control) -> bool: return one.accessibility_name == "Leave the camp"): one.grab_focus()
		await _settle()
		root.size = next
		await _settle()
		var on := root.gui_get_focus_owner()
		is_true(on != null and on.accessibility_name == "Leave the camp" and PadInput.is_in_sight(on), "at %d wide, the focus is still on Leave the camp" % next.x)
	await _end()

func _places() -> Array:
	return _within(func(one: Control) -> bool: return one is Label or one is LineEdit).map(func(one: Control) -> String: return "%s at %s, %s" % [_clock.sub(one.text, "a time").left(20) if one is Label else "a field", one.global_position.round(), one.size.round()])

func _within(is_wanted: Callable) -> Array[Control]:
	var there: Array[Control] = []
	for part: Node in [ui.menu, ui.asking, UiPopover.opened]:
		if part: there.assign(there + part.find_children("*", "Control", true, false).filter(func(one: Control) -> bool: return one.is_visible_in_tree() and is_wanted.call(one)))
	return there

func _settle() -> void: for i in 6: await process_frame
