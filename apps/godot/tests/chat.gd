extends "res://tests/checks.gd"
# What's typed into the chat without a server, what the chat keeps, and how loud others are, with the cases of volumes.test.ts

func run() -> void:
	loudness()
	shortened()
	field()
	too_quick()
	await typed_field()
	writing()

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

func shortened() -> void:
	var parts := [{ text = "Eve", mention = true }, { text = " waves at ", mention = false }, { text = "@Dee", mention = true }]
	var dots := { text = "...", mention = false }
	is_equal(ChatLinesView.cut(parts, 10), [parts[0], { text = " waves", mention = false }, dots], "names stay names in a message that's too long")
	is_equal(ChatLinesView.cut(parts, 15), [parts[0], parts[1].merged({ text = " waves at " }, true), { text = "@D", mention = true }, dots], "also in the middle of one")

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
	var rolled := session.chat.lines.size()
	for i in 2: session.updates.apply({ type = "roll", id = "b", name = "Bee", of = "dice", side = 4.0 })
	is_equal([session.chat.lines.size() - rolled, session.chat.lines[-1].parts[1].text], [2, " rolled a 4"], "the same number twice is news both times")
	session.updates.apply({ type = "chat", id = "b", name = "Bee", text = "is {name}", action = true })
	is_equal(session.chat.lines[-1].parts.map(func(part: Dictionary) -> String: return part.text), ["Bee", " ", "is {name}"], "what someone does stays in their own words")
	for i in 100: session.chat.add_line("", str(i))
	is_equal(session.chat.lines.size(), ChatLines.MOST, "no more than it keeps")
	session.chat.go_along()
	is_equal(session.chat.lines.size(), 0, "none of it goes along")
	session.free()

# Whoever writes too much at once is told so, and keeps what they wrote. What the server would leave out isn't sent.
func too_quick() -> void:
	var pace := ChatPace.new()
	for i in 5: pace.count(1000.0)
	is_true(not pace.has_room(1000.0), "no more than five at once")
	is_true(not pace.has_room(1900.0) and pace.has_room(2300.0), "and another one after a moment")
	is_true(pace.has_room(9000.0), "all of them after a while")
	var session := Session.new(Storage.new("user://test-quick"), "http://127.0.0.1:1")
	root.add_child(session)
	session.update({ phase = "playing", you = "me", camp = { about = Camps.EVERYONES_CAMP, mayChange = false }, players = { me = { id = "me", name = "Ada", look = session.look, role = null, number = 0.0 } } })
	var before := Ui.game
	Ui.game = PawfireGame.new(session)
	UiState.the.change({ &"phase": "playing", &"you": "me", &"players": session.players })
	for i in Protocol.CHATS.most: is_equal(ChatTalk.send("hello %d" % i), { text = "", closes = true }, "message %d goes out" % i)
	is_equal(ChatTalk.send("one more"), { text = "one more", closes = false }, "the next one stays in the field")
	is_equal([session.chat.lines[-1].tone, session.chat.lines[-1].parts[0].text], ["error", PawfireGame.TOO_QUICK], "and they are told why")
	var lines := session.chat.lines.size()
	for command: String in ["/roll", "/flip", "/me looks at the stars"]: is_equal(ChatTalk.send(command), { text = command, closes = false }, "%s stays there as well" % command)
	is_equal(session.chat.lines.size(), lines, "said once")
	UiState.the.change({ &"phase": "menu", &"you": "", &"players": {} })
	Ui.game = before
	session.free()

# The field tells about letters a little later than they are in it, and it may be drawn again before that
func typed_field() -> void:
	var typed := UiField.new()
	root.add_child(typed)
	typed.shown = "he"
	typed.text = "hey"
	typed.caret_column = 3
	typed.shown = "he"
	is_equal([typed.text, typed.caret_column], ["hey", 3], "the newest letter stays")
	typed.text_changed.emit("hey")
	typed.shown = "hey"
	is_equal([typed.text, typed.caret_column], ["hey", 3], "and comes back the same")
	typed.shown = ""
	is_equal(typed.text, "", "gone once it's sent")
	# All within one frame
	var heard := []
	typed.typed.connect(func(text: String) -> void: heard.append(text))
	typed.gui_input.connect(func(event: InputEventKey) -> void: if event.keycode == KEY_ENTER: heard.append("enter"))
	typed.grab_focus()
	for letter in "/me": _press(OS.find_keycode_from_string(letter), letter)
	_press(KEY_ENTER)
	is_equal(heard.slice(-2), ["/me", "enter"], "Enter comes after everything that was typed before it")
	await process_frame
	is_equal(heard.count("/me"), 1, "which is only told once")
	typed.free()

func _press(key: Key, letter := "") -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.unicode = letter.unicode_at(0) if letter else 0
	event.pressed = true
	root.push_input(event)

func writing() -> void:
	var told := []
	var typing := Typing.new(func(on: bool, to: String) -> void: told.append([on, to]))
	typing.write(false, "", 0)
	for time: float in [0, 1000]: typing.write(true, "", time)
	for time: float in [2000, 6000]: typing.write(true, "b", time)
	typing.step(10900)
	is_equal(told, [[true, ""], [true, "b"]], "only told when something changes")
	typing.step(11000)
	is_equal(told[-1], [false, ""], "whoever pauses for long isn't writing anymore")
	typing.write(true, "", 12000)
	is_equal(told[-1], [true, ""], "until they go on")
	var state := UiState.the
	var before := [state.phase, state.players, state.whisper_to, state.to_party, state.bars]
	state.phase = "playing"
	state.players = { b = { id = "b", name = "Bee" } }
	is_equal([ChatTalk.who_sees("hi"), ChatTalk.who_sees("  "), ChatTalk.who_sees("/help")].map(func(seen: Dictionary) -> bool: return seen.on), [true, false, false], "nothing and commands aren't messages")
	state.whisper_to = { id = "b", name = "Bee" }
	is_equal(ChatTalk.who_sees("psst"), { on = true, to = "b" }, "a whisper is only for one")
	state.whisper_to = { id = "far", name = "Moss", friend = "far" }
	is_equal(ChatTalk.who_sees("psst"), { on = false, to = "" }, "friends elsewhere don't see it")
	state.whisper_to = {}
	state.to_party = true
	is_equal(ChatTalk.who_sees("hi").on, false, "nor does the party")
	state.to_party = false
	state.bars = { chat = { until = null } }
	is_equal(ChatTalk.who_sees("hi").on, false, "nor anyone from those who may not write")
	state.bars = {}
	state.phase = "menu"
	is_equal(ChatTalk.who_sees("hi").on, false, "nor from the menu")
	for i in 5: state.set([&"phase", &"players", &"whisper_to", &"to_party", &"bars"][i], before[i])
