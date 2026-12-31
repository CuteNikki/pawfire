extends "res://tests/checks.gd"
# On the narrowest phones, no page is wider than the screen, buttons next to each other are equally wide, and none of their words are cut
# off or hard to read: on every page, all of its tabs, everything that opens on it, and in every question

const SIZES: Array[Vector2i] = [Vector2i(320, 568), Vector2i(360, 740), Vector2i(390, 844)]
const PAGES: Array[StringName] = [&"list", &"camps", &"new-camp", &"own-camp", &"camp", &"friends", &"party", &"catches", &"character", &"account", &"moderation", &"settings", &"map"]
const QUESTIONS: Array[String] = ["block", "send-out", "keep-out", "camp-moderator", "drop-camp-moderator", "stop-helping", "new-code", "report", "measure", "game-moderator"]
# What opens something more on a page, by what it's called or begins with
const OPENS: Array[String] = ["More about", "Remove friend", "Block", "Add a game moderator", "End party", "Delete", "Open"]

var ui: GameUi
var game := UiExample.new()
var _seen := {}

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	root.min_size = Vector2i(200, 200)
	for size in SIZES:
		root.size = size
		for phase: String in ["menu", "playing"]:
			await _start("signed-in", phase)
			for page in PAGES: await _page(page, "%s, %s: %s" % [size, phase, page])
			if phase == "playing": await _questions("%s" % size)
			await _players("%s" % size)
			ui.free()
		await _start("guest", "menu")
		for page: StringName in [&"account", &"friends", &"party", &"camps"]: await _page(page, "%s, a guest: %s" % [size, page])
		UiState.the.change({ &"signing_in": { state = "waiting", code = "BCDF-GHJK", address = "pawfire.xyz/link" } })
		await _page(&"account", "%s, a guest who signs in" % size)
		UiState.the.change({ &"signing_in": {} })
		ui.free()
		for has: String in ["steam", "discord", "both"]:
			await _start("signed-in", "menu")
			game.use_steam(has, "waiting" if has != "both" else "")
			await _page(&"account", "%s, with %s" % [size, has])
			ui.free()
		game.is_steam = false
		UiState.the.change({ &"takes_steam": false, &"connected": {}, &"connecting": {} })
	is_true(_seen.size() > 25, "%d kinds of buttons next to each other were looked at" % _seen.size())

func _start(account: String, phase: String) -> void:
	game.fill(account, phase)
	UiState.the.change({ &"phase": StringName(phase), &"asking": {}, &"error": "", &"account_role": "developer" if account == "signed-in" else null })
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"touch")
	await _settle()

func _page(page: StringName, what: String) -> void:
	if page == &"camp" and UiState.the.is_in_menu(): return
	ui.show_page(page)
	await _settle()
	_look(ui.menu, what)
	for tabs: Tabs in ui.menu.find_children("*", "Tabs", true, false):
		if not tabs.is_visible_in_tree(): continue
		for i in tabs.names.size():
			(tabs.get_child(i) as UiButton).pressed.emit()
			await _settle()
			_look(ui.menu, "%s, %s" % [what, tabs.names[i]])
			await _open("%s, %s" % [what, tabs.names[i]])
	await _open(what)

# One after the other, as one closes what another opened
func _open(what: String) -> void:
	for words in OPENS:
		var all := ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and not one.disabled and one.accessibility_name.begins_with(words))
		for one: Variant in all.slice(0, 3):
			if not is_instance_valid(one) or not one.is_visible_in_tree(): continue
			one.pressed.emit()
			await _settle()
			_look(ui.menu, "%s, %s" % [what, words])

func _questions(what: String) -> void:
	for about in QUESTIONS:
		UiState.the.change({ &"asking": { about = about, id = "p2", name = "Juniper with a long name", look = UiExample.fox, camp = "Mochi's camp", since = 0, target = { player = "p2" }, measure = "warn" } })
		await _settle()
		_look(ui.asking, "%s, asked: %s" % [what, about])
		UiState.the.change({ &"asking": {} })
	await _settle()

func _players(what: String) -> void:
	if UiState.the.is_in_menu(): return
	ui.menu.close()
	ui.hud.show_players()
	await _settle()
	for i in UiState.the.players.size():
		var all := UiPopover.opened.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and one.accessibility_name.begins_with("More about"))
		if i >= all.size(): break
		all[i].pressed.emit()
		await _settle()
		_look(UiPopover.opened, "%s, the list of players, %d" % [what, i])
	if UiPopover.opened: UiPopover.opened.close()

func _look(on: Control, what: String) -> void:
	var screen := Rect2(Vector2.ZERO, Ui.size)
	for sheet: UiSheet in on.find_children("*", "UiSheet", true, false):
		if not sheet.is_visible_in_tree(): continue
		var panel := (sheet.get_child(0) as Control).get_global_rect()
		is_true(panel.position.x >= sheet.edges.x - 1 and panel.end.x <= screen.end.x - sheet.edges.z + 1, "%s: it's as far from both sides, %s" % [what, panel])
	var rows := {}
	for one: UiButton in on.find_children("*", "UiButton", true, false):
		if not one.is_visible_in_tree() or not one.accessibility_name: continue
		var rect := one.get_global_rect()
		is_true(rect.position.x >= 0 and rect.end.x <= screen.end.x, "%s: %s is on the screen, %s" % [what, one.accessibility_name, rect])
		var words := one.find_children("*", "UiButtonWords", true, false)
		if not words: continue
		is_equal(words[0]._label.get_theme_color(&"font_color"), one.get_theme_color(&"font_color"), "%s: %s can be read on it" % [what, one.accessibility_name])
		var inside: Vector2 = words[0].get_combined_minimum_size()
		if not words[0].is_cut: is_true(rect.size.x >= inside.x, "%s: all of %s is on it, %s of %s" % [what, one.accessibility_name, rect.size.x, inside.x])
		if one.size_flags_horizontal != Control.SIZE_EXPAND_FILL: continue
		var row := "%s %d" % [one.get_parent().get_instance_id(), roundi(rect.position.y)]
		if row not in rows: rows[row] = []
		rows[row].append(one)
	for row: Array in rows.values():
		if row.size() < 2: continue
		var names := row.map(func(one: UiButton) -> String: return one.accessibility_name)
		var wide := row.map(func(one: UiButton) -> float: return one.size.x)
		_seen[names] = true
		is_true(wide.max() - wide.min() <= 1, "%s: %s are equally wide, %s" % [what, names, wide])

func _settle() -> void: for i in 5: await process_frame
