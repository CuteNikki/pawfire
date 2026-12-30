extends "res://tests/checks.gd"
# A page that's open while a phone is turned, or a window gets another size, looks like one that's opened after that

const PAGES: Array[StringName] = [&"list", &"catches", &"map", &"camps", &"friends", &"party", &"camp", &"new-camp", &"own-camp", &"moderation", &"settings", &"character", &"account"]
const QUESTIONS := ["block", "report", "camp-moderator", "game-moderator"]
const WIDE := Vector2i(1280, 720)
const NARROW := Vector2i(320, 568)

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
		root.size = sizes[1]
		await _settle()
		turned[sizes[1]] = _places()
		await _end()
	for wide: Vector2i in opened:
		var wanted: Array = opened[wide]
		var got: Array = turned[wide]
		var other := range(mini(got.size(), wanted.size())).filter(func(i: int) -> bool: return got[i] != wanted[i])
		is_true(wanted.size() > 0 and got.size() == wanted.size() and not other, "%s: %d wide is as if it was opened there: %s" % [what, wide.x, [got[other[0]], wanted[other[0]]] if other else [got.size(), wanted.size()]])

# Beside each other, the buttons above the one to join with only have an icon
func _newcomer() -> void:
	const FLAT := Vector2i(844, 390)
	const HIGH := Vector2i(390, 844)
	var words := []
	for sizes: Array in [[HIGH], [FLAT, HIGH]]:
		await _begin(sizes[0])
		game.fill("menu", "new")
		UiState.the.change({ &"phase": &"menu", &"my_name": "" })
		ui.menu.join({ name = "" })
		await _settle()
		for size: Vector2i in sizes:
			root.size = size
			await _settle()
		words.append(_places() + _said())
		await _end()
	is_true(words[0].any(func(one: String) -> bool: return one.begins_with("Presets")), "a newcomer picks a character first")
	is_equal(words[1].filter(func(one: String) -> bool: return one not in words[0]), [], "and turning the phone meanwhile leaves its buttons as they are")

# What buttons say themselves
func _said() -> Array: return ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree()).map(func(one: UiButton) -> String: return "%s: %s" % [one.accessibility_name, one.text])

# Where all the words are, and what's to type into, which may be a number that's new each time
func _places() -> Array:
	var there: Array[Node] = []
	for part: Node in [ui.menu, ui.asking, UiPopover.opened]: if part: there.append_array(part.find_children("*", "Control", true, false))
	return there.filter(func(one: Control) -> bool: return (one is Label or one is LineEdit) and one.is_visible_in_tree()).map(func(one: Control) -> String: return "%s at %s, %s" % [one.text.left(20) if one is Label else "a field", one.global_position.round(), one.size.round()])

func _settle() -> void: for i in 6: await process_frame
