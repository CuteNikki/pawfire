extends "res://tests/sent_lines.gd"
# Whoever a line such as "/w @name hello" is for is picked as soon as that's clear, so that the field only has the message, and there's no
# moment in which everyone could read it

func run() -> void:
	Ui.game = Says.new()
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	for part: Callable in [_by_keys, _picks, _pastes, _waits, _in_the_middle, _party_and_answers, _who_is_not_there, _comes_back, _taken_back, _another_party, _slashes, _on_a_phone, _at_once]:
		await _begin()
		await part.call()
	ui.free()

func _now() -> Array: return [chat._field.text, _reader()]

func _by_keys() -> void:
	for start: String in ["/w @Bee", "/w bee", "/whisper @Bee", "/MSG @bee", "/tell bee", "/dm @Bee", "/message  @Bee"]:
		await _begin()
		await _letters(start)
		is_equal(_now(), [start, "everyone"], start + " may still go on")
		await _letters(" ")
		is_equal(_now(), ["", "b"], start + " and a space")
		is_true("Bee" in _labels(chat), start + ": it shows whom")
		await _letters("hi there")
		await _enter()
		is_equal(_read(), [[], { b = "hi there" }, {}, []], start + ": only Bee reads it")
		is_equal(_reader(), "b", start + ": and the next one, too")
		# Back to everyone
		_press(KEY_BACKSPACE)
		is_equal(_now(), ["/w @Bee", "everyone"], start + ": until they take the name away as well")
		for i in "/w @Bee".length(): _press(KEY_BACKSPACE)
		await _letters("hello")
		await _enter()
		is_equal([Ui.game.said, _reader()], [["hello"], "everyone"], start + ": and then it's for everyone")

# From the list, with each way there is
func _picks() -> void:
	for key: Key in [KEY_ENTER, KEY_TAB]:
		await _begin()
		await _letters("/w ")
		is_equal(chat._suggested().size(), 2, "both are there to pick from")
		await _letters("@")
		_press(KEY_DOWN)
		await process_frame
		_press(key)
		await process_frame
		is_equal(_now(), ["", "c"], "picks the second one with %s" % OS.get_keycode_string(key))
	await _begin()
	await _letters("/w @B")
	var row: UiButton = chat.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return "Suggestion" in one.theme_type_variation)[0]
	row.pressed.emit()
	await process_frame
	is_equal(_now(), ["", "b"], "with a click")
	await _letters("hi")
	await _enter()
	is_equal(_read(), [[], { b = "hi" }, {}, []], "and writes to them")
	# Those that need no name
	for way: Array in [["/pc", KEY_ENTER, "party"], ["/party", KEY_DOWN, "party"], ["/rep", KEY_TAB, "c"]]:
		await _begin()
		UiState.the.change({ &"party": _party("p"), &"last_whisper": "c" })
		await _letters(way[0])
		_press(way[1])
		if way[1] == KEY_DOWN: _press(KEY_ENTER)
		await process_frame
		is_equal(_now(), ["", way[2]], way[0] + " from the list")

func _pastes() -> void:
	await _types(chat, "/w @Bee  hello  you ")
	is_equal([_now(), chat._field.caret_column], [["hello  you ", "b"], "hello  you ".length()], "all of it at once")
	await _begin()
	chat._field.text = "/w @Bee hello"
	chat._field.caret_column = "/w @Bee he".length()
	chat._field.text_changed.emit(chat._field.text)
	is_equal([_now(), chat._field.caret_column], [["hello", "b"], 2], "the cursor stays where it was in the message")

# Someone else could still be meant
func _waits() -> void:
	UiState.the.change({ &"players": { m = _one("m", "Mo"), n = _one("n", "Mo Mo"), b = _one("b", "Bee"), c = _one("c", "Bee") } })
	await _letters("/w Mo ")
	is_equal(_now(), ["/w Mo ", "everyone"], "there's a Mo Mo")
	await _letters("h")
	is_equal(_now(), ["h", "m"], "who isn't meant")
	await _begin_with_two()
	await _letters("/w Mo Mo ")
	is_equal(_now(), ["", "n"], "the longer one")
	await _begin_with_two()
	await _letters("/w @Bee hi")
	is_equal(_now(), ["/w @Bee hi", "everyone"], "two of them have that name")
	await _enter()
	is_equal([_read(), chat._text], [[[], {}, {}, []], "/w @Bee hi"], "so it goes to nobody")
	await _begin_with_two()
	await _letters("/w @Bee")
	for i in 2:
		_press(KEY_DOWN)
		await process_frame
	await _letters(" ")
	is_equal(_now(), ["", "c"], "unless one of them was picked")
	# A friend who isn't online may be meant as well
	await _begin()
	UiState.the.change({ &"friends": { friends = [UiExample.friend("f", "Bee Two", UiExample.bun, { isOnline = false })], asking = [], asked = [], blocked = [] } })
	await _letters("/w bee ")
	is_equal(_now(), ["/w bee ", "everyone"], "a friend with a longer name")
	await _letters("two hi")
	is_equal(_now(), ["/w bee two hi", "everyone"], "who can't be written to")

func _begin_with_two() -> void:
	await _begin()
	UiState.the.change({ &"players": { m = _one("m", "Mo"), n = _one("n", "Mo Mo"), b = _one("b", "Bee"), c = _one("c", "Bee") } })

# Nobody is picked while the cursor is still in the name, or before it
func _in_the_middle() -> void:
	for at: int in ["/w @Dog hi".length() - 3, 1]:
		await _begin()
		await _letters("/w @Dog hi")
		is_equal(chat._field.text, "/w @Dog hi", "nobody has that name")
		var line := "/w @Cat hi" if at > 1 else "/w @Dog hi"
		chat._field.text = line
		chat._field.caret_column = at
		chat._field.text_changed.emit(line)
		await process_frame
		is_equal(_now(), [line, "everyone"], "nothing moves with the cursor at %d" % at)
	await _begin()
	chat._field.text = "/w @Cat hi"
	chat._field.caret_column = "/w @Cat".length()
	chat._field.text_changed.emit(chat._field.text)
	is_equal(_now(), ["/w @Cat hi", "everyone"], "nor right behind the name")
	await _enter()
	is_equal(_read(), [[], { c = "hi" }, {}, []], "Enter sends it to them all the same")

func _party_and_answers() -> void:
	for word: String in ["/pc", "/partychat", "/PC"]:
		await _begin()
		await _letters(word + " ")
		is_equal(_now(), [word + " ", "everyone"], word + " without a party")
		await _enter()
		is_equal(chat._text, word + " ", word + " says so")
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		await _letters(word + " ")
		is_equal(_now(), ["", "party"], word)
		await _letters("hi")
		await _enter()
		is_equal(_read(), [[], {}, {}, ["hi"]], word + " only for the party")
		is_equal(_reader(), "party", word + ": and it stays that")
	for word: String in ["/r", "/reply"]:
		await _begin()
		await _letters(word + " hi")
		is_equal(_now(), [word + " hi", "everyone"], word + " to nobody")
		await _begin()
		UiState.the.change({ &"last_whisper": "c" })
		await _letters(word + " ")
		is_equal(_now(), ["", "c"], word)
		UiState.the.change({ &"last_whisper": "b" })
		await _letters("hi")
		await _enter()
		is_equal(_read(), [[], { c = "hi" }, {}, []], word + " goes to who it was then")

func _who_is_not_there() -> void:
	Ui.game.relations = { b = "blocked" }
	await _letters("/w @Bee hi")
	is_equal(_now(), ["/w @Bee hi", "everyone"], "nobody writes to those they blocked")
	await _enter()
	is_equal([_read(), chat._text], [[[], {}, {}, []], "/w @Bee hi"], "and the line stays")
	# Whoever leaves after being picked
	await _begin()
	await _letters("/w @Bee hi")
	UiState.the.change({ &"players": { me = _one("me", "Ada") } })
	await _enter()
	is_equal([_read(), _now()], [[[], {}, {}, []], ["hi", "b"]], "it stays for them, and goes to nobody else")

func _comes_back() -> void:
	await _letters("/w @Bee one")
	await _enter()
	ChatTalk.write_to_everyone()
	# With the cursor in front, it's sent as it's typed
	chat._field.text = "/w @Cat two"
	chat._field.caret_column = 0
	chat._field.text_changed.emit(chat._field.text)
	await _enter()
	ChatTalk.write_to_everyone()
	await _letters("/w @Dog three")
	await _enter()
	await _types(chat, "")
	is_equal([await _goes([KEY_UP]), _reader()], ["two", "c"], "what failed isn't there, and the rest only has its message")
	is_equal([await _goes([KEY_UP]), _reader()], ["one", "b"], "and whom it was for")
	# Picking someone isn't something that was sent
	await _begin()
	for line: String in ["/w @Bee", "/pc"]: await _sends(line)
	is_equal(chat._sent._lines.filter(func(line: Dictionary) -> bool: return line.has("to") and not line.text), [], "nothing is left of a line without a message")

# Whoever only wanted a wrong letter gone presses Backspace once more than they needed to, and still writes to the same one
func _taken_back() -> void:
	for way: String in ["/w @Bee ", "/pc ", "picked", "picked party", "/w @B"]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		if way == "picked": UiState.the.write_to(BEE)
		elif way == "picked party": UiState.the.write_to()
		else: await _letters(way)
		if way == "/w @B":
			_press(KEY_TAB)
			await process_frame
		var is_party := "p" in way.trim_prefix("picked")
		await _letters("x")
		for i in 2: _press(KEY_BACKSPACE)
		await process_frame
		is_equal([_now(), chat._field.caret_column], [["/pc" if is_party else "/w @Bee", "everyone"], 3 if is_party else 7], "'%s' is written out" % way)
		await _letters(" secret")
		is_equal(_now(), ["secret", "party" if is_party else "b"], "'%s' is for the same ones" % way)
		await _enter()
		is_equal(_read(), [[], {}, {}, ["secret"]] if is_party else [[], { b = "secret" }, {}, []], "'%s', and nobody else reads it" % way)
	# The second one of those with the same name, and nobody else once they are gone
	for leaves: bool in [false, true]:
		await _begin_with_two()
		UiState.the.write_to({ id = "c", name = "Bee" })
		await process_frame
		_press(KEY_BACKSPACE)
		await process_frame
		if leaves: UiState.the.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Bee") } })
		await _letters(" secret")
		await _enter()
		is_equal(_read(), [[], {} if leaves else { c = "secret" }, {}, []], "it's the same Bee, %s" % ("who left" if leaves else "of two"))
	# A friend, from the menu
	await _begin()
	UiState.the.change({ &"friends": _friend(null), &"phase": &"menu", &"players": {} })
	chat.open()
	await process_frame
	UiState.the.change({ &"whisper_to": { id = "f", name = "Bee", friend = "f" }, &"to_party": false })
	_press(KEY_BACKSPACE)
	await _letters(" secret")
	await _enter()
	is_equal(_read(), [[], {}, { f = "secret" }, []], "a friend, from the menu")
	# The chat stays open there
	await _letters("/he")
	is_equal([chat.is_open, chat._suggested().size()], [true, 1], "and the next line can be a command")

# A party that they come into between /pc and the message isn't the one it's for
func _another_party() -> void:
	for way: String in ["/pc ", "/pc", "/pc without a list"]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		await _letters(way.trim_suffix(" without a list"))
		if way.ends_with("list"): _press(KEY_ESCAPE)
		if not way.ends_with(" "): await _enter()
		is_equal(_now(), ["", "party"], "'%s' is for the party" % way)
		UiState.the.change({ &"party": _party("q") })
		await _letters("secret")
		_press(KEY_ENTER)
		await process_frame
		is_equal([_read(), chat._text, UiState.the.chat[-1].parts[0].text], [[[], {}, {}, []], "secret", ChatTalk.OTHER_PARTY], "'%s' asks before the next one reads it" % way)
		while ChatTalk.is_asking(): await process_frame
		await _enter()
		is_equal(_read(), [[], {}, {}, ["secret"]], "'%s', until it's sent once more" % way)
		# What's picked in the new one is for the new one
		UiState.the.change({ &"party": _party("p") })
		ChatTalk.write_to_everyone()
		await _letters("/pc ")
		ChatTalk.write_to_everyone()
		UiState.the.change({ &"party": _party("q") })
		UiState.the.write_to()
		await _letters("hello")
		await _enter()
		is_equal(Ui.game.to_party, ["secret", "hello"], "'%s' asks nothing about the party they are in" % way)

# What comes after whom it's for is what someone says, also if it would be a command by itself
func _slashes() -> void:
	for line: String in ["/w @Bee ", "/r ", "/pc "]:
		for message: String in ["/me loves you", "/roll", "/time night", "/w @Cat hi", "/nope"]:
			await _begin()
			UiState.the.change({ &"last_whisper": "b", &"party": _party("p") })
			var reader := "party" if line == "/pc " else "b"
			var wanted := [[], {}, {}, [message]] if reader == "party" else [[], { b = message }, {}, []]
			await _letters(line + message)
			is_equal([_now(), chat._suggested().size()], [[message, reader], 0], "%s%s is only something to say" % [line, message])
			is_equal(ChatTalk.who_sees(chat._text).to, "b" if reader == "b" else "", "which others don't see")
			await _enter()
			is_equal([_read(), Ui.game.did], [wanted, []], "%s%s: nobody else hears of it" % [line, message])
			# The same when it's brought back, and changed
			ChatTalk.write_to_everyone()
			is_equal([await _goes([KEY_UP]), _reader(), chat._suggested().size()], [message, reader, 0], line + " is brought back with " + message)
			await _letters("!")
			await _enter()
			is_equal([_read(), Ui.game.did], [[[], {}, {}, [message, message + "!"]] if reader == "party" else [[], { b = message + "!" }, {}, []], []], message + " still is")
			# The next line is another one
			await _letters("/ro")
			is_equal(chat._suggested().size(), 1, "commands are there again after it's sent")
	# Picked from the list, with Enter after the name, and pasted
	for way: Array in [["/w @B", KEY_TAB], ["/w @Bee", KEY_ENTER], ["/w @Bee /roll", KEY_NONE]]:
		await _begin()
		if way[1] == KEY_NONE: await _types(chat, way[0])
		else:
			await _letters(way[0])
			_press(way[1])
			await process_frame
			await _letters("/roll")
		is_equal(_now(), ["/roll", "b"], "%s, then %s" % [way[0], OS.get_keycode_string(way[1])])
		await _enter()
		is_equal([_read(), Ui.game.did], [[[], { b = "/roll" }, {}, []], []], "%s: only Bee reads it" % way[0])
	# Not for those who begin anew, nor once it's for someone else
	await _begin()
	await _letters("/w @Bee hi")
	await _goes([KEY_ESCAPE])
	chat.open("/")
	await _letters("ro")
	is_equal(chat._suggested().size(), 1, "a command in place of a message")
	await _begin()
	await _letters("/w @Bee ")
	chat.close()
	await process_frame
	chat.open("/")
	await _letters("ro")
	is_equal(chat._suggested().size(), 1, "a key that begins a command")
	await _begin()
	await _letters("/w @Bee ")
	chat.close()
	await process_frame
	chat.open()
	await _letters("/ro")
	is_equal(chat._suggested().size(), 1, "nor after the chat was closed with nothing in it")
	await _begin()
	await _letters("/w @Bee /ro")
	ChatTalk.write_to_everyone()
	await process_frame
	is_equal(chat._suggested().size(), 1, "it's for nobody anymore")
	# Names can still be in it
	await _begin()
	await _letters("/w @Bee /me and @C")
	is_equal(chat._suggested().map(func(one: Dictionary) -> String: return one.kind), ["mention"], "whoever is mentioned")

# The page of a phone has the field, and only hears a little later that something was taken out of it
func _on_a_phone() -> void:
	var page := func(text: String, what := "text") -> void: PhoneFields._change(chat._field, what, text, text.length())
	for line: String in ["/w @Bee ", "/pc "]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		page.call(line)
		page.call(line + "/")
		page.call(line + "/me")
		await process_frame
		is_equal(chat._field.text, "/me", line + " is taken out again")
		page.call("/me too")
		page.call("/me too", "sent")
		await process_frame
		is_equal([_read(), Ui.game.did], [[[], {}, {}, ["/me too"]] if line == "/pc " else [[], { b = "/me too" }, {}, []], []], line + " is for whom it was")

# All keys within the same frame, as when the game has just stopped for a moment
func _at_once() -> void:
	for line: String in ["/w @Bee secret", "/w bee secret", "/r secret", "/pc secret"]:
		for before: int in line.length() + 1:
			await _begin()
			UiState.the.change({ &"last_whisper": "b", &"party": _party("p") })
			_letters(line.left(before), false)
			_press(KEY_ENTER)
			await process_frame
			is_equal(Ui.game.said, [], "%s, with Enter after %d letters: everyone reads nothing" % [line, before])
			if before == line.length(): is_equal(Ui.game.whispers.values() + Ui.game.to_party, ["secret"], line + ": and it's sent")
