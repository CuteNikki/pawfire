extends "res://tests/checks.gd"
# The page for a new camp makes one when its button is pressed, and not by being opened

class Game extends UiExample:
	var made := 0
	func make_camp(_details: Dictionary, _changes: Array) -> Dictionary:
		made += 1
		return {}

func run() -> void:
	Ui.is_calm = true
	var there := UiRoot.new()
	root.add_child(there)
	var game := Game.new()
	Ui.game = game
	game.fill("signed-in", "menu")
	H.fill(there, H.view(NewCamp, { &"join": func(_to: Dictionary) -> void: pass }))
	for i in 10: await process_frame
	is_equal(game.made, 0, "nothing is made by looking at the page")
	var buttons := there.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is UiButton and node.accessibility_name == "Make camp and join")
	is_equal(buttons.size(), 1, "its button waits to be pressed")
	if buttons: buttons[0].pressed.emit()
	for i in 10: await process_frame
	is_equal(game.made, 1, "one press makes one camp")
	var says := func(text: String) -> bool: return there.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.replace(EvenLines.UNBROKEN, " ") == text and label.is_visible_in_tree())
	is_equal([says.call(OwnCamp.PROBLEM), says.call(NameCalls.PROBLEM)], [true, false], "or says that it didn't work")
	UiState.the.change({ &"bad_name": "Something bad" })
	if buttons: buttons[0].pressed.emit()
	for i in 10: await process_frame
	is_equal([says.call(OwnCamp.PROBLEM), says.call(NameCalls.PROBLEM)], [false, true], "or that it can't be called that")
	H.fill(there, null)
	H.fill(there, H.view(NewCamp, { &"join": func(_to: Dictionary) -> void: pass }))
	for i in 10: await process_frame
	is_true(not says.call(NameCalls.PROBLEM), "which is over with the next one")
	there.free()
	Ui.game = UiGame.new()
	nobody_replaces_the_drawing()

# What pages do on their own can have any name but these: Godot would call the page's instead of what draws it.
# Only _notification is called for both
func nobody_replaces_the_drawing() -> void:
	var its := functions("res://game/ui/base/ui_view.gd").filter(func(name: String) -> bool: return name.begins_with("_") and name != "_notification")
	is_true("_make" in its and its.size() > 4, "the functions that draw pages are found: %s" % [its])
	for path in scripts("res://game"):
		if not "\nextends UiView\n" in "\n" + FileAccess.get_file_as_string(path): continue
		for name in functions(path): is_true(not name in its, "%s has its own %s" % [path, name])

func functions(path: String) -> Array:
	var found := RegEx.create_from_string("(?m)^func (\\w+)\\(").search_all(FileAccess.get_file_as_string(path))
	return found.map(func(one: RegExMatch) -> String: return one.get_string(1))

func scripts(folder: String) -> Array[String]:
	var all: Array[String] = []
	for name in DirAccess.get_directories_at(folder): all += scripts(folder.path_join(name))
	for name in DirAccess.get_files_at(folder): if name.ends_with(".gd"): all.append(folder.path_join(name))
	return all
