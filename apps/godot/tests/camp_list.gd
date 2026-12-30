extends "res://tests/checks.gd"
# The list of camps, with example data: everyone's camp is always on top, and the only one with the mark

const Scene := preload("res://tests/scenes/ui.gd")
const MARK := "The official camp of Pawfire"
var there: UiRoot

func run() -> void:
	Ui.is_calm = true
	var size_was := root.size
	root.size = Vector2i(1280, 720)
	var lookalike := UiExample.camp("BCDFGH", "Everyone's camp", { players = 90, size = 100 })
	var everyones := UiExample.camp(null, "Everyone's camp", { players = 0, size = 100, island = "huge" })
	# Wherever the server has it in its answer
	await show([lookalike, everyones])
	is_equal(headings(), ["Official camp", "Your camp", "Open camps", "Join with a code"], "one after the other")
	is_equal(marked(), 1, "one mark, though two have that name")
	var maps := found(is_map)
	is_equal(maps.size(), 3, "every camp is there once")
	var row: Node = maps[0].get_parent()
	is_equal(found(is_mark, row).size(), 1, "and the first one has the mark")
	is_true("No other camps are open right now." not in texts(), "there's another one")
	await show([everyones])
	is_true("No other camps are open right now." in texts(), "nobody else has one open")
	is_equal(marked(), 1, "everyone's is still there")
	# With hardly any room, the mark is beside the title instead, for the whole name to fit
	root.size = Vector2i(320, 640)
	await show([lookalike, everyones])
	is_equal(marked(), 1, "one on small phones as well")
	is_equal(found(is_mark, found(is_map)[0].get_parent()).size(), 0, "but not where the name is")
	there.free()
	var scene := Scene.new()
	scene.given = { page = "game:camps" }
	root.add_child(scene)
	await create_timer(1.0).timeout
	for label: Label in found(func(node: Node) -> bool: return node is Label and node.is_visible_in_tree() and node.text == "Everyone's camp", scene):
		var wide := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
		is_true(wide <= label.size.x, "the name fits: %.0f of %.0f" % [wide, label.size.x])
	scene.free()
	root.size = size_was
	Ui.game = UiGame.new()

func show(camps: Array) -> void:
	if there: there.free()
	there = UiRoot.new()
	root.add_child(there)
	var example := UiExample.new()
	Ui.game = example
	example.fill("signed-in", "playing")
	UiState.the.change({ &"camps": UiState.the.camps.merged({ camps = camps }, true) })
	H.fill(there, H.view(CampList, { &"join": func(_to: Dictionary) -> void: pass, &"make": func() -> void: pass }))
	for i in 4: await process_frame

func found(which: Callable, within: Node = there) -> Array:
	var all := [within] if which.call(within) else []
	for child in within.get_children(): all += found(which, child)
	return all

func is_map(node: Node) -> bool: return node is UiButton and node.accessibility_name.begins_with("Map of ")
func is_mark(node: Node) -> bool: return node is Control and node.tooltip_text == MARK
func marked() -> int: return found(is_mark).size()
func texts() -> Array: return found(func(node: Node) -> bool: return node is Label).map(func(label: Label) -> String: return label.text.replace("\u00a0", " "))
func headings() -> Array: return texts().filter(func(text: String) -> bool: return text in ["Official camp", "Your camp", "Open camps", "Join with a code"])
