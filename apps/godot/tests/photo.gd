extends "res://tests/checks.gd"
# Only the world is there, and whatever is opened then brings everything back, or it would be open unseen and have all the keys

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.game = game
	game.fill("signed-in", "playing")
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": { id = "p2", name = "Biscuit", open = false, dances = false, hungry = false, treat = "" }, &"offer": {}, &"snowball": &"" })
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	await _settle()
	for one: Array in [
		["the chat", ui.hud.act.bind(&"chat", true), ui.chat.close], ["the chat for a command", ui.chat.open.bind("/"), ui.chat.close],
		["the chat for a friend", UiState.the.change.bind({ &"chat_opened": 1 }), ui.chat.close],
		["the map", ui.hud.act.bind(&"map", true), ui.menu.close], ["the menu", ui.show_page.bind(&"list"), ui.menu.close],
	]:
		await _hide()
		(one[1] as Callable).call()
		await _settle()
		is_true(not UiState.the.is_photo and _sees_all(), "%s brings everything back" % one[0])
		(one[2] as Callable).call()
		await _settle()
		is_true(not ui.is_covered() and _sees_all(), "%s: and the keys are for playing after it" % one[0])
	# These are over in a moment, and it's still for a picture then
	for name: StringName in [&"emotes", &"interact"]:
		await _hide()
		ui.hud.act(name, true)
		await _settle()
		is_true(ui.hud.has_wheel() and ui.hud.wheel().is_visible_in_tree(), "the wheel for %s can be seen" % name)
		ui.hud.wheel().close()
		await _settle()
		is_true(UiState.the.is_photo and not ui.hud.visible, "only the world again after %s" % name)
	await _hide()
	UiState.the.change({ &"asking": { about = "block", id = "p2", name = "Biscuit" } })
	await _settle()
	is_true(ui.asking.is_visible_in_tree() and _sees_all(), "a question")
	UiState.the.change({ &"asking": {} })
	await _settle()
	is_true(not ui.hud.visible, "only the world again after that")
	UiState.the.change({ &"is_photo": false })
	# From the settings, where phones have the button for it, and with the chat open next to them
	ui.chat.open()
	ui.show_page(&"settings")
	await _settle()
	await _hide()
	is_true(not ui.menu.page and not ui.chat.is_open and UiState.the.is_photo, "nothing is left open in front of it")
	ui.queue_free()

func _hide() -> void:
	UiState.the.change({ &"is_photo": true })
	await _settle()
	is_true(not ui.hud.visible and not ui.chat.visible and not AboveWorld.prompts.visible, "only the world")

func _sees_all() -> bool: return ui.hud.visible and ui.chat.visible and AboveWorld.prompts.visible and ui.top_left.visible

func _settle() -> void: for i in 4: await process_frame
