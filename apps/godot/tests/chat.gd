extends "res://tests/checks.gd"
# What's typed into the chat without a server, what the chat keeps, and how loud others are, with the cases of volumes.test.ts

func run() -> void:
	loudness()
	shortened()
	field()
	begins_names()
	too_quick()
	await typed_field()
	writing()
	await refused()
	await picked()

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

# Whoever picks a command that goes on with a name only has to write the name
func begins_names() -> void:
	var staff := Circle.NOBODY.merged({ staff = "developer", owns = true }, true)
	for command in Commands.usable(staff):
		var name := "@" if command.name in ["whisper", "mute", "unmute", "volume", "block", "unblock", "report", "camp-moderator", "goto", "bring", "moderate", "pat", "hug"] else ""
		var ways := Commands.suggest("/", staff).filter(func(way: Dictionary) -> bool: return way.title == "/" + command.name)
		is_equal(ChatTalk.complete(ways[0], "/", "").text, "/%s %s" % [command.name, name], "goes on after /" + command.name)

func field() -> void:
	var session := Session.new(Storage.new("user://test-chat"), "http://127.0.0.1:1")
	root.add_child(session)
	session.phase = "playing"
	session.you = "me"
	session.camp = { about = Camps.EVERYONES_CAMP, mayChange = false, time = {}, weather = {}, season = {} }
	for one: Array in [["me", "Ada"], ["b", "Bee"], ["m", "Moss"]]: session.players[one[0]] = { id = one[0], name = one[1], look = session.look, role = null, number = 0.0 }
	var usual := [UiState.the, Ui.game]
	UiState.the = UiState.new()
	Ui.game = Connected.new(session)
	var bridge := SessionBridge.new(session)
	ChatTalk.write_to_everyone()
	var found := ChatTalk.suggest("hi @mo")
	is_equal([found.size(), found[0].has("is_mention"), found[0].someone.name], [1, true, "Moss"], "a name")
	is_equal(ChatTalk.complete(found[0], "hi @mo", ""), { text = "hi @Moss ", at = 9, closes = false }, "finished")
	is_equal([ChatTalk.complete(ChatTalk.suggest("/w bee")[0], "/w bee", "").text, session.whisper_to.get("id")], ["", "b"], "whom to whisper to")
	ChatTalk.write_to_everyone()
	ChatTalk.send("/weather snow")
	is_equal([session.chat.lines[-1].tone, session.chat.lines[-1].parts[0].text], ["error", Command.ONLY_OWNERS], "only for owners")
	var before := session.chat.lines.size()
	is_equal([ChatTalk.send("/help").text, session.chat.lines.size() - before], ["/help ", 0], "what there is isn't written into the chat")
	bridge = null
	UiState.the = usual[0]
	Ui.game = usual[1]
	for i in 2: session.chat.fail("Twice the same")
	is_true(session.chat.lines[-2].parts != session.chat.lines[-1].parts, "said once")
	var rolled := session.chat.lines.size()
	for i in 2: session.updates.apply({ type = "roll", id = "b", name = "Bee", of = "dice", side = 4.0 })
	is_equal([session.chat.lines.size() - rolled, session.chat.lines[-1].parts[1].text], [2, " rolled a 4"], "the same number twice is news both times")
	session.updates.apply({ type = "chat", id = "b", name = "Bee", text = "is {name}", action = true })
	is_equal(session.chat.lines[-1].parts.map(func(part: Dictionary) -> String: return part.text), ["Bee", " ", "is {name}"], "what someone does stays in their own words")
	session.friends = { friends = [], asking = [], asked = [], blocked = [], unheard = { b = "a block" } }
	session.party_calls.join_party_of("b", "Bee")
	is_equal("".join(session.chat.lines[-1].parts.map(func(part: Dictionary) -> String: return part.text)), "You blocked Bee. Unblock them first", "why they can't be joined")
	rules(session)
	islands(session)
	for i in 100: session.chat.add_line("", str(i))
	is_equal(session.chat.lines.size(), ChatLines.MOST, "no more than it keeps")
	session.chat.go_along()
	is_equal(session.chat.lines.size(), 0, "none of it goes along")
	session.free()

# A game whose server hears everything, as nothing is sent while there's no connection
class Heard extends PawfireGame:
	func is_heard() -> bool: return true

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
	Ui.game = Heard.new(session)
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
# Everyone reads what someone changed, whichever of the ways to do that they took
func rules(session: Session) -> void:
	var last := func() -> String: return "".join(session.chat.lines[-1].parts.map(func(part: Dictionary) -> String: return part.text))
	var sky := { campTime = {}, campWeather = {}, campSeason = {} }
	var said := {}
	for rule: String in GameRules.RULE_NAMES: for typed: String in RuleWords.RULES[rule].values:
		var value: Variant = GameRules.parse_rule(rule, RuleWords.TYPED.get(typed, typed.to_int() if typed.is_valid_int() else typed)).get("value")
		session.updates.apply({ type = "rule", id = "b", rule = rule, value = value }.merged(sky))
		said[last.call()] = true
		is_true(rule not in last.call(), "'%s' has no names from the code" % last.call())
	is_equal(said.size(), GameRules.RULE_NAMES.map(func(rule: String) -> int: return RuleWords.RULES[rule].values.size()).reduce(func(sum: int, one: int) -> int: return sum + one), "and each of them is something else")
	for one: Array in [
		["dayMinutes", 10.0, "Bee made a day take 10 min"], ["dayMinutes", 60.0, "Bee made a day take 1 hour"], ["dayMinutes", 1440.0, "Bee made a day go by in real time"], ["dayMinutes", 90.0, "Bee made a day take 90 min"],
		["weatherMinutes", 5.0, "Bee made the weather last 5 min"], ["seasonDays", 3.0, "Bee made a season last 3 days"], ["seasonDays", 1.0, "Bee made a season last 1 day"], ["gravity", 1.0, "Bee changed a rule of the camp"],
	]:
		session.updates.apply({ type = "rule", id = "b", rule = one[0], value = one[1] }.merged(sky))
		is_equal(last.call(), one[2], one[0])

func islands(session: Session) -> void:
	var last := func() -> String: return "".join(session.chat.lines[-1].parts.map(func(part: Dictionary) -> String: return part.text))
	var before := session.camp
	var about: Dictionary = Camps.EVERYONES_CAMP.merged({ code = "BCDFGH", name = "Cozy corner", island = "small", seed = 77 }, true)
	session.camp = before.merged({ about = about }, true)
	var lines := session.chat.lines.size()
	session.updates.apply({ type = "about", about = about.merged({ name = "Cozier corner", seed = 77.0 }, true) })
	is_equal(session.chat.lines.size(), lines, "another name is no other island")
	session.updates.apply({ type = "about", about = about.merged({ seed = 78.0 }, true) })
	is_equal(last.call(), "The camp is on another island now", "its owner did that from somewhere else")
	session.players.b.isOwner = true
	session.updates.apply({ type = "about", about = about.merged({ island = "large" }, true) })
	is_equal(last.call(), "Bee picked another island", "who did that")
	session.players.b.erase("isOwner")
	session.camp = before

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

# Whom the next line is for, in the menu and from there to a camp
func picked() -> void:
	var state := UiState.the
	var bee := { id = "b", name = "Bee" }
	state.change({ &"phase": &"menu", &"my_name": "Ada", &"party": {}, &"friends": {}, &"whisper_to": bee, &"to_party": false })
	ChatTalk.pick_reader(true)
	is_equal(state.whisper_to, bee, "what's written to someone stays theirs")
	ChatTalk.pick_reader()
	is_equal([state.whisper_to, ChatTalk.needs_reader()], [{}, true], "but nobody from a camp is there in the menu")
	state.change({ &"to_party": true })
	ChatTalk.pick_reader()
	is_equal(state.to_party, false, "nor a party that ended")
	Ui.game = UiGame.new()
	var ui := GameUi.new()
	root.add_child(ui)
	is_true(ui.chat._wait.time_left > 0, "lines from before it was there go, too")
	state.change({ &"to_party": true })
	ui.chat.open("only for the party")
	ui.menu.join({})
	is_equal(state.to_party, true, "a message that isn't sent yet isn't for the camp")
	ui.chat._text = ""
	ui.menu.join({})
	is_equal(state.to_party, false, "without one, everyone at the camp is there to talk to")
	# Whoever is sent out while they write
	for reader: Array in [[{}, false], [{ id = "b", name = "Bee" }, false], [{ id = "c", name = "Cat", friend = "f" }, true]]:
		ui.chat.close()
		state.change({ &"phase": &"playing", &"to_party": false })
		ui.chat.open("not done")
		state.change({ &"whisper_to": reader[0] })
		state.change({ &"phase": &"menu" })
		is_equal([ui.chat.is_open, ui.chat._text], [reader[1], "not done"], "the chat with %s is still there in the menu" % reader[0].get("name", "everyone"))
	ui.queue_free()
	await process_frame

func _press(key: Key, letter := "", is_held := false) -> void:
	var event := InputEventKey.new()
	event.echo = is_held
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

# What's wrong with a line is said where the suggestions for it were
func refused() -> void:
	Ui.game = Says.new()
	var ui := GameUi.new()
	root.add_child(ui)
	await process_frame
	var state := UiState.the
	state.change({ &"phase": &"playing", &"you": "me", &"players": { me = _one("me", "Ada"), b = _one("b", "Bee"), c = _one("c", "Bee") } })
	var chat := ui.chat
	for typed: String in ["/volume @Bee loud", "/block @Bee", "/friend @Bee", "/nope", "/friend nope"]:
		chat.open(typed)
		_press(KEY_ENTER)
		await process_frame
		is_equal([chat._text, chat._suggested().size(), chat.is_open], [typed, 0, true], typed + " shows why not")
		await _types(chat, "/block @Be")
		is_equal(chat._suggested().size(), 2, "and suggests again once something else is typed")
	# The second one of those with the same name
	await _types(chat, "/block @Bee")
	for i in 2: _press(KEY_DOWN)
	_press(KEY_ENTER)
	is_equal(Ui.game.blocked, ["c"], "whoever was picked")
	is_equal(ChatTalk.meant, {}, "which only counts for that line")
	chat.open("/block @Bee")
	await _types(chat, "/block @B")
	chat._complete(chat._suggested()[1])
	_press(KEY_ENTER)
	is_equal(Ui.game.blocked, ["c", "c"], "also with a click")
	await what_is_highlighted(chat)
	await one_word_or_two(chat)
	await held_keys(chat)
	await whispers_to_whom(chat)
	await answers_whom(chat)
	await another_camp(chat)
	await faces(chat)
	await who_comes_first(chat)
	await another_party(chat)
	await signed_out(chat)
	await one_name_in_another(chat)
	only_leaders()
	await nothing_sent(chat)
	ui.free()

# Whoever is highlighted is who is meant, whatever happens to the list meanwhile
func what_is_highlighted(chat: ChatBox) -> void:
	var state := UiState.the
	var before := state.players
	var bees := { b = _one("b", "Bee"), c = _one("c", "Bee") }
	var highlighted := func() -> String:
		var found := chat._suggested()
		var at := chat._highlighted(found)
		return found[at].someone.id if at >= 0 else ""
	var blocks := func(who: String, about: String) -> void:
		Ui.game.blocked.clear()
		await process_frame
		is_equal(highlighted.call(), who, about + " is highlighted")
		_press(KEY_ENTER)
		is_equal(Ui.game.blocked, [who], about + " is blocked")
		chat.open()
	chat.open()
	state.change({ &"players": bees })
	await _types(chat, "/block @bee")
	is_equal(highlighted.call(), "", "nobody yet while two have that name")
	for key: Key in [KEY_DOWN, KEY_TAB, KEY_DOWN, KEY_UP]:
		_press(key)
		await process_frame
	await blocks.call("b", "the first one after going back to them")
	# Others come before them
	await _types(chat, "/block @Bee")
	_press(KEY_DOWN)
	state.change({ &"players": { a = _one("a", "Bee") }.merged(bees) })
	await blocks.call("b", "the one who isn't the first anymore")
	state.change({ &"players": bees })
	await _types(chat, "/block @Bee")
	_press(KEY_DOWN)
	var many := {}
	for i in 10: many["n%d" % i] = _one("n%d" % i, "Bee")
	state.change({ &"players": many.merged(bees) })
	await blocks.call("b", "the one there's hardly room for")
	state.change({ &"players": bees })
	# Whoever was picked leaves, before anything is drawn again, and later
	for frames: int in [0, 2]:
		Ui.game.blocked.clear()
		await _types(chat, "/block @B")
		_press(KEY_ENTER)
		await process_frame
		state.change({ &"players": { c = bees.c } })
		for i in frames: await process_frame
		_press(KEY_ENTER)
		is_equal([Ui.game.blocked, state.chat[-1].parts[0].text], [[], "Bee isn't there anymore"], "nobody else is blocked instead")
		state.change({ &"players": bees })
	# Nor if the two were there while it wasn't clear yet who is meant
	await _types(chat, "/block @Bee")
	state.change({ &"players": { c = bees.c } })
	await process_frame
	_press(KEY_ENTER)
	is_equal(Ui.game.blocked, [], "nor the one who is left")
	state.change({ &"players": bees })
	# Whoever writes on still means the same one
	await _types(chat, "/volume @Bee")
	for i in 2: _press(KEY_DOWN)
	await _types(chat, "/volume @Bee 50")
	_press(KEY_ENTER)
	is_equal(Ui.game.volumes, { c = 50 }, "whose volume it is")
	chat.open()
	state.change({ &"players": before })

# A longer name can begin and end with a shorter one, and isn't about them for that, nor after whoever has it left
func one_name_in_another(chat: ChatBox) -> void:
	var state := UiState.the
	var before := state.players
	for names: Array in [["Bee", "Bee Bee"], ["An", "An Ivan"], ["Mo", "Mo Mo Mo"]]:
		var short := { s = _one("s", names[0]) }
		var both := short.merged({ l = _one("l", names[1]) })
		for way: Array in [["/w @%s secret", "whispers", "secret"], ["/volume @%s 50", "volumes", 50]]:
			var line: String = way[0] % names[1]
			var gone := func(left: int) -> Array: return [{}, [names[1] + (" isn't here anymore" if way[1] == "whispers" and left == line.length() else " isn't there anymore")]]
			var place := line.find(names[1])
			# How many letters are there when the longer one leaves: all of them, the name, and less than that. Or they stay.
			for left: int in [line.length(), place + names[1].length(), place + names[1].length() - 1, place + names[0].length() + 1, -1]:
				state.change({ &"players": both, &"chat": [] })
				Ui.game.set(way[1], {})
				ChatTalk.write_to_everyone()
				chat.open()
				await _types(chat, "")
				for i in line.length():
					await _types(chat, line.left(i + 1))
					if i + 1 == left: state.change({ &"players": short })
				_press(KEY_ENTER)
				is_equal([Ui.game.get(way[1]), state.chat.map(func(said: Dictionary) -> String: return said.parts[0].text)] if left >= 0 else Ui.game.get(way[1]), gone.call(left) if left >= 0 else { l = way[2] }, "%s after %d letters" % [line, left])
		# Picked from the list
		for leaves: bool in [false, true]:
			state.change({ &"players": both, &"chat": [] })
			Ui.game.volumes = {}
			chat.open()
			await _types(chat, "")
			await _types(chat, "/volume @" + names[0])
			_press(KEY_DOWN)
			_press(KEY_TAB)
			await process_frame
			if leaves: state.change({ &"players": short })
			await _types(chat, chat._text + "50")
			_press(KEY_ENTER)
			is_equal(Ui.game.volumes, {} if leaves else { l = 50 }, "%s from the list" % names[1])
	chat.open()
	await _types(chat, "")
	state.change({ &"players": before })

# Someone else leads, or someone is taken out, only if the leader says so
func only_leaders() -> void:
	var state := UiState.the
	var before := state.party
	var party := { id = "p", you = "m1", leader = "m2", isPublic = false, members = [_one("m1", "Ada"), _one("m2", "Bee")] }
	for action: String in ["promote", "kick"]:
		var line := "/party %s @Bee" % action
		Ui.game.led.clear()
		state.change({ &"party": party })
		ChatTalk.send(line)
		is_equal([Ui.game.led, state.chat[-1].parts[0].text], [[], Command.ONLY_LEADER], line + " isn't for the others")
		state.change({ &"party": party.merged({ leader = "m1" }, true) })
		ChatTalk.send(line)
		is_equal(Ui.game.led, [action + " m2"], line + " as the leader")
	# Going to them says itself that the leader has nowhere to go
	for one: Array in [[party, ["go"]], [party.merged({ leader = "m1" }, true), ["go"]], [{}, []]]:
		Ui.game.led.clear()
		state.change({ &"party": one[0] })
		ChatTalk.send("/party go")
		is_equal(Ui.game.led, one[1], "/party go, led by %s" % one[0].get("leader"))
	is_equal(state.chat[-1].parts[0].text, Command.NO_PARTY, "without a party there's nobody to go to")
	state.change({ &"party": before })

# A name that another one begins with stays what it is, however often Enter is pressed
func one_word_or_two(chat: ChatBox) -> void:
	var state := UiState.the
	var before := state.players
	state.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Bee"), t = _one("t", "Bee Two") } })
	for line: String in ["/friend @", "/party @"]:
		chat.open()
		await _types(chat, line)
		for i in 2:
			_press(KEY_ENTER)
			await process_frame
	is_equal(Ui.game.asked, ["b", "b"], "asks the one who was picked")
	state.change({ &"players": before })

# Everyone reads what's written only if the player wants that
func held_keys(chat: ChatBox) -> void:
	var state := UiState.the
	var bee := { id = "b", name = "Bee" }
	chat.open()
	state.change({ &"whisper_to": bee })
	await _types(chat, "no")
	_press(KEY_BACKSPACE)
	for i in 3: _press(KEY_BACKSPACE, "", true)
	is_equal([chat._field.text, state.whisper_to], ["", bee], "holding Backspace only takes the text away")
	_press(KEY_BACKSPACE)
	is_equal([chat._field.text, state.whisper_to], ["/w @Bee", {}], "pressing it once more is for whom it was")

# The other names of /w
const WHISPERS: Array[String] = ["whisper", "msg", "tell", "dm", "message", "MSG"]

# A whisper only goes to someone if it's clear who that is: nobody comes first for having whispered last, or for being here
func whispers_to_whom(chat: ChatBox) -> void:
	var state := UiState.the
	var before := [state.players, state.friends, state.last_whisper]
	var friend := func(id: String, called: String, is_online: bool) -> Dictionary: return { id = id, name = called, look = null, player = null, isOnline = is_online, inMenu = false, camp = null, invites = false }
	var bees := { b = _one("b", "Bee"), c = _one("c", "Bee") }
	var whispers := func(line: String, wanted: Dictionary, why: String) -> void:
		Ui.game.whispers = {}
		Ui.game.to_friends = {}
		Ui.game.said.clear()
		chat.open()
		await _types(chat, "")
		for i in line.length(): await _types(chat, line.left(i + 1))
		# The menu takes it when it opens
		chat._field.grab_focus()
		_press(KEY_ENTER)
		is_equal([Ui.game.whispers.merged(Ui.game.to_friends), state.whisper_to], [wanted, {}] if not wanted else [wanted, state.whisper_to], "%s, %s" % [line, why])
		is_equal(Ui.game.said, [], "%s, %s: nobody else reads it" % [line, why])
		await process_frame
		ChatTalk.write_to_everyone()
	state.change({ &"players": bees, &"last_whisper": "c" })
	for line: String in ["/w bee", "/w @bee", "/w bee secret"]: await whispers.call(line, {}, "with two of them")
	for name: String in WHISPERS: await whispers.call("/%s bee secret" % name, {}, "with two of them")
	state.change({ &"players": { b = bees.b }, &"friends": { friends = [friend.call("f", "Bee", true)] }, &"last_whisper": "" })
	for line: String in ["/w bee", "/w bee secret"]: await whispers.call(line, {}, "a stranger here, and a friend elsewhere")
	state.change({ &"friends": { friends = [friend.call("f", "Bee Two", false)] } })
	await whispers.call("/w bee two secret", {}, "a friend who isn't online")
	await whispers.call("/w bee secret", { b = "secret" }, "someone else")
	for name: String in WHISPERS:
		await whispers.call("/%s bee secret" % name, { b = "secret" }, "someone at the camp")
		for line: String in ["/%s", "/%s nobody secret", "/%s@bee secret"]: await whispers.call(line % name, {}, "for nobody")
		# As soon as it's clear who reads it, the field shows that
		await _types(chat, "")
		await _types(chat, "/%s bee" % name)
		_press(KEY_TAB)
		await process_frame
		is_equal([chat._field.text, state.whisper_to.get("id")], ["", "b"], "/%s goes on with a whisper once someone is picked" % name)
		ChatTalk.write_to_everyone()
	# From the menu, where names are enough
	state.change({ &"phase": &"menu", &"players": {}, &"friends": { friends = [friend.call("f", "Bee", true), friend.call("g", "Bee", true)] } })
	ChatTalk.write_to_everyone()
	for name: String in WHISPERS: await whispers.call("/%s bee secret" % name, {}, "two friends")
	state.change({ &"friends": { friends = [friend.call("f", "Bee", true)] } })
	for name: String in WHISPERS: await whispers.call("/%s bee secret" % name, { f = "secret" }, "a friend, from the menu")
	state.change({ &"friends": { friends = [friend.call("f", "Bee", true), friend.call("g", "Bee", true)] } })
	await whispers.call("bee", {}, "two friends")
	await _types(chat, "be")
	await _types(chat, "bee")
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	is_equal(state.whisper_to.get("id"), "f", "until one is picked")
	state.change({ &"whisper_to": {}, &"phase": &"playing", &"players": before[0], &"friends": before[1], &"last_whisper": before[2] })
	await _types(chat, "")

# Names alone don't say which of two it is
func faces(chat: ChatBox) -> void:
	var state := UiState.the
	var before := { &"players": state.players, &"whisper_to": state.whisper_to, &"chat": state.chat }
	var hers := { species = "fox" }
	state.change({ &"players": { b = _one("b", "Bee"), c = _one("c", "Bee").merged({ look = hers }, true) }, &"chat": [
		{ key = 1, from = {}, who = { name = "Bee", player = "c", look = hers }, title = "", parts = [{ text = "Bee", mention = true }, { text = ": Here with you", mention = false }], tone = "", at = Time.get_ticks_msec() },
		{ key = 2, from = {}, who = {}, title = "", parts = [{ text = "It's raining", mention = false }], tone = "", at = Time.get_ticks_msec() },
	] })
	var looks := func() -> Array: return chat.find_children("*", "LookPicture", true, false).map(func(one: LookPicture) -> Dictionary: return one.props.look)
	chat.open()
	await _types(chat, "")
	is_equal(looks.call(), [hers], "the one a line is about")
	state.change({ &"chat": [], &"whisper_to": { id = "c", name = "Bee" } })
	await process_frame
	await process_frame
	is_equal(looks.call(), [hers], "whom the player writes to")
	state.change(before)

# A hug is for someone close by, and nobody has to be blocked twice
func who_comes_first(chat: ChatBox) -> void:
	var before := UiState.the.players
	UiState.the.change({ &"players": { b = _one("b", "Bee"), c = _one("c", "Beetle"), d = _one("d", "Bee") } })
	Ui.game.there = { you = { x = 1.0, z = 0.0 }, others = { b = { x = 50.0, z = 0.0 }, c = { x = 2.0, z = 0.0 }, d = { x = 1.0, z = 3.0 } } }
	Ui.game.relations = { b = "blocked" }
	chat.open()
	for one: Array in [["/hug @Be", ["c", "d", "b"]], ["/pat be", ["c", "d", "b"]], ["/hug @Bee", ["d", "b", "c"]], ["/block @Be", ["c", "d", "b"]], ["/mute @Be", ["b", "c", "d"]], ["@Be", ["b", "c", "d"]]]:
		await _types(chat, one[0])
		is_equal(chat._suggested().map(func(way: Dictionary) -> String: return way.someone.id), one[1], one[0] + " offers them in this order")
	Ui.game.there = {}
	Ui.game.relations = {}
	UiState.the.change({ &"players": before })

# Everyone goes by another id at another camp, and is still the same one if a friendship or the party says so
func another_camp(chat: ChatBox) -> void:
	var state := UiState.the
	var before := { &"players": state.players, &"friends": state.friends, &"party": state.party, &"last_whisper": state.last_whisper, &"whisper_to": state.whisper_to, &"account": state.account }
	var party := func(her: Variant) -> Dictionary: return { id = "p", you = "m1", leader = "m1", isPublic = false, members = [_one("m1", "Ada").merged({ player = null, isOnline = true, inMenu = false, camp = null }), _one("m2", "Bee").merged({ player = her, isOnline = true, inMenu = false, camp = null })] }
	var friends := func(her: Variant) -> Dictionary: return { friends = [{ id = "f", name = "Bee", look = null, player = her, isOnline = true, inMenu = false, camp = null, invites = false, inParty = false, member = null, takesWhispers = true }], asking = [], asked = [], blocked = [], unheard = {}, muted = [] }
	var sends := func(line: String) -> Dictionary:
		Ui.game.whispers = {}
		Ui.game.to_friends = {}
		chat.open()
		await _types(chat, line)
		_press(KEY_ENTER)
		await process_frame
		var got: Dictionary = Ui.game.whispers.merged(Ui.game.to_friends)
		chat.open()
		await _types(chat, "")
		return got
	for tie: String in ["party", "friends", ""]:
		state.change({ &"players": { b = _one("b", "Bee") }, &"party": party.call("b") if tie == "party" else {}, &"friends": friends.call("b") if tie == "friends" else {} })
		Wheels.write_to("b", "Bee")
		state.change({ &"last_whisper": "b" })
		chat.open()
		await _types(chat, "/r begun")
		# There's another one of that name. The server says who is who a moment after they are there, which says nothing until then.
		state.change({ &"players": { x = _one("x", "Bee"), new = _one("new", "Bee") }, &"last_whisper": "" })
		is_equal([state.whisper_to.id, chat._text], ["b", "begun"], "nobody else is taken for them, with " + tie)
		if tie: state.change({ StringName(tie): party.call("new") if tie == "party" else friends.call("new") })
		Ui.game.whispers = {}
		_press(KEY_ENTER)
		await process_frame
		is_equal(Ui.game.whispers, { new = "begun" } if tie else {}, "an answer that was begun, with " + tie)
		chat.open()
		await _types(chat, "")
		is_equal(await sends.call("hi"), { new = "hi" } if tie else {}, "a whisper after going along, with " + tie)
		is_equal(await sends.call("/r hello"), { new = "hello" } if tie else {}, "an answer after going along, with " + tie)
		# Nobody sees them, so nothing says that they are here
		state.change({ &"players": { x = _one("x", "Bee") } })
		if tie: state.change({ StringName(tie): party.call(null) if tie == "party" else friends.call(null) })
		is_equal(await sends.call("still there?"), { f = "still there?" } if tie == "friends" else {}, "nor once they left, with " + tie)
	# Whoever plays after the account ended has nothing to do with them
	state.change({ &"players": { b = _one("b", "Bee") }, &"friends": friends.call("b"), &"account": &"signed-in" })
	state.change({ &"last_whisper": "b" })
	state.change({ &"account": &"guest", &"whisper_to": {}, &"last_whisper": "" })
	is_equal(await sends.call("/r hello"), {}, "nor does a guest answer whom the account knew")
	state.change(before)

# An answer is for whoever had whispered when it was begun
func answers_whom(chat: ChatBox) -> void:
	var state := UiState.the
	var before := [state.players, state.last_whisper]
	var here := { b = _one("b", "Bee"), c = _one("c", "Cat") }
	for word: String in ["/r", "/reply"]:
		state.change({ &"players": here, &"last_whisper": "b" })
		Ui.game.whispers = {}
		chat.open()
		await _types(chat, "")
		await _types(chat, word)
		state.change({ &"last_whisper": "c" })
		await _types(chat, word + " secret")
		is_true("Bee" in _labels(chat) and "Cat" not in _labels(chat), "%s shows whom" % word)
		_press(KEY_ENTER)
		is_equal([Ui.game.whispers, state.whisper_to.get("id")], [{ b = "secret" }, "b"], "%s, while Cat whispers" % word)
		await process_frame
		chat.open()
		await _types(chat, word + " hello")
		_press(KEY_ENTER)
		is_equal(Ui.game.whispers.get("c"), "hello", "the next one is for Cat")
		await process_frame
		# Whoever it was for leaves
		chat.open()
		await _types(chat, word)
		state.change({ &"players": { b = here.b }, &"last_whisper": "b" })
		await _types(chat, word + " secret")
		_press(KEY_ENTER)
		is_equal([Ui.game.whispers.get("b"), chat._text], ["secret", word + " secret"], "nor does Bee get what was for Cat")
		await _types(chat, "/ro")
		await _types(chat, word + " hello")
		_press(KEY_ENTER)
		is_equal(Ui.game.whispers.get("b"), "hello", "until it's begun anew")
		await process_frame
	state.change({ &"last_whisper": "", &"whisper_to": {} })
	ChatTalk.wrote = {}
	chat.open()
	await _types(chat, "/r")
	state.change({ &"last_whisper": "b" })
	await _types(chat, "/r hi")
	_press(KEY_ENTER)
	is_equal(chat._text, "/r hi", "there was nobody to answer")
	state.change({ &"whisper_to": {}, &"players": before[0], &"last_whisper": before[1] })
	await _types(chat, "")

# What was written for one party isn't for the next one, unless the player says so
func another_party(chat: ChatBox) -> void:
	var state := UiState.the
	var before := state.party
	var members := [_one("m1", "Ada"), _one("m2", "Bee")].map(func(one: Dictionary) -> Dictionary: return one.merged({ player = null, isOnline = true, inMenu = true, camp = null }))
	var party := func(id: String) -> Dictionary: return { id = id, you = "m1", leader = "m1", isPublic = false, comesAlong = false, waiting = [], members = members }
	var sends := func(wanted: Array, said: String, about: String) -> void:
		Ui.game.to_party.clear()
		state.change({ &"chat": [] })
		chat._field.grab_focus()
		_press(KEY_ENTER)
		is_equal([Ui.game.to_party, state.chat.map(func(line: Dictionary) -> String: return line.parts[0].text)], [wanted, [said] if said else []], about)
		await process_frame
	for line: String in ["secret", "/pc secret"]:
		chat.open()
		await _types(chat, "")
		state.change({ &"party": party.call("p"), &"to_party": line == "secret", &"whisper_to": {} })
		await _types(chat, line)
		state.change({ &"party": {} })
		await sends.call([], Command.NO_PARTY, line + " for a party that ended")
		state.change({ &"party": party.call("q") })
		await sends.call([], ChatTalk.OTHER_PARTY, "isn't for the next one")
		_press(KEY_ENTER, "", true)
		is_equal(Ui.game.to_party, [], "nor for holding Enter")
		state.change({ &"chat": [] })
		_press(KEY_ENTER)
		for sending: Callable in [chat._on_sent, chat._submit]: for i in 2: sending.call()
		is_equal([Ui.game.to_party, state.chat, chat._text], [[], [], "secret"], "nor for pressing it twice")
		while ChatTalk.is_asking(): await process_frame
		await sends.call(["secret"], "", "until it's sent once more")
		chat.open()
		await _types(chat, line)
		await sends.call(["secret"], "", "and a new line is for the new one")
	chat.open()
	state.change({ &"party": party.call("p") })
	await _types(chat, "hello")
	state.change({ &"party": party.call("q") })
	state.write_to()
	await sends.call(["hello"], "", "as is what's there when the player picks it")
	state.change({ &"party": before, &"to_party": false })
	chat.open()
	await _types(chat, "")

# Whoever sits there next sees neither whom the account wrote to nor what, and what they write goes to nobody by itself
func signed_out(chat: ChatBox) -> void:
	var state := UiState.the
	var before := {}
	for part: StringName in SessionBridge.SAME + SessionBridge.NAMES + [&"players", &"chat", &"camp"]: before[part] = state.get(part)
	var session := Session.new(Storage.new("user://test-chat"), "http://127.0.0.1:1")
	root.add_child(session)
	var bridge := SessionBridge.new(session)
	var bee := { id = "f", name = "Bee", look = null, player = null, isOnline = true }
	session.update({ account = "signed-in", friends = { friends = [bee], asking = [], asked = [], blocked = [] } })
	chat.open()
	state.change({ &"whisper_to": { id = "f", name = "Bee", friend = "f" } })
	await _types(chat, "secret")
	is_true("Bee" in _labels(chat), "writes to a friend in the menu")
	session.update({ account = "guest" })
	await process_frame
	is_equal(["Bee" in _labels(chat), chat._field.text, chat._field.placeholder_text, state.whisper_to, session.whisper_to], [false, "", "Who is it for?", {}, {}], "signed out")
	Ui.game.whispers = {}
	await _types(chat, "hello")
	chat._submit()
	is_equal([chat._text, state.chat[-1].parts[0].text], ["hello", "Pick who that is for first"], "a line for nobody stays")
	await _types(chat, "")
	# At a camp, everyone reads what isn't for anybody. It may also end elsewhere, while they type or between two lines.
	session.camp = { about = Camps.EVERYONES_CAMP, mayChange = false }
	session.update({ phase = "playing" })
	for way: String in ["typing", "a command", "between"]:
		ChatTalk.is_cut_off = false
		Ui.game.said.clear()
		session.update({ account = "signed-in" })
		chat.open()
		state.change({ &"whisper_to": {} if way == "a command" else { id = "f", name = "Bee", friend = "f" } })
		await _types(chat, { "typing": "the sec", "a command": "/w bee the sec", "between": "" }[way])
		if way == "between": chat.close()
		session.update({ account = "guest" })
		await process_frame
		is_equal([chat.is_open, chat._field.text if chat.is_open else ""], [way != "between", ""], "what they type on goes into the chat, " + way)
		chat.open()
		await _types(chat, "ret")
		for i in 2: chat._on_sent()
		is_equal([Ui.game.said, chat._text, state.chat[-1].parts[0].text], [[], "ret", ChatTalk.SIGNED_OUT], "nobody reads the rest, " + way)
		while ChatTalk.is_asking(): await process_frame
		chat._on_sent()
		is_equal(Ui.game.said, ["ret"], "until they want that, " + way)
		chat.open()
		await _types(chat, "hello")
		chat._on_sent()
		is_equal(Ui.game.said, ["ret", "hello"], "and it's asked only once, " + way)
	session.changed.disconnect(bridge._hear)
	state.changed.disconnect(bridge._hear_interface)
	session.free()
	state.change(before)

func _labels(chat: ChatBox) -> Array: return chat.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text.replace("\u00a0", " "))

# Nothing is wrong with a line that has nothing in it yet, neither at a camp nor in the menu
func nothing_sent(chat: ChatBox) -> void:
	var state := UiState.the
	var before := state.friends
	chat.open()
	await _types(chat, "")
	_press(KEY_ENTER)
	state.change({ &"phase": &"menu", &"friends": { friends = [{ id = "f", name = "Moss", look = null, player = null, isOnline = true }] } })
	chat.open()
	state.change({ &"whisper_to": {} })
	is_equal(chat._suggested().size(), 1, "whom to write to shows after an empty line at a camp")
	await _types(chat, "")
	chat._submit()
	is_equal(chat._suggested().size(), 1, "and after one in the menu")
	state.change({ &"phase": &"playing", &"friends": before })
	await process_frame

# With the cursor at the end, as when someone types
func _types(chat: ChatBox, text: String) -> void:
	chat._field.text = text
	chat._field.caret_column = text.length()
	chat._field.text_changed.emit(text)
	await process_frame

# Without a server
class Connected:
	extends PawfireGame
	func is_heard() -> bool: return true

class Says:
	extends UiGame
	var blocked: Array[String] = []
	# To be friends, or into the party
	var asked: Array[String] = []
	var whispers := {}
	func whisper(text: String, id: String) -> void: whispers[id] = text
	var to_friends := {}
	func say_to_friend(text: String, friend: String) -> void: to_friends[friend] = text
	var said: Array[String] = []
	func say(text: String) -> void: said.append(text)
	var there := {}
	func whereabouts() -> Dictionary: return there
	var relations := {}
	func relation_to(id: String) -> String: return relations.get(id, "")
	var to_party: Array[String] = []
	func say_to_party(text: String) -> void: to_party.append(text)
	var volumes := {}
	# Whether the others see that the player writes, whenever that changes
	var writes: Array = []
	func write(on: bool, to: String) -> void: if not writes or writes[-1] != [on, to]: writes.append([on, to])
	# What everyone hears of that isn't a message
	var did: Array[String] = []
	func say_action(text: String) -> void: did.append(text)
	func roll(of: String) -> void: did.append(of)
	func announce(_text: String) -> void: did.append("announce")
	func change_sky(change: Dictionary) -> void: did.append(change.type)
	func set_volume(id: String, percent: int) -> void: volumes[id] = percent
	# What the leader did, and to whom
	var led: Array[String] = []
	func promote_member(id: String) -> bool:
		led.append("promote " + id)
		return true
	func remove_member(id: String) -> bool:
		led.append("kick " + id)
		return true
	func go_to_leader() -> void: led.append("go")
	func has_parties() -> bool: return true
	func ask_player(player: String, _name: String) -> void: asked.append(player)
	func invite_to_party(id: String, _name: String, _look := {}) -> bool:
		asked.append(id)
		return true
	func block_player(player: String, _name: String) -> void: blocked.append(player)
	func add_line(title: String, text: String, tone := "") -> void: UiState.the.change({ &"chat": [{ key = 1, from = {}, who = {}, title = title, parts = [{ text = text, mention = false }], tone = tone, at = Time.get_ticks_msec() }] })

func _one(id: String, called: String) -> Dictionary: return { id = id, name = called, look = UiState.the.look, role = null, number = 0.0 }
