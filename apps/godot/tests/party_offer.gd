extends "res://tests/checks.gd"
# An invitation to a party can be answered with a key, for a while, and never instead of a hug

class Asked extends UiExample:
	var joined: Array[String] = []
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
	ui.queue_free()

func _invite(id: String, name: String) -> Dictionary: return { id = id, name = name, look = UiExample.fox }

func _words(ui: GameUi) -> Array: return ui.hud._party_offer.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)

func _settle() -> void: for i in 3: await process_frame
