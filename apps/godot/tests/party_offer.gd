extends "res://tests/checks.gd"
# An invitation to a party or a camp can be answered with a key, for a while, and never instead of a hug

class Asked extends UiExample:
	var joined: Array[String] = []
	var hugs := 0
	var offers := 0
	func touch(_what: String) -> void: hugs += 1
	func take_offer() -> void: offers += 1
	var gone: Array[Dictionary] = []
	func move(target: Dictionary) -> void: gone.append(target)
	func join_party(id: String, _name: String, _look := {}) -> bool:
		joined.append(id)
		return true

func run() -> void:
	var game := Asked.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": {}, &"friends": {} })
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
	await _camps(ui, game)
	await _too_early(ui, game)
	await _twice(ui, game)
	await _offers(ui, game)
	await _at_once(ui, game)
	ui.queue_free()

# A friend's camp is one press away too, but not in the middle of a game, and not once more after having been there
func _camps(ui: GameUi, game: Asked) -> void:
	var before := UiState.the.friends
	var there := { code = "BCDFGH", name = "Cozy corner" }
	game.sit_down("chess")
	var board := UiState.the.board
	UiState.the.change({ &"board": {} })
	var shown := func(friends: Array, more := {}) -> Array:
		UiState.the.change({ &"friends": before.merged({ friends = friends }, true) }.merged(more))
		await _settle()
		return _words(ui)
	var hazel := func(camp: Variant, invites := true, player: Variant = null) -> Dictionary:
		return { id = "f", name = "Hazel", look = UiExample.fox, player = player, isOnline = true, inMenu = false, camp = camp, invites = invites, inParty = false, takesWhispers = true, takesCampInvites = true, takesPartyInvites = true }
	is_equal(await shown.call([hazel.call(there, false)]), [], "a friend who is only somewhere")
	is_equal(await shown.call([hazel.call(there)]), ["R", "Join Hazel"], "a friend's camp, also for those in a party")
	is_equal(await shown.call([hazel.call(there)], { &"board": board }), [], "not at a table")
	is_equal(await shown.call([hazel.call(there)], { &"board": {}, &"party": {}, &"party_invites": [_invite("z", "Mochi")] }), ["R", "Join Mochi's party"], "one at a time")
	is_equal(await shown.call([hazel.call(there)], { &"party_invites": [] }), ["R", "Join Hazel"], "and then the other")
	await _pause()
	is_true(ui.hud.act(&"accept", true), "it's for the key")
	await _settle()
	is_equal([game.gone, game.joined.size(), _words(ui)], [[there], 1, []], "goes there, once")
	is_equal(await shown.call([hazel.call({ code = null, name = "Everyone's camp" })]), ["R", "Join Hazel"], "somewhere else is another invitation")
	is_equal(await shown.call([hazel.call({ code = null, name = "Everyone's camp" }, true, "p9")]), [], "they are here")
	is_equal(await shown.call([hazel.call({ code = null, name = "Everyone's camp" })]), [], "whoever was there isn't asked again after leaving")
	is_equal(await shown.call([hazel.call(null, false)]), [], "nowhere to be seen")
	is_equal(await shown.call([hazel.call(there)]), ["R", "Join Hazel"], "asked anew")
	UiState.the.change({ &"friends": before })
	await _settle()

# Whoever presses the key for what was there right before doesn't end up in a party or at another camp, not even with the first press
func _too_early(ui: GameUi, game: Asked) -> void:
	var before := UiState.the.friends
	var there := { code = "BCDFGH", name = "Cozy corner" }
	var hug := { &"neighbor": { id = "p2", name = "Biscuit", open = true, dances = false, hungry = false, treat = "" } }
	var party := { &"party_invites": [_invite("e", "Mochi")] }
	var camp := { &"friends": { friends = [{ id = "g", name = "Hazel", look = UiExample.fox, player = null, isOnline = true, inMenu = false, camp = there, invites = true }] } }
	var none := { &"neighbor": {}, &"party": {}, &"party_invites": [], &"friends": {}, &"board": {} }
	game.sit_down("chess")
	var table := { &"board": UiState.the.board }
	var presses: Array = [["the key", func() -> bool: return ui.hud.act(&"accept", true)], ["a tap", func() -> bool: return ui.hud._party_offer.accept()]]
	# What was there, what else waits behind it, and what's left then
	for one: Array in [["a camp after a hug", hug.merged(camp), { &"neighbor": {} }], ["a camp after a party", party.merged(camp), { &"party_invites": [] }], ["a party after a hug", hug.merged(party), { &"neighbor": {} }], ["a camp after a game", table.merged(camp), { &"board": {} }], ["a camp after nothing", {}, camp]]:
		for press: Array in presses:
			for frames: int in [0, 3]:
				var what := "%s, with %s after %d frames" % [one[0], press[0], frames]
				UiState.the.change(none)
				await _settle()
				UiState.the.change(one[1])
				await _settle()
				await _pause()
				game.gone.clear()
				game.joined.clear()
				game.hugs = 0
				UiState.the.change(one[2])
				for i in frames: await process_frame
				is_true(press[1].call(), what + ": the key is for nothing else")
				is_equal([game.gone.size(), game.joined.size(), game.hugs], [0, 0, 0], what + ": nothing happens")
				await _settle()
				is_equal(_words(ui).size(), 2, what + ": it's still there")
				await _pause()
				press[1].call()
				is_equal(game.gone.size() + game.joined.size(), 1, what + ": counts once it was seen")
	# A hug is there right away, also in place of an invitation
	UiState.the.change(none)
	await _settle()
	UiState.the.change(camp)
	await _settle()
	await _pause()
	game.gone.clear()
	UiState.the.change(hug)
	ui.hud.act(&"accept", true)
	is_equal([game.hugs, game.gone.size()], [1, 0], "a hug, right as it comes")
	game.hugs = 0
	UiState.the.change(none.merged({ &"friends": before }, true))
	await _settle()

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
	await create_timer(KeyTurns.PAUSE * 0.7 / 1000).timeout
	ui.hud.act(&"accept", true)
	is_true(game.joined.is_empty(), "nor with a third one in a row, although that's later than the pause")
	await _pause()
	ui.hud.act(&"accept", true)
	is_equal(game.joined, ["d"] as Array[String], "after a moment it is")
	UiState.the.change({ &"party_invites": [] })

# Whoever has pressed nothing yet means what they see, even if it has only just come. Nobody presses a key for long that does nothing.
func _at_once(ui: GameUi, game: Asked) -> void:
	for kind: StringName in [&"sit", &"takeFloatie", &"kindle"]:
		await _pause()
		game.offers = 0
		UiState.the.change({ &"offer": { kind = &"cast" } })
		UiState.the.change({ &"offer": { kind = kind } })
		ui.hud.act(&"offer", true)
		is_equal(game.offers, 1, "%s, right as it comes" % kind)
	UiState.the.change({ &"offer": { kind = &"cast" } })
	game.offers = 0
	const FAST := 0.2
	for i in ceili(KeyTurns.MOST / 1000.0 / FAST) + 1:
		await create_timer(FAST).timeout
		ui.hud.act(&"offer", true)
	is_true(game.offers >= 1, "in the end it does what it says, however fast it's pressed")
	UiState.the.change({ &"offer": {} })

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
