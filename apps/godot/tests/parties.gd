extends "res://tests/checks.gd"
# What someone in a party reads about it, without a server: the test plays that

const ENDED := "Your party ended, as the server was started anew"
const MOSS := { id = "m", name = "Moss", look = {}, player = null, isOnline = true, inMenu = false, camp = null }

# Where they would go
class Going extends Session:
	var went := []
	func follow(event: Dictionary, from_menu := false) -> void: went.append([event.camp, from_menu])

var session: Going

func run() -> void:
	session = Going.new(Storage.new("user://test-parties"), "http://127.0.0.1:1")
	root.add_child(session)
	session.account = "guest"
	for phase: String in ["menu", "playing"]:
		session.phase = phase
		_starts_anew(phase)
		await _goes(phase)
	session.free()

func _hear(party: Variant, run := "", news: Variant = null) -> void:
	var event := { type = "party", party = party, invites = [], news = news }
	if run: event.run = run
	if session.phase == "menu": session.lobby.hear(event)
	else: session.handle(event, 0.0, 0)

func _party() -> Dictionary: return { id = "c", leader = "m", you = "me", members = [MOSS], waiting = [], isPublic = false, comesAlong = true }

func _lines() -> Array: return session.chat.lines.map(func(line: Dictionary) -> String: return "".join(line.parts.map(func(part: Dictionary) -> String: return part.text)))

# The server doesn't keep parties, and nobody is there to tell why theirs is gone
func _starts_anew(phase: String) -> void:
	for is_told: Array in [
		["with a party", ["one"], "two", [ENDED]], ["without one", [], "two", []], ["on the same run", ["one"], "one", []],
		["on a server that says nothing of it", [""], "", []], ["from such a server", [""], "one", []], ["to such a server", ["one"], "", []],
	]:
		session.chat.lines = []
		_hear(null)
		for run: String in is_told[1]: _hear(_party(), run)
		# As in the menu, when the connection is lost for good
		session.update({ party = {}, party_invites = [] })
		for i in 2: _hear(null, is_told[2])
		is_equal(_lines(), is_told[3], "%s, %s" % [phase, is_told[0]])
	session.chat.lines = []
	_hear(_party(), "one")
	session.accounts.leave_account()
	session.account = "guest"
	_hear(null, "two")
	is_equal(_lines(), [], "%s: it was the party of the account" % phase)

# To the leader, wherever the server says that they are
func _goes(phase: String) -> void:
	var there := { code = "BCDFGH", name = "Cozy corner" }
	var hub := { code = null, name = "Everyone's camp" }
	for one: Array in [
		[{ isOnline = false }, "Moss is away for a moment"], [{ inMenu = true }, "Moss is in the menu, and not at a camp"],
		[{ player = "p1", camp = there }, "Moss is here with you already"], [{}, "Moss is at another camp. They can bring you there with /party warp"],
		[{ camp = there }, ""], [{ camp = hub }, ""],
	]:
		session.chat.lines = []
		session.went.clear()
		var party := _party()
		party.members = [MOSS.merged(one[0], true), { id = "me", name = "Ada", look = {}, player = null, isOnline = true, inMenu = false, camp = null }]
		_hear(party)
		ChatInput.new(session).set_party(Commands.read("/party go", [], Commands.NOBODY.merged({ role = "member", inMenu = phase == "menu" }, true)))
		is_equal([_lines(), session.went], [[one[1]] if one[1] else [], [] if one[1] else [[one[0].camp, phase == "menu"]]], "%s, with a leader who is %s" % [phase, one[0]])
	session.chat.lines = []
	session.went.clear()
	session.update({ is_moving = true })
	session.party_calls.go_to_leader()
	session.update({ is_moving = false, party = _party().merged({ leader = "me" }, true) })
	session.party_calls.go_to_leader()
	is_equal([_lines(), session.went], [["You're on your way to a camp already", "You lead the party. At a camp, /party warp brings the others to you"], []], phase + ", when there's nowhere to go")
	# They would learn where that is
	session.chat.lines = []
	session.update({ ghost = { hidden = true, flying = false } })
	is_equal([await session.party_calls.call_all(), _lines()], [false, ["You can't bring your party while nobody can see you"]], phase + ", a leader nobody sees calls nobody")
	session.update({ ghost = { hidden = false, flying = false } })
