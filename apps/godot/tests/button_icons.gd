extends "res://tests/checks.gd"
# Whether every button with words has an icon as well, which it's found by quicker than by reading, and whether both fit into it, also on
# the narrowest phones. Opens everything there is.

const SIZES: Array[Vector2i] = [Vector2i(1280, 900), Vector2i(393, 852), Vector2i(320, 640)]
const PAGES: Array[StringName] = [&"list", &"camps", &"own-camp", &"new-camp", &"camp", &"friends", &"party", &"catches", &"settings", &"account", &"character", &"moderation"]
# One of several to choose from, side by side
const CHOICES: Array[String] = ["Tab", "Option", "Choice"]
# What shows more of a page
const SHOWS_MORE: Array[String] = ["Delete", "Delete account", "End party", "Add a game moderator", "Use this island", "Another one", "Open"]
const ASKED: Array[Dictionary] = [
	{ about = "report", id = "p2", name = "Mochi" }, { about = "block", id = "p2", name = "Mochi" }, { about = "keep-out", id = "p2", name = "Mochi" },
	{ about = "measure", target = { player = "p2" }, measure = "chat", name = "Mochi" }, { about = "camp-moderator", id = "p2", name = "Mochi" },
	{ about = "game-moderator", id = "p2", name = "Mochi", look = {}, camp = "Pine Hollow", since = 0 },
]
# What an account in Steam's version has, and how far signing in or connecting the other one is
const IN_STEAM: Array[Array] = [["guest", ""], ["guest", "waiting"], ["steam", ""], ["steam", "waiting"], ["discord", ""], ["discord", "waiting"], ["discord", "taken"], ["both", ""]]
# Whole pixels, for what's in the middle
const ALMOST := 1.0

var seen := {}
var measured := 0

func run() -> void:
	Ui.is_calm = true
	for size in SIZES:
		root.size = size
		for phase: String in ["menu", "playing"]: for account: String in ["signed-in", "guest"]: await _look_through(size.x, phase, account)
		for has: Array in IN_STEAM: await _look_at_steam(size.x, has[0], has[1])
	for what: String in seen: is_true(false, "%s, at %s" % [what, ", ".join(seen[what].slice(0, 3))])
	is_true(measured > 1000, "%d buttons looked at" % measured)

func _look_through(wide: int, phase: String, account: String) -> void:
	var example := UiExample.new()
	Ui.game = example
	example.fill(account, phase)
	if account != "guest": UiState.the.change({ &"account_role": "developer" })
	var ui := GameUi.new()
	root.add_child(ui)
	for page in PAGES:
		ui.show_page(page)
		await _settle()
		_measure(ui, "%d %s" % [wide, page])
		var tabs: Array = _all(ui.menu).filter(func(one: UiButton) -> bool: return str(one.theme_type_variation).begins_with("Tab")).map(func(one: UiButton) -> String: return one.text)
		for name: String in tabs if tabs else [""]:
			for tab in _all(ui.menu): if name and tab.text == name: tab.pressed.emit()
			await _settle()
			_measure(ui, "%d %s, %s" % [wide, page, name])
			# Everyone's "More", which has the other things to do with them
			for i in _all(ui.menu).size():
				var there := _all(ui.menu)
				if i >= there.size() or not (there[i].accessibility_name.begins_with("More about") or _words(there[i]) in SHOWS_MORE): continue
				there[i].pressed.emit()
				await _settle()
				_measure(ui, "%d %s, %s, opened" % [wide, page, name])
	ui.menu.close()
	for state: StringName in [&"before", &"result"]:
		var page := UiExample.benchmark(state)
		ui.add_child(page)
		await _settle()
		_measure(page, "%d benchmark, %s" % [wide, state])
		page.free()
	for asked in ASKED:
		UiState.the.change({ &"asking": asked })
		await _settle()
		_measure(ui, "%d asking about %s" % [wide, asked.about])
		UiState.the.change({ &"asking": {} })
	if phase == "playing":
		ui.hud.show_players()
		await _settle()
		if UiPopover.opened:
			for button in _all(UiPopover.opened): if button.accessibility_name.begins_with("More about"): button.pressed.emit()
			await _settle()
			_measure(UiPopover.opened, "%d players" % wide)
			UiPopover.opened.close()
	ui.free()

func _look_at_steam(wide: int, has: String, state: String) -> void:
	var example := UiExample.new()
	Ui.game = example
	example.fill("guest" if has == "guest" else "signed-in", "menu")
	example.use_steam(has, state)
	if has == "guest" and state: UiState.the.change({ &"signing_in": { state = state, is_easy = true, address = "pawfire.xyz", code = "ABCD" } })
	var ui := GameUi.new()
	root.add_child(ui)
	ui.show_page(&"account")
	await _settle()
	var before := measured
	_measure(ui, "%d Steam's account, %s %s" % [wide, has, state])
	is_true(measured > before, "the account of %s %s has buttons" % [has, state])
	ui.free()
	UiState.the.change({ &"signing_in": {}, &"connecting": {}, &"connected": {}, &"takes_steam": false })

func _settle() -> void: for i in 4: await process_frame

func _all(from: Node) -> Array:
	return from.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree())

func _words(button: UiButton) -> String:
	for child in button.get_children(): if child is UiButtonWords: return child.words
	return button.text

func _measure(from: Node, where: String) -> void:
	for button: UiButton in _all(from):
		var words := _words(button)
		if not words: continue
		measured += 1
		# A button for a key says which one it is, and what it's for beside it
		var is_choice := CHOICES.any(func(kind: String) -> bool: return str(button.theme_type_variation).begins_with(kind)) or button.accessibility_name.ends_with(": " + words)
		if button.text and not button.icon and not is_choice: _say("'%s' has no icon" % words, where)
		var needs := button.get_combined_minimum_size().x
		if needs > button.size.x + ALMOST: _say("'%s' needs %.0f px and has %.0f" % [words, needs, button.size.x], where)
		var room := _room(button)
		var rect := button.get_global_rect()
		if rect.position.x < room.position.x - ALMOST or rect.end.x > room.end.x + ALMOST: _say("'%s' sticks out by %.0f px" % [words, maxf(room.position.x - rect.position.x, rect.end.x - room.end.x)], where)

# What it has to stay in
func _room(button: UiButton) -> Rect2:
	var node := button.get_parent()
	while node is Control:
		if node is PanelContainer or node is ScrollContainer: return node.get_global_rect()
		node = node.get_parent()
	return root.get_visible_rect()

func _say(what: String, where: String) -> void:
	seen.get_or_add(what, [])
	if not where in seen[what]: seen[what].append(where)
