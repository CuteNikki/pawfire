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
	await _is_heard("the menu closes", func() -> void:
		ui.show_page(&"list")
		await _settle()
		game.sounds.clear()
		ui.menu.close(), [&"close"])
	ui.show_page(&"list")
	await _settle()
	await _is_heard("the chat opens from the menu", func() -> void: _called("Chat").pressed.emit(), [&"click", &"open"])
	ui.chat.close()
	ui.show_page(&"settings")
	await _settle()
	for button: StringName in [&"r1", &"l1"]: await _is_heard("another tab, with %s" % button, func() -> void: ui._pad._press_in(ui.menu, button), [&"click"])
	await _is_heard("one step down", func() -> void: ui._pad._move(ui.menu, Vector2.DOWN), [&"tick"])
	ui.menu.close()
	await _settle()
	await _is_heard("the list of players", ui.hud.show_players, [&"open"])
	await _is_heard("a wheel in place of it", func() -> void: ui.hud.act(&"emotes", true), [&"open"])
	ui.hud.wheel().close()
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
