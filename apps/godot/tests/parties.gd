extends "res://tests/checks.gd"
# What someone in a party reads about it, without a server: the test plays that

const ENDED := "Your party ended, as the server was started anew"
const MOSS := { id = "m", name = "Moss", look = {}, player = null, isOnline = true, inMenu = false, camp = null }

var session: Session

func run() -> void:
	session = Session.new(Storage.new("user://test-parties"), "http://127.0.0.1:1")
	root.add_child(session)
	session.account = "guest"
	for phase: String in ["menu", "playing"]:
		session.phase = phase
		_starts_anew(phase)
	session.free()

func _hear(party: Variant, run := "", news: Variant = null) -> void:
	var event := { type = "party", party = party, invites = [], news = news }
	if run: event.run = run
	if session.phase == "menu": session.lobby.hear(event)
	else: session.handle(event, 0.0, 0)

func _party() -> Dictionary: return { id = "c", leader = "m", you = "me", members = [MOSS], waiting = [], isPublic = false, comesAlong = true }

func _lines() -> Array: return session.chat.lines.map(func(line: Dictionary) -> String: return line.parts[0].text)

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
