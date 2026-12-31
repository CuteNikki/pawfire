extends "res://tests/checks.gd"
# After something that can't be taken back for one person of a list, a controller is on nothing that would do the same to the next one, or
# anything else at once

const PEOPLE: Array[String] = ["Ash", "Birch", "Cedar"]

# Takes whoever it's about out of the lists, as the server would
class Taking extends UiExample:
	var did: Array[String] = []
	var kept := []
	var moderation := {}
	func _take(id: String) -> bool:
		did.append(id)
		var gone := func(all: Array) -> Array: return all.filter(func(one: Dictionary) -> bool: return one.id != id)
		var state := UiState.the
		var friends := state.friends.duplicate()
		for kind: String in ["friends", "asking", "asked", "blocked"]: friends[kind] = gone.call(friends[kind])
		var party := state.party
		if party: party = party.merged({ members = gone.call(party.members) }, true)
		state.change({ &"friends": friends, &"party_invites": gone.call(state.party_invites), &"party": party })
		kept = gone.call(kept)
		for kind: String in ["reports", "moderators"]: moderation[kind] = gone.call(moderation[kind])
		moderation.measures = moderation.measures.map(func(one: Dictionary) -> Dictionary: return one if one.id != id else one.merged({ isOn = false, liftedBy = "Shot" }, true))
		return true
	func accept_friend(id: String) -> bool: return _take(id)
	func drop_friend(id: String) -> bool: return _take(id)
	func block_friend(id: String) -> bool: return _take(id)
	func unblock(id: String) -> bool: return _take(id)
	func join_party(id: String, _name: String, _look := {}) -> bool: return _take(id)
	func decline_party(id: String) -> bool: return _take(id)
	func remove_member(id: String) -> bool: return _take(id)
	func promote_member(id: String) -> bool:
		did.append(id)
		return true
	func let_in(_camp: String, id: String) -> bool: return _take(id)
	func close_report(id: String) -> bool: return _take(id)
	func lift_measure(id: String) -> bool: return _take(id)
	func drop_game_moderator(id: String) -> bool: return _take(id)
	func read_kept_out(_camp: String) -> Variant: return kept
	func read_moderation() -> Dictionary: return moderation.duplicate(true)
	func join(_target: Dictionary) -> void: did.append("join")
	func move(_target: Dictionary) -> void: did.append("move")
	func look_into(_id: String) -> void: did.append("look into")
	func leave_party() -> bool: return _take("leave")

var ui: GameUi
var game: Taking

func run() -> void:
	Ui.is_calm = true
	root.min_size = Vector2i(200, 200)
	for size: Vector2i in [Vector2i(1280, 800), Vector2i(1280, 600)]:
		root.size = size
		# The page, its tab, what opens the row first, and the button
		for case: Array in [
			[&"friends", "", "", "Accept"], [&"friends", "", "", "Decline"], [&"friends", "", "", "Don't ask"], [&"friends", "", "", "Unblock"],
			[&"friends", "", "Remove friend", "Remove"], [&"friends", "", "Block", "Block"],
			[&"party", "", "", "Join party"], [&"party", "", "", "Decline"], [&"party", "member", "", "Remove"], [&"party", "member", "", "Make leader"],
			[&"own-camp", "People", "", "Let"],
			[&"moderation", "Reports", "", "Done with"], [&"moderation", "Bans", "", "End it"], [&"moderation", "Tools", "", "Remove"],
		]: for i in PEOPLE.size() - 1: await _one("%s, %s %s, %s, number %d" % [size, case[0], case[1], case[3], i + 1], case, i)

func _start(case: Array) -> void:
	game = Taking.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	var all := PEOPLE.map(func(name: String) -> Dictionary: return UiExample.acquaintance(name, name, UiExample.fox, { isGuest = false }))
	var friends := { friends = [], asking = [], asked = [], blocked = [] }
	var at := CampTime.calendar()
	game.kept = all
	game.moderation = {
		reports = all.map(func(one: Dictionary) -> Dictionary: return one.merged({ by = "Mochi", at = at, camp = "Everyone's camp", lines = [], player = "p4", before = 0, reason = "insults", note = "", sound = null })),
		measures = all.map(func(one: Dictionary) -> Dictionary: return one.merged({ measure = "chat", by = "Shot", at = at, until = at + 86400000.0, liftedBy = null, isOn = true, reason = "insults", note = "" })),
		playing = [], moderators = all,
	}
	if case[0] == &"friends":
		if case[3] in ["Accept", "Decline"]: friends.asking = all
		elif case[3] == "Don't ask": friends.asked = all
		elif case[3] == "Unblock": friends.blocked = all
		else: friends.friends = all.map(func(one: Dictionary) -> Dictionary: return UiExample.friend(one.id, one.name, one.look, { camp = { code = "BCDFGH", name = "Mochi's camp" } }))
	var party := {}
	var me := { id = "m1", name = "Shot", look = UiExample.ginger, player = "p1", isOnline = true, inMenu = false, camp = null }
	if case[1] == "member": party = { id = "c", leader = "m1", you = "m1", waiting = [], isPublic = false, comesAlong = true, members = [me] + all.map(func(one: Dictionary) -> Dictionary: return one.merged({ isOnline = true, inMenu = false, camp = null }, true)) }
	UiState.the.change({
		&"account_role": "developer", &"has_pad": true, &"party": party, &"friends": UiState.the.friends.merged(friends, true),
		&"party_invites": all if case[0] == &"party" and not case[1] else [],
	})
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"pad")

func _one(what: String, case: Array, i: int) -> void:
	_start(case)
	ui.show_page(case[0])
	await _settle()
	if case[1] in ["People", "Reports", "Bans", "Tools"]:
		for tab: UiButton in _called(case[1]): tab.pressed.emit()
		await _settle()
	if case[2] or case[1] == "member":
		_called("More about")[i].pressed.emit()
		await _settle()
	if case[2]:
		var opens: UiButton = _called(case[2])[0]
		opens.grab_focus()
		opens.pressed.emit()
		await _settle()
	var all := _called(case[3])
	var one: UiButton = all[0 if case[1] == "member" or case[2] else i]
	one.grab_focus()
	await _settle()
	ui._pad._press_in(ui.menu, &"south")
	is_equal(game.did.size(), 1, "%s: it does it, to %s" % [what, game.did])
	await _settle()
	await create_timer(AccountPage.TWICE / 1000.0).timeout
	var on := root.gui_get_focus_owner()
	is_true(on is UiButton and not on.is_rash, "%s: it goes on with something harmless, on %s" % [what, on.accessibility_name if on else "nothing"])
	ui._pad._press_in(ui.layer(), &"south")
	await _settle()
	is_equal(game.did.size(), 1, "%s: the next press does nothing at once, on %s" % [what, game.did])
	ui.free()

func _called(words: String) -> Array: return ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and one.accessibility_name.begins_with(words))

func _settle() -> void: for i in 8: await process_frame
