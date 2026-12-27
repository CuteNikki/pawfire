extends "res://tests/checks.gd"
# What's typed into the chat without a server, what the chat keeps, and how loud others are, with the cases of volumes.test.ts

func run() -> void:
	loudness()
	field()

func loudness() -> void:
	var friend := func(id: String, player: Variant, member: Variant) -> Dictionary: return { id = id, player = player, member = member }
	is_equal(VoiceCalls.volume_of("mia", { ben = 30 }, {}, {}), 100, "as loud as usual")
	is_equal(VoiceCalls.volume_of("ben", { ben = 0 }, {}, {}), 0, "or not at all")
	var party := { members = [{ id = "mia in the party", player = "mia" }] }
	is_equal(VoiceCalls.volume_of("mia in the party", VoiceCalls.with_volume("mia", 40, {}, {}, party), {}, party), 40, "as loud at the camp as in the party")
	var before := { friends = [friend.call("mia", "here", null)] }
	var volumes := VoiceCalls.with_volume("here", 60, {}, before, {})
	var later := { friends = [friend.call("mia", null, "member")] }
	var later_party := { members = [{ id = "member", player = null }] }
	is_equal(VoiceCalls.volume_of("member", volumes, later, later_party), 60, "a friend is as loud the next time")
	is_equal(VoiceCalls.volume_of("here", VoiceCalls.with_volume("member", 100, volumes, later, later_party), before, {}), 100, "whatever they go by")
	is_equal(VoiceCalls.parse_volumes({ mia = 60, ben = 900, tom = "50", kim = -10 }), { mia = 60 }, "only volumes there can be")
	is_equal(VoiceCalls.parse_volumes("loud"), {}, "nothing else")

func field() -> void:
	var session := Session.new(Storage.new("user://test-chat"), "http://127.0.0.1:1")
	root.add_child(session)
	session.phase = "playing"
	session.you = "me"
	session.camp = { about = Camps.EVERYONES_CAMP, mayChange = false }
	for one: Array in [["me", "Ada"], ["b", "Bee"], ["m", "Moss"]]: session.players[one[0]] = { id = one[0], name = one[1], look = session.look, role = null, number = 0.0 }
	var input := ChatInput.new(session)
	input.type("hi @mo")
	var found := input.suggestions()
	is_equal([found.size(), found[0].kind, found[0].someone.name], [1, "mention", "Moss"], "a name")
	input.complete(found[0])
	is_equal([input.text, input.cursor], ["hi @Moss ", 9], "finished")
	input.type("/w bee")
	input.complete(input.suggestions()[0])
	is_equal([input.text, session.whisper_to.get("id")], ["", "b"], "whom to whisper to")
	input.type("/weather snow")
	input.submit()
	is_equal([session.chat.lines[-1].tone, session.chat.lines[-1].parts[0].text], ["error", ChatInput.ONLY_OWNERS], "only for owners")
	input.type("/help")
	var before := session.chat.lines.size()
	input.submit()
	is_equal(session.chat.lines.size() - before, Commands.commands_for("", false, false).size(), "a line for each command")
	for i in 2: session.chat.fail("Twice the same")
	is_true(session.chat.lines[-2].parts != session.chat.lines[-1].parts, "said once")
	for i in 100: session.chat.add_line("", str(i))
	is_equal(session.chat.lines.size(), ChatLines.MOST, "no more than it keeps")
	session.chat.go_along()
	is_equal(session.chat.lines.size(), 0, "none of it goes along")
	session.free()
