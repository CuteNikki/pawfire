extends "res://tests/sent_lines.gd"
# Whoever a line such as "/w @name hello" is for is picked as soon as that's clear, so that the field only has the message, and there's no
# moment in which everyone could read it

func run() -> void:
	Ui.game = Says.new()
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	for part: Callable in [_by_keys, _picks, _pastes, _waits, _in_the_middle, _party_and_answers, _who_is_not_there, _comes_back, _taken_back, _another_party, _slashes, _on_a_phone, _few_fit, _at_once]:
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
	ChatTalk.pick({ id = "f", name = "Bee", friend = "f" })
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

# What comes after whom it's for is a line like any other: what everyone would read isn't sent, and all else does what it always does
func _slashes() -> void:
	for line: String in ["/w @Bee ", "/r ", "/pc "]:
		var reader := "party" if line == "/pc " else "b"
		for message: String in ["/me loves you", "/roll", "/dice", "/flip"]:
			await _begin()
			UiState.the.change({ &"last_whisper": "b", &"party": _party("p") })
			await _letters(line)
			await _types(chat, message)
			is_equal(_now(), [message, reader], line + message + " is for whoever that was")
			is_equal(ChatTalk.who_sees(chat._text).on, false, "which others don't see")
			await _enter()
			is_equal([_read(), Ui.game.did, _now()], [[[], {}, {}, []], [], [message, reader]], line + message + " isn't sent to everyone")
			is_equal(UiState.the.chat[-1].parts[0].text, Commands.EVERYONE_READS, "and it says why")
			await _types(chat, "")
			is_equal(chat._sent._lines, [], "nor can it come back once somebody else is picked")
			# The player says that it's for everyone
			await _types(chat, message)
			ChatTalk.write_to_everyone()
			await _enter()
			is_equal(Ui.game.did.size(), 1, message + " is sent to everyone if they want that")
		await _begin()
		UiState.the.change({ &"last_whisper": "b", &"party": _party("p") })
		await _letters(line + "/volume @Cat 50")
		await _enter()
		is_equal([Ui.game.volumes, _reader()], [{ c = 50 }, reader], line + "leaves other commands alone")
		await _letters("/w @Cat hi")
		await _enter()
		is_equal(_read(), [[], { c = "hi" }, {}, []], line + "and then someone else")
	# All of it at once is the same as one letter after the other: whoever it's for is picked, and nobody hears what everyone would
	for line: String in ["/w @Bee /me loves you", "/pc /roll"]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		await _types(chat, line)
		var now := ["/" + line.get_slice(" /", 1), "party" if "pc" in line else "b"]
		is_equal(_now(), now, line + " is for them")
		await _enter()
		is_equal([_read(), Ui.game.did, _now()], [[[], {}, {}, []], [], now], line + " isn't sent, and stays")
		is_equal(chat._suggested(), [], "nor suggested")
		await _types(chat, "")
		is_equal(await _goes([KEY_UP]), "", line + " isn't kept")
		# The same if it's sent before they could be picked, as the cursor is still in the name
		ChatTalk.write_to_everyone()
		chat._text = line
		await _enter()
		is_equal([_read(), Ui.game.did, _now()], [[[], {}, {}, []], [], now], line + " isn't sent in one go either")
		chat._text = line.get_slice(" /", 0) + " /volume @Cat 50"
		ChatTalk.write_to_everyone()
		await _enter()
		is_equal([_read(), Ui.game.volumes, _now()], [[[], {}, {}, []], { c = 50 }, ["", now[1]]], "but other commands work")
		ChatTalk.write_to_everyone()
		is_equal([await _goes([KEY_UP]), _reader()], ["/volume @Cat 50", "everyone"], "and come back as the commands they are, for nobody")
	# Names can be in a message
	await _begin()
	await _types(chat, "/w @Bee you and @C")
	is_equal(chat._suggested().map(func(one: Dictionary) -> bool: return one.get("is_mention", false)), [true], "whoever is mentioned")

# The page of a phone has the field, and only hears a little later that something was taken out of it
func _on_a_phone() -> void:
	var page := func(text: String, what := "text") -> void: PhoneFields._change(chat._field, what, text, text.length())
	for line: String in ["/w @Bee ", "/pc "]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		page.call(line)
		page.call(line + "h")
		is_equal(chat._field.text, "h", line + "is taken out again")
		page.call(line + "hi")
		page.call("hi you")
		page.call("hi you", "sent")
		await process_frame
		is_equal(_read(), [[], {}, {}, ["hi you"]] if line == "/pc " else [[], { b = "hi you" }, {}, []], line + "is for whom it was")
	await _begin()
	page.call("/w @Bee ")
	page.call("/w @Cat secret")
	is_equal(_now(), ["secret", "c"], "someone else after all")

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

# In a low window only some of the suggestions can be seen at once. The one that's highlighted is always one of those, and the one that Enter
# takes.
func _few_fit() -> void:
	const OFF := 1.01
	var is_seen := func(row: Control) -> bool: return (chat._rows.get_parent().get_parent() as Control).get_global_rect().grow(OFF).encloses(row.get_global_rect())
	var usual := root.size
	var many := {}
	for i in 12: many["f%d" % i] = _one("f%d" % i, "Fox %s" % char("A".unicode_at(0) + i))
	var high := [900, 560, 420, 320]
	var counts := []
	for y: int in high:
		root.size = Vector2i(usual.x, y)
		await _begin()
		UiState.the.change({ &"players": many })
		await _letters("/mute @")
		for i in 5: await process_frame
		var count := _shown_rows().size()
		is_equal(count, many.size(), "%d high: all of them are there" % y)
		counts.append(_shown_rows().filter(is_seen).size())
		# Once around, and back over the first one
		for step in range(count + 1):
			var on := _shown_rows().filter(func(row: UiButton) -> bool: return row.theme_type_variation == &"SuggestionOn")
			is_equal(on.size(), 1, "%d high: one is highlighted after %d arrows" % [y, step])
			if not on: break
			is_true(is_seen.call(on[0]), "%d high: and in sight after %d" % [y, step])
			is_equal(_shown_rows().find(on[0]), step % count, "%d high: the next one after %d" % [y, step])
			_press(KEY_DOWN)
			for i in 3: await process_frame
		var name := _name_in(_shown_rows().filter(func(row: UiButton) -> bool: return row.theme_type_variation == &"SuggestionOn")[0])
		_press(KEY_ENTER)
		is_equal(chat._field.text, "/mute " + name, "%d high: Enter takes that one" % y)
	is_true(counts[0] == Suggestions.MOST and counts[-1] < counts[0] and counts[-1] >= Suggestions.FEWEST - 1, "fewer of them in a lower window: %s" % [counts])
	# The window gets lower while the last one is highlighted
	root.size = Vector2i(usual.x, high[0])
	await _begin()
	UiState.the.change({ &"players": many })
	await _letters("/mute @")
	for i in Suggestions.MOST - 1: _press(KEY_DOWN)
	root.size = Vector2i(usual.x, high[-1])
	for i in 5: await process_frame
	var last: UiButton = _shown_rows()[Suggestions.MOST - 1]
	is_equal([is_seen.call(last), last.theme_type_variation, _name_in(last)], [true, &"SuggestionOn", "@Fox H"], "it stays the same one")
	_press(KEY_ENTER)
	is_equal(chat._field.text, "/mute @Fox H", "and Enter takes it")
	# Without anything typed, up is for what was sent before, however few fit
	await _begin()
	await _letters("hello")
	await _enter()
	chat.open()
	await process_frame
	_press(KEY_UP)
	is_equal(chat._field.text, "hello", "up brings back what was sent")
	root.size = usual
	await process_frame

func _shown_rows() -> Array: return chat.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return "Suggestion" in one.theme_type_variation and not one.is_queued_for_deletion())

func _name_in(row: UiButton) -> String: return (row.find_children("*", "Label", true, false)[0] as Label).text
