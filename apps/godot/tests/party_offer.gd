extends "res://tests/checks.gd"
# An invitation to a party can be answered with a key, for a while, and never instead of a hug

class Asked extends UiExample:
	var joined: Array[String] = []
	var hugs := 0
	var offers := 0
	func touch(_what: String) -> void: hugs += 1
	func take_offer() -> void: offers += 1
	func join_party(id: String, _name: String, _look := {}) -> bool:
		joined.append(id)
		return true

func run() -> void:
	var game := Asked.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": {} })
	var ui := GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	await _settle()
	is_true(_words(ui).is_empty() and not ui.hud.act(&"accept", true), "nobody asks")
	UiState.the.change({ &"party_invites": [_invite("a", "Mochi"), _invite("b", "Biscuit")] })
	await _settle()
	is_equal(_words(ui), ["R", "Join Mochi's party"], "one press away, with their key")
	UiState.the.change({ &"neighbor": { id = "p2", name = "Biscuit", open = true, dances = false, hungry = false, treat = "" } })
	await _settle()
	is_true(_words(ui).is_empty(), "a hug goes first")
	UiState.the.change({ &"neighbor": {} })
	await _settle()
	ui.hud._party_offer._timer.timeout.emit()
	await _settle()
	is_equal(_words(ui), ["R", "Join Biscuit's party"], "the next one, once it was there for long enough")
	await _pause()
	is_true(ui.hud.act(&"accept", true), "it's for the key")
	is_equal(game.joined, ["b"] as Array[String], "joins that one")
	await _settle()
	is_true(_words(ui).is_empty() and not ui.hud.act(&"accept", true), "once")
	UiState.the.change({ &"party_invites": [] })
	await _settle()
	UiState.the.change({ &"party_invites": [_invite("a", "Mochi")] })
	await _settle()
	is_equal(_words(ui).size(), 2, "asked anew")
	UiState.the.change({ &"party": { id = "c", leader = "you", you = "you", members = [], waiting = [], isPublic = false, comesAlong = true } })
	await _settle()
	is_true(_words(ui).is_empty(), "not for those who are in one")
	await _twice(ui, game)
	await _offers(ui, game)
	ui.queue_free()

# The same key twice in a row is for the first of them both times
func _twice(ui: GameUi, game: Asked) -> void:
	UiState.the.change({ &"party": {}, &"party_invites": [_invite("d", "Hazel")], &"neighbor": { id = "p2", name = "Biscuit", open = true, dances = false, hungry = false, treat = "" } })
	await _settle()
	await _pause()
	game.joined.clear()
	is_true(ui.hud.act(&"accept", true) and game.hugs == 1, "a hug")
	# They are busy with it, so there's nobody else to do something with
	UiState.the.change({ &"neighbor": {} })
	await _settle()
	is_equal(_words(ui).size(), 2, "the party is next")
	is_true(ui.hud.act(&"accept", true) and game.joined.is_empty(), "but not with the same press again")
	ui.hud._party_offer.accept()
	is_true(game.joined.is_empty(), "nor a tap")
	for i in 4:
		await create_timer(KeyTurns.PAUSE / 2000.0).timeout
		ui.hud.act(&"accept", true)
	is_true(game.joined.is_empty(), "nor for as long as they go on pressing it")
	await _pause()
	ui.hud.act(&"accept", true)
	is_equal(game.joined, ["d"] as Array[String], "after a moment it is")
	UiState.the.change({ &"party_invites": [] })

func _offers(ui: GameUi, game: Asked) -> void:
	for one: Array in [[&"takeOff", &"eat", false], [&"reel", &"hooked", true], [&"takeOff", &"takeOffDone", true], [&"takeFloatie", &"", true]]:
		UiState.the.change({ &"offer": { kind = one[0] } })
		await _pause()
		game.offers = 0
		ui.hud.act(&"offer", true)
		if not one[1]: UiState.the.change({ &"offer": {} })
		UiState.the.change({ &"offer": { kind = one[1] if one[1] else one[0] } })
		ui.hud.act(&"offer", true)
		is_equal(game.offers, 2 if one[2] else 1, "%s right after %s" % [one[1] if one[1] else "the same again", one[0]])
	UiState.the.change({ &"offer": {} })

func _pause() -> void: await create_timer(KeyTurns.PAUSE / 1000.0 + 0.05).timeout

func _invite(id: String, name: String) -> Dictionary: return { id = id, name = name, look = UiExample.fox }

func _words(ui: GameUi) -> Array: return ui.hud._party_offer.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)

func _settle() -> void: for i in 3: await process_frame
