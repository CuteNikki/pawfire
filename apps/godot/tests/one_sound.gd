extends "res://tests/checks.gd"
# Whatever the player does in a menu is heard as one thing

class Game extends UiExample:
	var sounds: Array[StringName] = []
	func play_sound(sound: StringName) -> void: sounds.append(sound)

var ui: GameUi
var game := Game.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	root.size = Vector2i(1280, 720)
	game.fill("signed-in", "playing")
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"pad")
	ui.show_page(&"party")
	await _settle()
	_called("Leave party").grab_focus()
	await _settle()
	await _is_heard("the focus goes on by itself", func() -> void: UiState.the.change({ &"party": {} }), [])
	is_true(root.gui_get_focus_owner() != null, "but is on something")
	ui.free()

func _is_heard(what: String, does: Callable, wanted: Array[StringName]) -> void:
	game.sounds.clear()
	await does.call()
	await _settle()
	is_equal(game.sounds, wanted, what)

func _called(words: String) -> UiButton:
	for one: UiButton in ui.find_children("*", "UiButton", true, false): if one.is_visible_in_tree() and one.accessibility_name == words: return one
	return null

func _settle() -> void: for i in 8: await process_frame
