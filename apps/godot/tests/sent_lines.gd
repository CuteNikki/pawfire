extends "res://tests/chat.gd"
# The arrows bring back what was sent before, and whom it was for: a whisper never goes to everyone for having been brought back

const NOBODY_PICKED := { &"whisper_to": {}, &"to_party": false }

var ui: GameUi
var chat: ChatBox

func run() -> void:
	Ui.game = Says.new()
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	for part: Callable in [_goes_through, _keeps_edits, _with_suggestions, _failed, _failed_in_private, _nobody_to_answer, _picked_ones, _in_a_row, _whispers, _whispers_by_command, _parties, _back_to_whom, _picks_meanwhile, _renamed_meanwhile, _picks_the_same, _opened_anew, _isnt_writing, _stays_private, _drafts, _asked_first, _not_there, _seen_before, _same_names, _another_camp, _in_the_menu, _out_of_it, _another_account]:
		await _begin()
		await part.call()
	ui.free()

# Everyone is there again, and nothing was sent yet
func _begin() -> void:
	Ui.game = Says.new()
	chat._sent.clear()
	ChatTalk.wrote = {}
	UiState.the.change({
		&"phase": &"playing", &"you": "me", &"account": &"signed-in", &"players": { me = _one("me", "Ada"), b = _one("b", "Bee"), c = _one("c", "Cat") }, &"last_whisper": "",
		&"friends": {}, &"party": {}, &"party_invites": [],
	}.merged(NOBODY_PICKED))
	chat.open()
	await _types(chat, "")

func _party(id: String) -> Dictionary: return { id = id, you = "m1", leader = "m1", isPublic = false, comesAlong = false, waiting = [], members = [_one("m1", "Ada"), _one("m2", "Bee")].map(func(one: Dictionary) -> Dictionary: return one.merged({ player = null, isOnline = true, inMenu = true, camp = null })) }

func _friend(player: Variant, is_online := true) -> Dictionary: return { friends = [UiExample.friend("f", "Bee", UiExample.bun, { player = player, isOnline = is_online })], asking = [], asked = [], blocked = [] }

func _sends(line: String) -> void:
	chat.open()
	await _types(chat, "")
	await _types(chat, line)
	await _enter()

func _enter() -> void:
	chat.open()
	_press(KEY_ENTER)
	await process_frame
	chat.open()
	await process_frame

# What's in the field after these keys
func _goes(keys: Array) -> String:
	for key: Key in keys:
		_press(key)
		await process_frame
	return chat._field.text if chat.is_open else ""

func _reader() -> String:
	var state := UiState.the
	return state.whisper_to.id if state.whisper_to else "party" if state.to_party else "everyone"

# Everything that anyone read
func _read() -> Array: return [Ui.game.said, Ui.game.whispers, Ui.game.to_friends, Ui.game.to_party]

func _goes_through() -> void:
	is_equal(await _goes([KEY_UP]), "", "nothing was sent yet")
	is_equal(chat._field.has_focus(), true, "and the field is still the one for keys")
	for line: String in ["one", "/volume @Bee 50", "three"]: await _sends(line)
	is_equal(await _goes([KEY_UP]), "three", "the newest one first")
	is_equal(await _goes([KEY_UP]), "/volume @Bee 50", "commands as well")
	is_equal(chat._field.caret_column, "/volume @Bee 50".length(), "with the cursor at the end")
	is_equal(await _goes([KEY_UP, KEY_UP, KEY_UP]), "one", "up to the first one")
	is_equal(await _goes([KEY_DOWN]), "/volume @Bee 50", "and back again")
	is_equal(await _goes([KEY_DOWN, KEY_DOWN, KEY_DOWN]), "", "down to what was there")
	# What's being typed isn't lost, nor where they were in it
	await _types(chat, "hello yu")
	chat._field.caret_column = 7
	is_equal([await _goes([KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN]), chat._field.caret_column], ["hello yu", 7], "what they typed is back")
	is_equal(await _goes([KEY_DOWN]), "hello yu", "and it's the last")
	# Enter sends it as it is
	Ui.game.volumes.clear()
	await _goes([KEY_UP, KEY_UP])
	await _enter()
	is_equal([Ui.game.volumes, chat._text], [{ b = 50 }, ""], "a command from before does the same")
	is_equal(await _goes([KEY_UP]), "/volume @Bee 50", "and is the newest one then")
	for i in SentLines.MOST * 2: await _sends("number %d" % i)
	is_equal(chat._sent._lines.size(), SentLines.MOST, "there's an end to it")
	await _sends("   ")
	is_equal(await _goes([KEY_UP]), "number %d" % (SentLines.MOST * 2 - 1), "nothing isn't a line")

# A line that's changed stays that while they look at others, and is only a new one once it's sent
func _keeps_edits() -> void:
	for line: String in ["one", "two"]: await _sends(line)
	await _goes([KEY_UP])
	await _types(chat, "two more")
	is_equal(await _goes([KEY_UP]), "one", "the one before it")
	is_equal(await _goes([KEY_DOWN]), "two more", "as they left it")
	Ui.game.said.clear()
	await _enter()
	is_equal(Ui.game.said, ["two more"], "and sent it")
	is_equal(await _goes([KEY_UP, KEY_UP]), "two", "which is still what it was")
	# The chat may be closed meanwhile
	chat.close()
	await process_frame
	chat.open()
	await process_frame
	is_equal([chat._field.text, await _goes([KEY_UP]), await _goes([KEY_DOWN, KEY_DOWN, KEY_DOWN])], ["two", "one", ""], "it goes on after opening it again")
	await _goes([KEY_UP])
	chat.open("/")
	is_equal(await _goes([]), "/", "a key that begins a command begins anew")

func _with_suggestions() -> void:
	for line: String in ["/season", "/time night", "hello"]: await _sends(line)
	await _types(chat, "/")
	is_equal([await _goes([KEY_DOWN]), chat._highlighted(chat._suggested())], ["/", 1], "arrows choose among suggestions")
	is_equal([await _goes([KEY_UP]), chat._highlighted(chat._suggested())], ["/", 0], "both ways")
	_press(KEY_ESCAPE)
	await process_frame
	is_equal([chat._suggested().size(), await _goes([KEY_UP])], [0, "hello"], "without them they lead to what was sent")
	is_equal([await _goes([KEY_UP]), chat._suggested().size()], ["/time night", 0], "which has none")
	is_equal(await _goes([KEY_UP]), "/season", "so they go on")
	is_equal([await _goes([KEY_DOWN, KEY_DOWN, KEY_DOWN]), chat._suggested().size()], ["/", 0], "back to what they typed, as it was")
	await _goes([KEY_UP, KEY_UP])
	await _types(chat, "/time ni")
	is_equal(chat._suggested()[0].get("title"), "night", "until they change it")
	# One that goes on with a name would be finished with Enter otherwise
	await _sends("/block @Bee")
	Ui.game.blocked.clear()
	is_equal([await _goes([KEY_UP]), chat._suggested().size()], ["/block @Bee", 0], "nothing to finish")
	await _enter()
	is_equal(Ui.game.blocked, ["b"], "and Enter sends it")

func _failed() -> void:
	await _sends("/block @Dog")
	is_equal([chat._text, await _goes([KEY_UP])], ["/block @Dog", "/block @Dog"], "it's still there to be corrected")
	await _types(chat, "")
	is_equal(await _goes([KEY_UP]), "/block @Dog", "and can be brought back")
	await _sends("hello")
	is_equal(await _goes([KEY_UP, KEY_UP]), "/block @Dog", "also later")
	# Nor is it there twice when they go on from it
	await _sends("/tiem")
	is_equal(await _goes([KEY_UP]), "hello", "the one before the one that's still there")
	await _goes([KEY_UP])
	await _types(chat, "/tme")
	await _enter()
	is_equal([await _goes([KEY_UP]), await _goes([KEY_DOWN, KEY_DOWN])], ["/tiem", ""], "it's the newest one, also after going through them")

# What was only for someone who can't read it isn't there to become a line for everyone
func _failed_in_private() -> void:
	await _sends("hello")
	for line: String in ["/w @Dog hi", "  /w @Dog hi", "/msg dog hi", "/pc hi", "/r hi", "/w @Bee hi"]:
		if "Bee" in line: Ui.game.relations = { b = "blocked" }
		await _sends(line)
		is_equal(chat._text, line, line + " is still there to be corrected")
		await _types(chat, "")
		is_equal([await _goes([KEY_UP]), await _goes([KEY_UP]), await _goes([KEY_DOWN])], ["hello", "hello", ""], line + " can't be brought back")
	# The same if they were picked, and leave
	Ui.game.relations = {}
	_pick(BEE)
	await _types(chat, "secret")
	UiState.the.change({ &"players": { me = _one("me", "Ada"), c = _one("c", "Cat") } })
	await _enter()
	is_equal([chat._text, _reader()], ["secret", "b"], "stays for Bee")
	await _types(chat, "")
	is_equal(chat._sent._lines.map(func(line: Dictionary) -> String: return line.text), ["hello"], "nor is that kept")
	# Other commands are nobody's secret
	await _sends("/tiem")
	await _types(chat, "")
	is_equal(await _goes([KEY_UP]), "/tiem", "but a wrong command is")
	# A whisper that did work is kept, and stays where it is when it fails later
	await _begin()
	await _sends("/w @Bee secret")
	ChatTalk.write_to_everyone()
	await _goes([KEY_UP])
	UiState.the.change({ &"players": { me = _one("me", "Ada"), c = _one("c", "Cat") } })
	await _enter()
	is_equal([await _goes([KEY_DOWN, KEY_UP]), _reader()], ["", "everyone"], "it's gone with Bee")

# Once someone has whispered, there's somebody to answer
func _nobody_to_answer() -> void:
	await _sends("/r hi")
	await _types(chat, "")
	is_equal(await _goes([KEY_UP]), "", "it went to nobody")
	UiState.the.change({ &"last_whisper": "b" })
	await _letters("/r hi")
	await _enter()
	is_equal(_read(), [[], { b = "hi" }, {}, []], "and now there's somebody")

# What a suggestion does at once was sent as well
func _picked_ones() -> void:
	await _types(chat, "/time ni")
	_press(KEY_ENTER)
	await process_frame
	chat.open()
	is_equal(await _goes([KEY_UP]), "/time night", "a time that was picked")
	var lines := {}
	for typed: String in ["/", "/time b", "/weather ", "/season ", "/gamerules day", "/gamerules dayMinutes ", "/dance ", "/emote ", "/wa", "/cook ", "/friend ", "/party ", "/help"]:
		for way in ChatTalk.suggest(typed): if way.has("line"): lines[way.line] = way
	for line: String in lines:
		# Those with something to come are only written, and so aren't sent yet
		is_true(not Commands.read(line, ChatTalk.circle()).has("error") or not lines[line].runs, "'%s' is what was picked" % line)
	is_true(lines.values().any(func(way: Dictionary) -> bool: return way.runs), "some of them are sent at once")

func _in_a_row() -> void:
	for line: String in ["same", "same", "other", "same"]: await _sends(line)
	is_equal([await _goes([KEY_UP]), await _goes([KEY_UP]), await _goes([KEY_UP]), await _goes([KEY_UP])], ["same", "other", "same", "same"], "twice in a row is once")
	ChatTalk.write_to_everyone()
	await _sends("hi")
	UiState.the.change({ &"whisper_to": { id = "b", name = "Bee" } })
	await _sends("hi")
	await _goes([KEY_UP])
	is_equal(_reader(), "b", "but not if it's for someone else")
	await _types(chat, "x")
	is_equal([await _goes([KEY_UP]), _reader()], ["hi", "everyone"], "both are there")

# However a whisper is brought back, only the one it was for reads it
func _whispers() -> void:
	UiState.the.change({ &"whisper_to": { id = "b", name = "Bee" } })
	await _sends("secret")
	ChatTalk.write_to_everyone()
	await _sends("hello")
	is_equal([await _goes([KEY_UP]), _reader()], ["hello", "everyone"], "for everyone")
	is_equal([await _goes([KEY_UP]), _reader(), "Bee" in _labels(chat)], ["secret", "b", true], "only for Bee, which shows")
	is_equal(ChatTalk.who_sees(chat._text), { on = true, to = "b" }, "nor do others see that they write it")
	is_equal([await _goes([KEY_DOWN]), _reader()], ["hello", "everyone"], "the next one is for everyone again")
	is_equal([await _goes([KEY_DOWN]), _reader()], ["", "everyone"], "and so is what they were typing")
	Ui.game.said.clear()
	Ui.game.whispers.clear()
	await _goes([KEY_UP, KEY_UP])
	await _enter()
	is_equal(_read(), [[], { b = "secret" }, {}, []], "only Bee reads it")
	await _goes([KEY_UP])
	await _types(chat, "secret 2")
	await _enter()
	is_equal(_read(), [[], { b = "secret 2" }, {}, []], "also once it's changed")
	# Bee leaves while it's in the field, and before
	await _goes([KEY_UP])
	Ui.game.whispers.clear()
	UiState.the.change({ &"players": { me = _one("me", "Ada"), c = _one("c", "Cat") } })
	await _enter()
	is_equal([_read(), chat._text], [[[], {}, {}, []], "secret 2"], "nobody else gets it")
	await _types(chat, "")
	is_equal(await _goes([KEY_UP]), "hello", "nor is it there without Bee")
	is_equal(await _goes([KEY_UP]), "hello", "none of them")
	# Nor for someone who can't write to Bee
	await _begin()
	UiState.the.change({ &"whisper_to": { id = "b", name = "Bee" } })
	await _sends("secret")
	ChatTalk.write_to_everyone()
	Ui.game.relations = { b = "blocked" }
	is_equal([await _goes([KEY_UP]), _reader()], ["", "everyone"], "Bee is blocked by now")

# The same for commands that whisper, and for what's left of them without the command
func _whispers_by_command() -> void:
	for line: String in ["/w @Bee secret", "/msg bee secret", "/r secret"]:
		await _begin()
		UiState.the.change({ &"last_whisper": "b" })
		await _sends(line)
		ChatTalk.write_to_everyone()
		# Somebody else whispers since then
		UiState.the.change({ &"last_whisper": "c" })
		Ui.game.whispers.clear()
		is_equal([await _goes([KEY_UP]), _reader()], ["secret", "b"], line + " comes back without its beginning")
		is_true("Bee" in _labels(chat) and not "Cat" in _labels(chat), line + " shows whom it's for")
		await _enter()
		is_equal(_read(), [[], { b = "secret" }, {}, []], line + " goes to Bee again")
		ChatTalk.write_to_everyone()
		await _goes([KEY_UP])
		await _types(chat, "secret 2")
		await _enter()
		is_equal(_read(), [[], { b = "secret 2" }, {}, []], line + " that's changed")
		ChatTalk.write_to_everyone()
		is_equal([await _goes([KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN]), _reader()], ["", "everyone"], line + ": back to what they were typing")
		UiState.the.change({ &"players": { me = _one("me", "Ada"), c = _one("c", "Cat") } })
		is_equal(await _goes([KEY_UP]), "", line + " isn't there without Bee")

func _parties() -> void:
	for line: String in ["secret", "/pc secret"]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		if line == "secret": UiState.the.change({ &"to_party": true })
		await _sends(line)
		ChatTalk.write_to_everyone()
		Ui.game.to_party.clear()
		is_equal([await _goes([KEY_UP]), _reader()], ["secret", "party"], line + " for the party")
		await _types(chat, "secret 2")
		await _enter()
		is_equal(_read(), [[], {}, {}, ["secret 2"]], line + " is only for them")
		ChatTalk.write_to_everyone()
		is_equal([await _goes([KEY_UP, KEY_DOWN]), _reader()], ["", "everyone"], line + ": back to everyone")
		for now: Dictionary in [_party("q"), {}]:
			UiState.the.change({ &"party": now })
			is_equal([await _goes([KEY_UP]), _reader()], ["", "everyone"], line + (" isn't for the next party" if now else " isn't for nobody"))
		# The party ends while it's in the field
		UiState.the.change({ &"party": _party("p") })
		await _goes([KEY_UP])
		UiState.the.change({ &"party": _party("q") })
		Ui.game.to_party.clear()
		_press(KEY_ENTER)
		is_equal([_read(), UiState.the.chat[-1].parts[0].text], [[[], {}, {}, []], ChatTalk.OTHER_PARTY], line + " asks first")
		while ChatTalk.is_asking(): await process_frame

# Bringing back what was for everyone doesn't make the next one be for everyone
func _back_to_whom() -> void:
	await _sends("hello")
	for way: Array in [[[KEY_ENTER], ["hello"], "sent"], [[KEY_DOWN], [], "left"]]:
		UiState.the.change({ &"whisper_to": { id = "b", name = "Bee" } })
		Ui.game.said.clear()
		is_equal([await _goes([KEY_UP]), _reader()], ["hello", "everyone"], "it's for everyone")
		await _goes(way[0])
		chat.open()
		is_equal([Ui.game.said, _reader()], [way[1], "b"], "the next one is for Bee again after it was " + way[2])
	await _goes([KEY_UP])
	await _types(chat, "")
	is_equal(_reader(), "b", "also when it's taken away")
	await _goes([KEY_DOWN, KEY_UP])
	UiState.the.change({ &"whisper_to": { id = "c", name = "Cat" } })
	ChatTalk.write_to_everyone()
	await _enter()
	is_equal(_reader(), "everyone", "unless they picked someone else meanwhile")
	# Commands aren't for whoever is picked
	await _sends("/volume @Cat 50")
	UiState.the.change({ &"whisper_to": { id = "b", name = "Bee" } })
	is_equal([await _goes([KEY_UP]), _reader()], ["/volume @Cat 50", "b"], "a command leaves that alone")
	await _enter()
	is_equal(_reader(), "b", "also once it's sent")

const BEE := { id = "b", name = "Bee" }
const CAT := { id = "c", name = "Cat" }

func _pick(one: Dictionary) -> void: UiState.the.change({ &"whisper_to": one, &"to_party": false })

# Whoever is picked while a line from before is in the field is whom they write to after it
func _picks_meanwhile() -> void:
	for line: String in ["hello", "/roll", "/flip"]: await _sends(line)
	_pick(BEE)
	await _goes([KEY_UP])
	_pick(CAT)
	is_equal([await _goes([KEY_UP]), _reader()], ["/roll", "c"], "Cat stays picked at the next command")
	is_equal([await _goes([KEY_UP]), _reader()], ["hello", "everyone"], "the line for everyone still is")
	await _enter()
	is_equal(_reader(), "c", "and Cat is there again after it")
	await _letters("psst")
	await _enter()
	is_equal(_read(), [["hello", "hello"], { c = "psst" }, {}, []], "so the next one is for Cat")
	# Nor does what was picked before come back, if that's everyone now
	_pick(BEE)
	is_equal([await _goes([KEY_UP]), _reader()], ["psst", "c"], "what Cat got")
	ChatTalk.write_to_everyone()
	is_equal([await _goes([KEY_DOWN]), _reader()], ["", "everyone"], "Bee isn't back")

# It's still the same one, also under another name, and that's no reason to forget whom they picked
func _renamed_meanwhile() -> void:
	await _sends("hello")
	_pick(BEE)
	await _sends("psst")
	await _goes([KEY_UP])
	UiState.the.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Beatrice"), c = _one("c", "Cat") } })
	is_equal([await _goes([KEY_UP]), _reader()], ["hello", "everyone"], "a line for everyone")
	await _enter()
	is_equal(UiState.the.whisper_to, { id = "b", name = "Beatrice" }, "Bee is picked again, as they are called now")
	await _letters("secret")
	await _enter()
	is_equal(_read(), [["hello", "hello"], { b = "secret" }, {}, []], "and only they read the next one")
	# Whoever the line in the field is for isn't picked by being renamed
	await _begin()
	await _sends("/w @Bee secret")
	_pick(CAT)
	await _goes([KEY_UP])
	UiState.the.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Beatrice"), c = _one("c", "Cat") } })
	is_equal([await _goes([KEY_DOWN]), _reader()], ["", "c"], "Cat still is")
	# The same at the next camp
	await _begin()
	UiState.the.change({ &"friends": _friend("b") })
	await _sends("hello")
	_pick(ChatTalk.whispered("b", "Bee"))
	await _goes([KEY_UP])
	UiState.the.change({ &"players": { me = _one("me", "Ada"), n = _one("n", "Bee") } })
	UiState.the.change({ &"friends": _friend("n") })
	await _enter()
	is_equal(_reader(), "n", "whoever is a friend goes by another id there")

# A key that opens the chat with something in it, while a line for everyone is in the field
func _opened_anew() -> void:
	await _sends("hello")
	_pick(BEE)
	Ui.game.said.clear()
	is_equal([await _goes([KEY_UP]), _reader()], ["hello", "everyone"], "a line for everyone")
	await _goes([KEY_ESCAPE])
	chat.open("/")
	is_equal([await _goes([]), _reader()], ["/", "b"], "Bee is picked again")
	_press(KEY_BACKSPACE)
	await _letters("secret")
	await _enter()
	is_equal(_read(), [[], { b = "secret" }, {}, []], "and nobody else reads it")

# Nobody writes who only looks at what they sent before
func _isnt_writing() -> void:
	await _letters("hello")
	await _enter()
	_pick(BEE)
	await _letters("psst")
	await _enter()
	Ui.game.writes.clear()
	await _goes([KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_UP])
	is_equal(Ui.game.writes.filter(func(one: Array) -> bool: return one[0]), [], "nobody sees anything")
	await _letters("!")
	is_equal([chat._field.text, Ui.game.writes[-1]], ["psst!", [true, "b"]], "Bee does once something is typed")
	await _goes([KEY_UP])
	is_equal(Ui.game.writes[-1][0], false, "until they look further")

# Whoever sends a whisper from before goes on writing to the same one, though everyone was picked before it
func _stays_private() -> void:
	await _sends("/w @Bee secret")
	for empties: bool in [false, true]:
		ChatTalk.write_to_everyone()
		is_equal([await _goes([KEY_UP]), _reader()], ["secret", "b"], "a whisper from before")
		if empties: for i in "secret".length(): _press(KEY_BACKSPACE)
		else: await _enter()
		await process_frame
		is_equal([chat._field.text, _reader()], ["", "b"], "the next one is for Bee too, %s" % ("with nothing left of it" if empties else "once it's sent"))

# What they were typing is as it was, and for whom it was, whatever happens while they look at other lines
func _drafts() -> void:
	# The party that it's for is another one by then
	await _sends("hello")
	UiState.the.change({ &"party": _party("p"), &"to_party": true })
	await _letters("a draft")
	await _goes([KEY_UP])
	UiState.the.change({ &"party": _party("q") })
	is_equal([await _goes([KEY_DOWN]), _reader()], ["a draft", "party"], "what they were typing")
	Ui.game.said.clear()
	_press(KEY_ENTER)
	await process_frame
	is_equal([_read(), UiState.the.chat[-1].parts[0].text], [[[], {}, {}, []], ChatTalk.OTHER_PARTY], "it's still for the party before")
	while ChatTalk.is_asking(): await process_frame
	# Whoever it's for goes to another camp with them
	await _begin()
	UiState.the.change({ &"friends": _friend("b") })
	await _sends("hello")
	_pick(ChatTalk.whispered("b", "Bee"))
	await _letters("a draft")
	await _goes([KEY_UP])
	UiState.the.change({ &"players": { me = _one("me", "Ada"), n = _one("n", "Bee") } })
	UiState.the.change({ &"friends": _friend("n") })
	is_equal([await _goes([KEY_DOWN]), _reader()], ["a draft", "n"], "Bee has another id there")
	# Someone else is picked for the same words
	await _begin()
	await _sends("hello")
	await _letters("a draft")
	await _goes([KEY_UP, KEY_DOWN])
	_pick(CAT)
	is_equal([await _goes([KEY_UP, KEY_DOWN]), _reader()], ["a draft", "c"], "it's for Cat now")
	# Somebody else whispers since an answer was begun
	await _begin()
	await _sends("hello")
	UiState.the.change({ &"last_whisper": "b" })
	await _letters("/r")
	await _goes([KEY_ESCAPE, KEY_UP])
	UiState.the.change({ &"last_whisper": "c" })
	is_equal(await _goes([KEY_DOWN]), "/r", "the answer that was begun")
	await _letters(" psst")
	is_equal([chat._field.text, _reader()], ["psst", "b"], "is still for Bee")

# A line that they are asked about first wasn't sent yet
func _asked_first() -> void:
	UiState.the.change({ &"party": _party("p"), &"to_party": true })
	await _letters("secret")
	UiState.the.change({ &"party": _party("q") })
	_press(KEY_ENTER)
	await process_frame
	is_equal([chat._text, chat._sent._lines], ["secret", []], "it's only in the field")
	while ChatTalk.is_asking(): await process_frame
	# The same if they were writing for an account that's gone by now
	await _begin()
	ChatTalk.is_cut_off = true
	await _letters("the rest")
	_press(KEY_ENTER)
	await process_frame
	is_equal([_read(), chat._text, chat._sent._lines], [[[], {}, {}, []], "the rest", []], "nor is that sent")
	while ChatTalk.is_asking(): await process_frame

# Lines for those who can't read them now aren't there
func _not_there() -> void:
	UiState.the.change({ &"friends": _friend(null), &"players": { me = _one("me", "Ada") } })
	await _sends("/w @Bee secret")
	ChatTalk.write_to_everyone()
	is_equal(await _goes([KEY_UP, KEY_DOWN]), "", "it's there")
	UiState.the.change({ &"friends": _friend(null, false) })
	is_equal([await _goes([KEY_UP]), _reader()], ["", "everyone"], "a friend who isn't online anymore")
	# Friends are blocked by another id than those at the camp
	await _begin()
	UiState.the.change({ &"friends": _friend("b") })
	await _sends("/w @Bee secret")
	ChatTalk.write_to_everyone()
	Ui.game.relations = { f = "blocked" }
	is_equal([await _goes([KEY_UP]), _reader()], ["", "everyone"], "a friend who is blocked")

# Someone with a longer name was there when it was typed
func _seen_before() -> void:
	var bee := { me = _one("me", "Ada"), b = _one("b", "Bee") }
	var two := { t = _one("t", "Bee Two"), u = _one("u", "Bee Two") }
	UiState.the.change({ &"players": bee.merged(two) })
	await _letters("/pat @Bee T")
	UiState.the.change({ &"players": bee })
	await _letters("wo")
	await _enter()
	await _types(chat, "")
	is_equal(await _goes([KEY_UP]), "/pat @Bee Two", "for someone who has just left")
	UiState.the.change({ &"chat": [] })
	await _enter()
	is_equal(UiState.the.chat.map(func(line: Dictionary) -> String: return line.parts[0].text), ["Bee Two isn't there anymore"], "and it's not about Bee")
	# They leave while a whisper to them is typed
	await _begin()
	ChatTalk.seen = []
	UiState.the.change({ &"players": bee.merged(two) })
	await _letters("/w @Bee T")
	UiState.the.change({ &"players": bee })
	await _letters("wo secret")
	is_equal([chat._field.text, _reader()], ["/w @Bee Two secret", "everyone"], "Bee isn't meant")
	await _enter()
	is_equal(_read(), [[], {}, {}, []], "and nobody reads it")

# Whom a line from before is for can be picked on purpose
func _picks_the_same() -> void:
	for way: String in ["/pc ", "/pc", "/pc without a list", "/w @Bee ", "/w @Bee"]:
		await _begin()
		UiState.the.change({ &"party": _party("p"), &"to_party": way.begins_with("/pc") })
		if way.begins_with("/w"): _pick(BEE)
		await _sends("before")
		_pick(CAT)
		is_equal([await _goes([KEY_UP]), _reader()], ["before", "party" if way.begins_with("/pc") else "b"], "a line from before")
		chat._field.select_all()
		await _letters(way.trim_suffix(" without a list"))
		if way.ends_with("list"): _press(KEY_ESCAPE)
		if not way.ends_with(" "): await _enter()
		await _letters("secret")
		Ui.game.whispers.clear()
		Ui.game.to_party.clear()
		await _enter()
		is_equal(_read(), [[], {}, {}, ["secret"]] if way.begins_with("/pc") else [[], { b = "secret" }, {}, []], "'%s' over it, and not Cat again" % way)

# As someone types, a frame for each letter
func _letters(text: String, waits := true) -> void:
	for letter in text:
		_press(KEY_NONE, letter)
		if waits: await process_frame

# Somebody else may have the name by now
func _same_names() -> void:
	for line: String in ["/w @Bee secret", "/block @Bee", "/volume @Bee 50"]:
		await _begin()
		await _sends(line)
		ChatTalk.write_to_everyone()
		var others := { me = _one("me", "Ada"), x = _one("x", "Bee") }
		# Bee is called something else, or gone
		for there: Dictionary in [others.merged({ b = _one("b", "Bea") }), others]:
			for what: String in ["whispers", "blocked", "volumes"]: Ui.game.get(what).clear()
			UiState.the.change({ &"players": there })
			await _types(chat, "")
			await _goes([KEY_UP])
			await _enter()
			# It's still Bee, whatever they are called
			var whispers := { b = "secret" } if line.begins_with("/w") and there.has("b") else {}
			is_equal([_read(), Ui.game.blocked, Ui.game.volumes], [[[], whispers, {}, []], [], {}], "%s isn't about another Bee, with %d there" % [line, there.size()])

# Whoever is a friend is still the same one anywhere
func _another_camp() -> void:
	for tie: String in ["friend", ""]:
		await _begin()
		if tie: UiState.the.change({ &"friends": _friend("b") })
		await _sends("/w @Bee secret")
		ChatTalk.write_to_everyone()
		UiState.the.change({ &"players": { me2 = _one("me2", "Ada"), n = _one("n", "Bee") }, &"you": "me2" })
		if tie: UiState.the.change({ &"friends": _friend("n") })
		Ui.game.whispers.clear()
		is_equal([await _goes([KEY_UP]), _reader()], ["secret", "n"] if tie else ["", "everyone"], "at the next camp, %s" % (tie if tie else "a stranger"))
		await _enter()
		is_equal(Ui.game.whispers, { n = "secret" } if tie else {}, "and who gets it")

func _in_the_menu() -> void:
	UiState.the.change({ &"friends": _friend(null), &"players": { me = _one("me", "Ada") } })
	await _sends("hello")
	await _sends("/w @Bee secret")
	UiState.the.change({ &"phase": &"menu", &"players": {} }.merged(NOBODY_PICKED))
	chat.open()
	ChatTalk.write_to_everyone()
	await _types(chat, "")
	is_equal(chat._suggested().size() > 0, true, "there's a list of whom to write to")
	Ui.game.whispers.clear()
	is_equal([await _goes([KEY_UP]), _reader()], ["secret", "f"], "what was sent to a friend")
	is_equal(await _goes([KEY_UP]), "secret", "but not to a camp, where they aren't anymore")
	is_equal([await _goes([KEY_DOWN]), chat._suggested().size() > 0], ["", true], "and the list is back")
	await _goes([KEY_DOWN, KEY_ENTER])
	is_equal(_reader(), "f", "down is the way into the list")
	ChatTalk.write_to_everyone()
	# Nobody was picked, so nobody knows whom it's for
	await _types(chat, "whom for?")
	chat._submit()
	await _types(chat, "")
	is_equal(await _goes([KEY_UP]), "secret", "what's for nobody yet isn't sent")

# Down leads out of the field to the rest of the menu, also after looking at what was sent before
func _out_of_it() -> void:
	await _sends("/help")
	UiState.the.change({ &"phase": &"menu", &"players": {} }.merged(NOBODY_PICKED))
	await process_frame
	chat.open()
	for i in 2: await process_frame
	is_equal(chat._suggested(), [], "nobody is there to pick")
	# A key that the chat has no use for is the menu's, which knows what's below
	is_equal(chat._go(1, [], -1), false, "without looking at any lines")
	is_equal([await _goes([KEY_UP, KEY_UP]), chat._field.has_focus()], ["/help", true], "up stays among the lines")
	is_equal(await _goes([KEY_DOWN]), "", "back to nothing")
	is_equal(chat._go(1, [], -1), false, "and then on")
	chat.go_on()
	is_equal(await _goes([KEY_UP]), "/help", "they are still there")

func _another_account() -> void:
	for next: StringName in [&"guest", &"signed-in"]:
		UiState.the.change({ &"account": &"signed-in" if next == &"guest" else &"guest" })
		await _sends("hello")
		await _goes([KEY_UP])
		UiState.the.change({ &"account": next })
		await process_frame
		await _types(chat, "")
		is_equal([await _goes([KEY_UP]), chat._sent._lines, chat._sent._walk], ["", [], []], "nothing is left for a %s" % next)
		ChatTalk.is_cut_off = false
