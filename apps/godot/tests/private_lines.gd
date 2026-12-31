extends "res://tests/sent_lines.gd"
# What's typed for someone, or for the party, never gets to everyone, whatever happens to the line before it's sent. Each part that has a
# letter is something that once went wrong. The last one does things in any order, with a seed that stays the same, and looks after
# every line who read what.

const SEED := 20261230
const STEPS := 4000

# Keeps who read what. Bee is a friend, so "b1", "b2" and "f" are all Bee, but "c1" and "c2" are two who are called Cat.
class Hears:
	extends Says
	var heard: Array[Array] = []
	static func who(id: String) -> String: return "b" if id == "f" or id.begins_with("b") else id
	func say(text: String) -> void:
		super(text)
		heard.append(["everyone", text])
	func say_action(text: String) -> void:
		super(text)
		heard.append(["everyone", text])
	func whisper(text: String, id: String) -> void:
		super(text, id)
		heard.append([who(id), text])
	func say_to_friend(text: String, id: String) -> void:
		super(text, id)
		heard.append([who(id), text])
	func say_to_party(text: String) -> void:
		super(text)
		heard.append([UiState.the.party.id, text])

func run() -> void:
	Ui.game = Says.new()
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	for part: Callable in [_a, _b, _c, _d, _e, _f, _public_ones, _low, _to_the_menu, _hidden_letters, _picked_from_the_list, _forgotten, _longer_name, _another_cat, _name_anew, _joined_since, _new_line_for_new_party, _replaced_at_once, _wide_slash, _not_kept, _not_offered, _at_the_next_camp, _undone, _unclear_which, _in_any_order]:
		await _begin()
		await part.call()
	ui.free()

func _now() -> Array: return [chat._field.text if chat.is_open else chat._text, _reader()]

# Goes to another camp, together with Bee. The session knows a friend by the friendship until they are there.
func _next_camp(id: String) -> void:
	var bee: Dictionary = UiState.the.whisper_to
	if bee.get("friend"): UiState.the.change({ &"whisper_to": { id = bee.friend, name = bee.name, friend = bee.friend } })
	UiState.the.change({ &"players": { "me": _one("me", "Ada"), id: _one(id, "Bee") } })
	UiState.the.change({ &"friends": _friend(id) })
	await process_frame

func _a() -> void:
	UiState.the.change({ &"friends": _friend("b") })
	await _letters("/w @Bee /me loves you")
	await _goes([KEY_ESCAPE])
	await _next_camp("n")
	chat.open()
	is_equal(_now(), ["/me loves you", "n"], "A: Bee is still Bee at the next camp")
	await _enter()
	is_equal([_read(), Ui.game.did], [[[], {}, {}, []], []], "A: nobody else hears of it")

func _b() -> void:
	UiState.the.change({ &"friends": _friend("b"), &"party": _party("p") })
	await _sends("/w @Bee old")
	ChatTalk.write_to_everyone()
	await _letters("/pc ")
	is_equal([await _goes([KEY_UP]), _reader()], ["old", "b"], "B: an old whisper")
	await _goes([KEY_ESCAPE])
	await _next_camp("n")
	chat.open()
	is_equal([await _goes([KEY_DOWN]), _reader()], ["", "party"], "B: the party is still picked after it")

func _c() -> void:
	await _sends("/w @Bee old")
	ChatTalk.write_to_everyone()
	await _letters("/w @Bee ")
	await _goes([KEY_UP])
	ChatTalk.write_to_everyone()
	is_equal([await _goes([KEY_DOWN]), _reader()], ["", "everyone"], "C: everyone is picked by now")
	await _letters("/w @Bee secret")
	await _enter()
	is_equal(_read(), [[], { b = "secret" }, {}, []], "C: and a whisper is one again")

func _d() -> void:
	UiState.the.change({ &"party": _party("p") })
	await _sends("/pc before")
	await _letters("/w @Bee ")
	is_equal([await _goes([KEY_UP]), _reader()], ["before", "party"], "D: a line for the party")
	UiState.the.write_to()
	chat._field.select_all()
	_press(KEY_DELETE)
	await process_frame
	is_equal(_now(), ["", "party"], "D: the party was picked once more")
	await _letters("news")
	await _enter()
	is_equal(_read(), [[], {}, {}, ["before", "news"]], "D: so it reads the next line")

func _e() -> void:
	for typed: Array in [["/roll", "/roll", "b"], ["/w @Cat secret", "secret", "c"], ["/volume @Cat 50", "/volume @Cat 50", "b"]]:
		await _begin()
		await _sends("/w @Bee old")
		ChatTalk.write_to_everyone()
		Ui.game.whispers.clear()
		await _goes([KEY_UP])
		chat._field.select_all()
		await _letters(typed[0])
		is_equal(_now(), [typed[1], typed[2]], "E: '%s' over an old whisper" % typed[0])
		await _enter()
		is_equal(_read(), [[], { c = "secret" } if typed[2] == "c" else {}, {}, []], "E: '%s' is nothing to say to Bee" % typed[0])
		is_equal([Ui.game.did, Ui.game.volumes], [[], { c = 50 } if "volume" in typed[0] else {}], "E: '%s' is a command again" % typed[0])

func _f() -> void:
	for all_at_once: bool in [false, true]:
		await _begin()
		if all_at_once:
			ChatTalk.pick(BEE)
			await _types(chat, "/me loves you")
		else: await _letters("/w @Bee /me loves you")
		UiState.the.write_to(CAT)
		await process_frame
		is_equal(_now(), ["/me loves you", "c"], "F: Cat is picked")
		await _enter()
		is_equal([_read(), Ui.game.did], [[[], {}, {}, []], []], "F: and nobody else hears of it")

# Each of those that everyone reads, for someone and for the party
func _public_ones() -> void:
	for line: String in ["/me loves you", "/roll", "/dice", "/flip", "/announce secret"]:
		for is_party: bool in [false, true]:
			await _begin()
			UiState.the.change({ &"players": { me = _one("me", "Ada").merged({ role = "developer" }, true), b = _one("b", "Bee") }, &"party": _party("p") })
			ChatTalk.pick({} if is_party else BEE, is_party)
			await _types(chat, line)
			await _enter()
			is_equal([_read(), Ui.game.did, chat._text], [[[], {}, {}, []], [], line], "'%s' isn't sent while only %s can read" % [line, "the party" if is_party else "Bee"])

# A line that was begun as something else
func _low() -> void:
	await _letters("/w @Bee /")
	await _goes([KEY_ESCAPE])
	chat.open("/")
	await process_frame
	await _letters("w @Cat secret")
	await _enter()
	is_equal(_read(), [[], { c = "secret" }, {}, []], "Cat is meant")

# Whoever goes somewhere else with a line in the field still has it for the same one, whatever it begins with
func _to_the_menu() -> void:
	for message: String in ["/me loves you", "loves you"]:
		await _begin()
		await _letters("/w @Bee " + message)
		await _goes([KEY_ESCAPE])
		is_true(chat.has_message(), "'%s' isn't forgotten" % message)
		UiState.the.change({ &"phase": &"menu", &"players": {} })
		await process_frame
		chat.open()
		is_equal(_now(), [message, "b"], "'%s' is for Bee in the menu" % message)
		# As the menu does on the way to a camp
		if not chat.has_message(): ChatTalk.write_to_everyone()
		UiState.the.change({ &"phase": &"playing", &"players": { me = _one("me", "Ada"), c = _one("c", "Cat") } })
		await process_frame
		await _enter()
		is_equal([_read(), Ui.game.did, _now()], [[[], {}, {}, []], [], [message, "b"]], "'%s' is for nobody without Bee" % message)

# Nobody sees what's in front of the slash
func _hidden_letters() -> void:
	for before: String in [" ", "\u00a0", "\u200b", "\u2060 ", "\u200d", "\ufe0f", "\u034f", "\u180b", "\u3164", "\u2800", "\ufffc", "\u115f", "\uffa0", "\u3000"]:
		for line: String in ["/w @Bee secret", "/w @Dog secret", "/pc secret", "/r secret", "/msg @Bee secret"]:
			await _begin()
			await _types(chat, before + line)
			await _enter()
			is_equal(Ui.game.said, [], "'%s' behind %d is never for everyone" % [line, before.unicode_at(0)])

# Whoever is picked from the list while a line from before is in the field stays picked after it
func _picked_from_the_list() -> void:
	for pick: Array in [["/w @B", "b"], ["/partyc", "party"]]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		await _sends("hello")
		ChatTalk.pick(CAT)
		await _goes([KEY_UP])
		chat._field.select_all()
		await _letters(pick[0])
		_press(KEY_TAB)
		await process_frame
		is_equal(_now(), ["", pick[1]], pick[0] + " is picked over a line from before")
		is_equal([await _goes([KEY_UP, KEY_DOWN]), _reader()], ["", pick[1]], pick[0] + ", and not Cat after looking on")

# The session forgets whoever isn't a friend on the way to another camp, and so does the chat
func _forgotten() -> void:
	await _sends("hello")
	ChatTalk.pick(CAT)
	UiState.the.change({ &"whisper_to": {} })
	is_equal([await _goes([KEY_UP, KEY_DOWN]), _reader()], ["", "everyone"], "Cat isn't back after looking on")

# Somebody whose name begins the same isn't meant once the one who was is gone
func _longer_name() -> void:
	var bee := { me = _one("me", "Ada"), b = _one("b", "Bee") }
	for is_gone_before: bool in [false, true]:
		await _begin()
		UiState.the.change({ &"players": bee.merged({ t = _one("t", "Bee Two") }) })
		UiState.the.write_to({ id = "t", name = "Bee Two" })
		await process_frame
		if is_gone_before: UiState.the.change({ &"players": bee })
		_press(KEY_BACKSPACE)
		await process_frame
		is_equal(_now(), ["/w @Bee Two", "everyone"], "written out")
		UiState.the.change({ &"players": bee })
		_press(KEY_BACKSPACE)
		await process_frame
		await _letters("o secret")
		await _enter()
		is_equal(_read(), [[], {}, {}, []], "Bee reads nothing that was for Bee Two")

# Nor is somebody else who has the same name by the time a line is sent, whether something of it was changed since or not
func _another_cat() -> void:
	for changes: Array in [[], [KEY_BACKSPACE]]:
		for line: String in ["/w @Cat /me secret", "/volume @Cat 50"]:
			await _begin()
			await _types(chat, line)
			UiState.the.change({ &"players": { me = _one("me", "Ada"), n = _one("n", "Cat") } })
			await _goes(changes)
			await _enter()
			is_equal([_read(), Ui.game.volumes], [[[], {}, {}, []], {}], "'%s' isn't about the other Cat after %d changes" % [line, changes.size()])

# Whoever takes a name away and writes it once more may mean any of those who have it
func _name_anew() -> void:
	UiState.the.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Bee"), n = _one("n", "Bee") } })
	await _letters("/volume @B")
	await _goes([KEY_DOWN, KEY_TAB])
	await _letters("5")
	is_equal(ChatTalk.meant.get("id"), "n", "the second Bee is picked")
	for i in "Bee 5".length(): _press(KEY_BACKSPACE)
	await _letters("Bee 50")
	await _enter()
	is_equal(Ui.game.volumes, {}, "nobody knows which Bee")

# A line for the party that was begun without one isn't for one that they join later, whoever is picked meanwhile
func _joined_since() -> void:
	for picks: Callable in [UiState.the.write_to.bind(BEE), func() -> void: chat._write_to_everyone()]:
		await _begin()
		await _types(chat, "/pc secret")
		picks.call()
		await process_frame
		UiState.the.change({ &"party": _party("p") })
		await _enter()
		is_equal(_read(), [[], {}, {}, []], "they are asked first")

# But a line that's begun after they joined is for the new one, without a question
func _new_line_for_new_party() -> void:
	UiState.the.change({ &"phase": &"menu", &"players": {}, &"party": _party("p") })
	await process_frame
	chat.open()
	ChatTalk.pick({}, true)
	await _letters("one")
	_press(KEY_ENTER)
	UiState.the.change({ &"party": _party("q") })
	await _letters("two")
	_press(KEY_ENTER)
	is_equal(Ui.game.to_party, ["one", "two"], "after one that was sent, in the chat that stays open")
	await _begin()
	UiState.the.change({ &"party": _party("p") })
	await _letters("x")
	await _goes([KEY_BACKSPACE, KEY_ESCAPE])
	UiState.the.change({ &"party": _party("q") })
	chat.open()
	await _letters("/pc three")
	await _enter()
	is_equal(Ui.game.to_party, ["three"], "after one that was taken away again")
	# The same if the party is still picked, and nothing says once more whom it's for
	await _begin()
	UiState.the.change({ &"party": _party("p") })
	ChatTalk.pick({}, true)
	await _letters("x")
	await _goes([KEY_BACKSPACE, KEY_ESCAPE])
	UiState.the.change({ &"party": _party("q") })
	chat.open()
	await _letters("four")
	await _enter()
	is_equal(Ui.game.to_party, ["four"], "and for the party that's picked")

# Something else instead of a line from before is for whoever is picked, however that line goes away
func _replaced_at_once() -> void:
	var page := func(text: String, what: String) -> void: PhoneFields._change(chat._field, what, text, text.length())
	var over_all := func(secret: String) -> void:
		chat._field.select_all()
		await _letters(secret)
	# Those that begin as the line before does could also be what's left of it, if nobody says that all of it was replaced
	for secret: String in ["secret", "hidden", "h"]:
		for way: Callable in [over_all, page.bind("anew")] + ([page.bind("text")] if secret[0] != "h" else []):
			await _begin()
			await _sends("hello all")
			Ui.game.said.clear()
			await _letters("/w @Bee ")
			is_equal([await _goes([KEY_UP]), _reader()], ["hello all", "everyone"], "H: what everyone could read")
			await way.call(secret)
			await process_frame
			is_equal(_now(), [secret, "b"], "H: '%s' instead of it is for Bee" % secret)
			await _enter()
			is_equal(_read(), [[], { b = secret }, {}, []], "H: and nobody else reads '%s'" % secret)
	# What's only changed is still for those who read it
	await _begin()
	await _sends("hello all")
	await _letters("/w @Bee ")
	await _goes([KEY_UP, KEY_BACKSPACE])
	is_equal(_now(), ["hello al", "everyone"], "a letter less")
	PhoneFields._change(chat._field, "text", "so hello al", 3)
	is_equal(_reader(), "everyone", "a few in front of it")

# As keyboards for Japanese and Chinese write it
func _wide_slash() -> void:
	for all_at_once: bool in [false, true]:
		await _begin()
		if all_at_once: await _types(chat, "\uff0fw @Bee secret")
		else: await _letters("\uff0fw @Bee secret")
		is_equal(_now(), ["secret", "b"], "I: it's a slash")
		await _enter()
		is_equal(_read(), [[], { b = "secret" }, {}, []], "I: Bee reads it")
	await _begin()
	await _letters("\uff0f")
	is_equal([chat._text, chat._field.caret_column, chat._suggested().is_empty()], ["/", 1, false], "I: with everything that there is")
	is_equal(ChatTalk.send("\uff0ftme").text, "\uff0ftme", "I: it isn't sent as a message either")
	is_equal(Ui.game.said, [], "I: nobody reads that")

# What could have been for someone isn't brought back once it's gone from the field
func _not_kept() -> void:
	for line: String in ["/w@Bee secret", "/ w @Bee secret", "\u200b/w @Dog secret", "/wisper @Bee secret"]:
		await _begin()
		await _types(chat, line)
		await _enter()
		is_equal(_read(), [[], {}, {}, []], "J: '%s' isn't sent" % line)
		await _types(chat, "")
		is_equal(await _goes([KEY_UP]), "", "J: '%s' isn't kept" % line)
	# Nor what's left of a line that's sent before anybody is picked
	for line: String in ["/w @Bee /wisper secret", "/pc /wisper secret"]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		chat._text = line
		chat._submit()
		is_equal([_read(), chat._text], [[[], {}, {}, []], "/wisper secret"], "J: only the wrong one of '%s' stays" % line)
		await _types(chat, "")
		is_equal(await _goes([KEY_UP]), "", "J: which isn't kept either")

# What everyone reads isn't there while only someone can read what's written
func _not_offered() -> void:
	var titles := func() -> Array: return chat._suggested().map(func(way: Dictionary) -> String: return way.title)
	for is_party: bool in [false, true]:
		await _begin()
		UiState.the.change({ &"party": _party("p") })
		await _types(chat, "/")
		is_true("/roll" in titles.call() and "/me" in titles.call(), "they are there for everyone")
		await _types(chat, "")
		ChatTalk.pick({} if is_party else BEE, is_party)
		await _types(chat, "/")
		is_true(not "/roll" in titles.call() and not "/me" in titles.call() and "/pat" in titles.call(), "but not here")
		for typed: String in ["/roll", "/me", "/me waves at @B"]:
			await _types(chat, typed)
			is_equal([titles.call(), chat._hint().get("about")], [[], Commands.EVERYONE_READS], "'%s' says why before it's sent" % typed)

# Whoever was picked before a line was looked at is known by another id at the next camp
func _at_the_next_camp() -> void:
	UiState.the.change({ &"friends": _friend("b") })
	await _sends("hello all")
	await _letters("/w @Bee ")
	await _goes([KEY_UP])
	UiState.the.change({ &"players": { me = _one("me", "Ada"), n = _one("n", "Bee") } })
	UiState.the.change({ &"friends": _friend("n") })
	await process_frame
	is_equal([await _goes([KEY_DOWN]), _reader()], ["", "n"], "Bee is picked again, as they are known now")

# --- Undone, and done again

func _with_ctrl(key: Key, has_shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.ctrl_pressed = true
	event.shift_pressed = has_shift
	event.pressed = true
	root.push_input(event)

func _undoes() -> void: for i in _chance.randi_range(1, 3): _with_ctrl(KEY_Z)
func _does_again() -> void: for i in _chance.randi_range(1, 3): _with_ctrl(KEY_Y if _chance.randf() < 0.5 else KEY_Z, true) if i else _with_ctrl(KEY_Y)

# The field undoes what was typed, and doesn't know for whom that was
func _undone() -> void:
	var tells_nobody := func(how: String) -> void:
		for key: Array in [[KEY_Z, false], [KEY_Z, true], [KEY_Y, false], [KEY_Z, false], [KEY_Z, false]]:
			_with_ctrl(key[0], key[1])
			await process_frame
			is_true(not "secret" in chat._field.text or _reader() != "everyone", "undoing: '%s' for %s %s" % (_now() + [how]))
		await _enter()
		is_true(not Ui.game.said.any(func(line: String) -> bool: return "secret" in line), "nobody else reads it " + how)
	var erase := func() -> void:
		chat._field.select_all()
		_press(KEY_BACKSPACE)
		await process_frame
	await _sends("/w @Bee secret")
	ChatTalk.write_to_everyone()
	await _sends("hello all")
	await _goes([KEY_UP, KEY_UP, KEY_DOWN])
	await tells_nobody.call("after a whisper from before")
	await _begin()
	UiState.the.change({ &"party": _party("p") })
	await _sends("/pc secret")
	ChatTalk.write_to_everyone()
	await _letters("hey")
	await _goes([KEY_UP, KEY_DOWN])
	is_equal(_now(), ["hey", "everyone"], "what they were typing")
	await tells_nobody.call("after a line for the party")
	# Whoever is picked, and however
	for picks: Callable in [chat._write_to_everyone, ChatTalk.write_to_everyone, UiState.the.change.bind({ &"whisper_to": {} }), ChatTalk.pick.bind(CAT), UiState.the.write_to.bind(CAT)]:
		await _begin()
		await _letters("/w @Bee secret")
		await erase.call()
		picks.call()
		await process_frame
		_with_ctrl(KEY_Z)
		await process_frame
		is_equal(chat._field.text, "", "nothing comes back for %s" % _reader())
		await tells_nobody.call("after another one was picked")
	# The field outlives a chat that's closed and opened again before the next frame
	for picks: Callable in [ChatTalk.write_to_everyone, UiState.the.write_to.bind(CAT)]:
		await _begin()
		await _letters("/w @Bee secret")
		await erase.call()
		chat.close()
		picks.call()
		chat.open()
		await process_frame
		_with_ctrl(KEY_Z)
		await process_frame
		is_equal(chat._field.text, "", "nothing comes back for %s in a chat that was just closed" % _reader())
		await tells_nobody.call("after the chat was closed for a moment")
	# As long as it's for the same one, it's undone as everywhere else
	for start: String in ["", "/w @Bee "]:
		await _begin()
		await _letters(start + "hello")
		await erase.call()
		is_equal(chat._field.text, "", "it's gone")
		_with_ctrl(KEY_Z)
		await process_frame
		is_equal(_now(), ["hello", "b" if start else "everyone"], "and back")
	# A command in which nobody was found could be about somebody else by now
	await _begin()
	UiState.the.change({ &"players": { me = _one("me", "Ada") } })
	await _letters("/w @Bee secret")
	await erase.call()
	UiState.the.change({ &"players": { me = _one("me", "Ada"), x = _one("x", "Bee") } })
	_with_ctrl(KEY_Z)
	await process_frame
	is_equal(_now(), ["", "everyone"], "it doesn't come back for another Bee")

# Which of two with the same name is meant isn't settled by one of them leaving
func _unclear_which() -> void:
	var paste := func(line: String) -> void:
		chat._field.text = line
		chat._field.caret_column = line.length()
		chat._field.text_changed.emit(line)
		await process_frame
	var two := { me = _one("me", "Ada"), b = _one("b", "Bee"), x = _one("x", "Bee") }
	for line: String in ["/w @Bee secret", "/friend add @Bee", "/friend @Bee", "/volume @Bee 50"]:
		for types: Callable in [paste, _letters]:
			await _begin()
			UiState.the.change({ &"players": two })
			await types.call(line)
			for left: Dictionary in [two, { me = two.me, x = two.x }, { me = two.me, b = two.b }]:
				UiState.the.change({ &"players": left })
				await _enter()
				is_equal([_read(), Ui.game.did, Ui.game.volumes, _now()], [[[], {}, {}, []], [], {}, [line, "everyone"]], "'%s' is for nobody while it isn't clear which Bee" % line)
	await _begin()
	UiState.the.change({ &"players": two })
	await paste.call("/w @Bee secret")
	await _enter()
	UiState.the.change({ &"players": { me = two.me, x = two.x } })
	await _types(chat, "")
	await _letters("/w @Bee secret")
	await _enter()
	is_equal(_read(), [[], { x = "secret" }, {}, []], "but it is once it's written anew")

# --- In any order

var _chance := RandomNumberGenerator.new()
# Whom each secret may get to: "everyone", "b", "c1" or the id of a party. That's whom it was typed for, and whoever the player picked while
# it was in the field, as it's still among the lines from before for the others.
var _for := {}
# Whom the player picked last, whatever the chat shows. While a line from before is in the field, that's for whomever it was for, but
# nothing that's written instead of it is for more to read than this one.
var _picked_last := "everyone"
var _camp := 0
var _party_number := 0
var _did: Array[String] = []

func _in_any_order() -> void:
	_chance.seed = SEED
	_games.append(Ui.game)
	Ui.game = Hears.new()
	_picked_last = "everyone"
	_set_camp()
	var ways := {
		_types_secret: 8, _types_whisper: 6, _types_for_party: 4, _types_loud: 5, _types_over: 3, _types_begun: 3, _looks_back: 9, _looks_on: 6, _presses_enter: 12, _erases: 3, _replaces_all: 3, _escapes: 4,
		_picks_everyone: 3, _picks_someone: 4, _picks_the_party: 3, _picks_from_list: 3, _goes_on_to_camp: 3, _changes_party: 3, _to_and_from_menu: 2, _opens_with_slash: 1, _undoes: 6, _does_again: 3,
	}
	var all: Array[Callable] = []
	for way: Callable in ways: for i: int in ways[way]: all.append(way)
	var sent := 0
	for step in STEPS:
		var way := all[_chance.randi_range(0, all.size() - 1)]
		_did.append("%s%s" % [way.get_method(), _now()])
		if not chat.is_open and way != _escapes: chat.open()
		await way.call()
		await process_frame
		var heard: Array = Ui.game.heard
		sent += heard.size()
		for one: Array in heard:
			for secret: String in _for:
				if not secret in one[1] or "everyone" in _for[secret] or one[0] in _for[secret]: continue
				is_true(false, "step %d: %s reads '%s', which was for %s, after %s" % [step, one[0], one[1], _for[secret], ", ".join(_did.slice(-12))])
				return
		heard.clear()
	is_true(sent > STEPS / 40, "%d lines were read" % sent)
	var only := func(start: String) -> int: return _for.values().filter(func(whom: Array) -> bool: return whom.all(func(one: String) -> bool: return one.begins_with(start))).size()
	for start: String in ["everyone", "b", "c", "party"]: is_true(only.call(start) > STEPS / 100, "%d of them are only for %s" % [only.call(start), start])

func _in_the_field() -> Array: return _for.keys().filter(func(secret: String) -> bool: return secret in chat._text)

# Whom something is for that's typed now
func _reads() -> String:
	var reader := _reader()
	return _party_id() if reader == "party" else reader if reader == "everyone" else Hears.who(reader)

func _party_id() -> String: return UiState.the.party.get("id", "no party")
func _cat() -> String: return "c%d" % _camp

# Whom something is for that's written instead of what's in the field
func _reads_anew() -> String:
	var how_few := func(whom: String) -> int: return 0 if whom == "everyone" else 1 if "party" in whom else 2
	return _reads() if how_few.call(_reads()) >= how_few.call(_picked_last) else _picked_last

func _picks() -> void: _picked_last = _reads()

# Mostly within one frame, as that's quicker
func _put(text: String) -> void: await _letters(text, _chance.randf() < 0.1)

func _secret(whom: String) -> String:
	var secret := "s%05d" % _for.size()
	_for[secret] = [whom]
	return secret

# The player says whom all of it is for
func _means(whom: String) -> void: for secret: String in _in_the_field(): _for[secret].append(whom)

# After "/w @Bee" it's for Bee, as it is for whoever a wrong command is
func _types_secret() -> void:
	var typed: String = chat._text
	var whom := _reads() if typed else _reads_anew()
	if typed.begins_with("/w @Bee"): whom = "b"
	elif typed.begins_with("/w @Cat"): whom = _cat()
	elif typed.begins_with("/pc"): whom = _party_id()
	await _put(" " + _secret(whom))
	if typed.begins_with("/w @") or typed.begins_with("/pc"): _picks()

# All of the line is something else at once, and not a command
func _types_over() -> void:
	_anew()
	await _put(_secret(_reads_anew()))

func _anew() -> void:
	if chat._text: chat._field.select_all()

func _types_whisper() -> void:
	_anew()
	var whom: String = ["b", _cat()][_chance.randi_range(0, 1)]
	var line := "/w @%s %s%s" % ["Bee" if whom == "b" else "Cat", "/me " if _chance.randf() < 0.3 else "", _secret(whom)]
	if _chance.randf() < 0.5: await _put(line)
	else: await _types(chat, line)
	_picks()

func _types_for_party() -> void:
	_anew()
	await _put("/pc " + _secret(_party_id()))
	_picks()

func _types_loud() -> void:
	_anew()
	await _put("/me " + _secret(_reads_anew()))

func _types_begun() -> void:
	_anew()
	await _put(["/w @Bee ", "/w @Cat ", "/pc ", "/w @Bee", "/"][_chance.randi_range(0, 4)])
	_picks()

func _looks_back() -> void: _press(KEY_UP)
func _looks_on() -> void: _press(KEY_DOWN)
func _escapes() -> void: _press(KEY_ESCAPE)

func _presses_enter() -> void:
	var before := UiState.the.chat
	var is_pick: bool = chat._text.begins_with("/w") or chat._text.begins_with("/p")
	_press(KEY_ENTER)
	if is_pick: _picks()
	# They were asked whether the party that they are in now should read it, and the next Enter says yes
	if UiState.the.chat != before and UiState.the.chat[-1].parts[0].text == ChatTalk.OTHER_PARTY:
		_means(UiState.the.party.id)
		ChatTalk._asked_at = -ChatTalk.READING

func _erases() -> void:
	for i in _chance.randi_range(1, 4):
		# Whom it's for is in the field then, and taken away with it
		if not chat._text: _picked_last = "everyone"
		_press(KEY_BACKSPACE)

func _replaces_all() -> void:
	chat._field.select_all()
	_press(KEY_DELETE)

func _picks_everyone() -> void:
	chat._write_to_everyone()
	_means("everyone")
	_picks()

func _picks_someone() -> void:
	var id: String = ["b%d" % _camp, _cat()][_chance.randi_range(0, 1)]
	if not UiState.the.players.has(id): return
	UiState.the.write_to(ChatTalk.whispered(id, UiState.the.players[id].name))
	_means(Hears.who(id))
	_picks()

func _picks_the_party() -> void:
	if not UiState.the.party: return
	UiState.the.write_to()
	_means(UiState.the.party.id)
	_picks()

func _picks_from_list() -> void:
	_anew()
	await _put(["/w @B", "/w @C", "/partyc"][_chance.randi_range(0, 2)])
	_press(KEY_TAB)
	_picks()

# Bee comes along, Cat is another one each time
func _goes_on_to_camp() -> void:
	_camp += 1
	var to: Dictionary = UiState.the.whisper_to
	if to.get("friend"): UiState.the.change({ &"whisper_to": { id = to.friend, name = to.name, friend = to.friend } })
	_set_camp()

func _set_camp() -> void:
	UiState.the.change({ &"players": { "me": _one("me", "Ada"), "b%d" % _camp: _one("b%d" % _camp, "Bee"), "c%d" % _camp: _one("c%d" % _camp, "Cat") } })
	UiState.the.change({ &"friends": _friend("b%d" % _camp) })

func _changes_party() -> void:
	_party_number += 1
	UiState.the.change({ &"party": {} if _chance.randf() < 0.3 else _party("party %d" % _party_number) })

func _to_and_from_menu() -> void:
	UiState.the.change({ &"phase": &"menu", &"players": {}, &"friends": _friend(null) })
	await process_frame
	chat.open()
	if not chat._sent.is_walking(): _picks()
	for i in _chance.randi_range(0, 2):
		await process_frame
		_press(KEY_UP)
	if not chat.has_message():
		ChatTalk.write_to_everyone()
		_picks()
	_camp += 1
	UiState.the.change({ &"phase": &"playing" })
	_set_camp()

func _opens_with_slash() -> void:
	if not chat._text: chat.open("/")
