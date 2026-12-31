extends "res://tests/sent_lines.gd"
# What the chat shows while a command is typed: those used before, all that there is to pick from, what comes next, and what a wrong one
# was probably meant to be.

func run() -> void:
	Ui.game = Says.new()
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	for part: Callable in [_used_before, _still_works, _about_whom, _scrolls, _hints, _in_menu, _probably_meant, _for_staff_only]:
		await _begin()
		await part.call()
	ui.free()

func _recent() -> Array: return chat._suggested().filter(func(one: Dictionary) -> bool: return one.get("is_recent", false)).map(func(one: Dictionary) -> String: return one.title)
func _names() -> Array: return chat._suggested().map(func(one: Dictionary) -> String: return one.get("title", ""))
func _last_said() -> String: return UiState.the.chat[-1].parts[0].text if UiState.the.chat else ""

# --- Used before

func _used_before() -> void:
	await _types(chat, "/")
	var usual := _names()
	is_equal(_recent(), [], "nothing was used yet")
	for line: String in ["/season", "hello", "/time night", "/w @Bee secret", "/TIME night", "/roll", "/roll ", "/wether snow", "/volume @Bee 50"]:
		ChatTalk.write_to_everyone()
		await _sends(line)
	ChatTalk.write_to_everyone()
	await _types(chat, "/")
	is_equal(_recent(), ["/volume @Bee 50", "/roll", "/time night"], "the last different ones that worked, and no whisper")
	is_equal(_names().slice(ChatTalk.RECENT), usual, "and then all there are, as always")
	is_equal(chat._highlighted(chat._suggested()), 0, "the last one is highlighted")
	Ui.game.volumes.clear()
	await _goes([KEY_TAB])
	is_equal([chat._field.text, Ui.game.volumes], ["/volume @Bee 50", {}], "picking it writes it, and doesn't send it")
	await _enter()
	is_equal(Ui.game.volumes, { b = 50 }, "that's up to the player")
	await _types(chat, "/t")
	is_equal(_recent(), [], "only after a slash alone")

func _still_works() -> void:
	for line: String in ["/season", "/friend list", "/pat @Cat"]: await _sends(line)
	await _types(chat, "/")
	is_equal(_recent(), ["/pat @Cat", "/friend list", "/season"], "all of them")
	UiState.the.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Bee") } })
	is_equal(_recent(), ["/friend list", "/season"], "none that's about someone who is gone")
	UiState.the.change({ &"phase": &"menu", &"players": {} })
	await process_frame
	chat.open("/")
	is_equal(_recent(), ["/friend list"], "nor one that needs a camp")

# It's never about somebody else with that name
func _about_whom() -> void:
	await _sends("/volume @Bee 50")
	Ui.game.volumes.clear()
	UiState.the.change({ &"players": { me = _one("me", "Ada"), n = _one("n", "Bee"), b = _one("b", "Bee") } })
	await _types(chat, "/")
	await _goes([KEY_TAB])
	await _enter()
	is_equal(Ui.game.volumes, { b = 50 }, "the same Bee as before")
	UiState.the.change({ &"players": { me = _one("me", "Ada"), n = _one("n", "Bee") } })
	await _types(chat, "/")
	is_equal(_recent(), [], "and nobody without her")

# --- All that there is to pick from

func _rows() -> Array: return chat._rows.get_children()
func _scroll() -> UiScroll: return chat._rows.get_parent().get_parent()
func _is_seen(row: Control) -> bool: return _scroll().get_global_rect().grow(1).encloses(row.get_global_rect())
func _on() -> Array: return _rows().filter(func(row: UiButton) -> bool: return row.theme_type_variation == &"SuggestionOn")

func _scrolls() -> void:
	var usual := root.size
	# Enough frames for all of them to be made
	const FRAMES := 12
	for y: int in [900, 420]:
		root.size = Vector2i(usual.x, y)
		await _begin()
		await _types(chat, "/")
		var high := chat._panel.size.y
		for i in FRAMES: await process_frame
		var all := chat._suggested().size()
		is_equal([_rows().size(), all > Suggestions.MOST], [all, true], "%d high: all of them are there" % y)
		is_equal(chat._panel.size.y, high, "%d high: as high as with the first ones" % y)
		var seen := _rows().filter(_is_seen).size()
		is_true(seen >= Suggestions.FEWEST - 1 and seen <= Suggestions.MOST, "%d high: %d of them at once" % [y, seen])
		for step in all + 1:
			var on := _on()
			if on.size() != 1 or _rows().find(on[0]) != step % all or not _is_seen(on[0]):
				is_true(false, "%d high: the one after %d arrows is highlighted and in sight" % [y, step])
				break
			_press(KEY_DOWN)
			for i in 3: await process_frame
		await _goes([KEY_UP, KEY_UP])
		for i in 3: await process_frame
		is_equal([_rows().find(_on()[0]), _is_seen(_on()[0])], [all - 1, true], "%d high: up from the first one leads to the last one" % y)
		is_equal(chat._panel.size.y, high, "%d high: and it stays that high" % y)
		# The wheel looks through them without going anywhere
		_scroll().scroll_vertical = 0
		chat.rerender()
		for i in 3: await process_frame
		is_equal([_scroll().scroll_vertical, _rows().find(_on()[0])], [0, all - 1], "%d high: whoever scrolls isn't taken back" % y)
		await _letters("m")
		for i in FRAMES: await process_frame
		is_equal([_rows().find(_on()[0]), _is_seen(_on()[0])], [0, true], "%d high: typing on shows the first one" % y)
	root.size = usual

# --- What comes next

func _hinted(typed: String) -> String:
	await _types(chat, typed)
	var hint := chat._hint()
	var words := _labels(chat)
	if hint: is_true(hint.about in words and hint.title in words, "'%s': it's there to read" % typed)
	return hint.get("about", "")

func _hints() -> void:
	for one: Array in [
		["/volume @Bee ", "A number from 0 to 200"], ["/volume @Bee 5", "A number from 0 to 200"], ["/volume bee 500", "A number from 0 to 200"], ["/volume @", ""],
		["/gamerules dayMinutes 3", "It can be from 1 to 1440"], ["/gamerules nothing", "One of these: " + ", ".join(GameRules.RULE_NAMES)],
		["/camp ", "The code of a camp, such as BCD-FGH"], ["/seed ", "The number of an island, or new"], ["/time 18", "A time such as 18:30, or a big city"],
		["/me ", "What you do"], ["/me looks", ""], ["/pat @Nobody", PersonOption.HERE], ["/unblock ", PersonOption.NOBODY_NOW], ["/cook nothing", "One of these: marshmallow, bread, sausage, corn, mushroom"],
		["/friend @Bee hey", "Write only the name after /friend"], ["/party nothing", "One of these: create, invite, join, list"], ["/map ", ""], ["hello", ""], ["", ""], ["/", ""], ["/nothing at all", ""],
		["/wether", "Did you mean /weather?"], ["/wether snow", "Did you mean /weather?"],
	]: is_equal(await _hinted(one[0]), one[1], "'%s' and what comes next" % one[0])
	await _types(chat, "/volume @Bee 5")
	is_equal(chat._hint().title, "/volume @name 50", "with how all of it is written")
	# What was wrong with it is there to read instead
	await _types(chat, "/volume @Bee 500")
	_press(KEY_ENTER)
	await process_frame
	is_equal([chat._field.text, chat._hint()], ["/volume @Bee 500", {}], "until it's sent")
	UiState.the.change({ &"players": UiState.the.players.merged({ n = _one("n", "Bee") }) })
	for line: String in ["/volume @Bee 50", "/msg Bee hi"]:
		await _types(chat, "")
		is_true("more than one Bee" in await _hinted(line), "'%s' could be about two" % line)

func _in_menu() -> void:
	UiState.the.change({ &"phase": &"menu", &"players": {} })
	await process_frame
	chat.open()
	is_equal(await _hinted("/time night"), Commands.AT_CAMP, "it says what doesn't work there")

# --- A wrong one

func _probably_meant() -> void:
	for one: Array in [
		["/wether snow", "/weather"], ["/tiem", "/time"], ["/tmie night", "/time"], ["/wisper @Bee secret", "/whisper"], ["/whsiper @Bee secret", "/whisper"], ["/hlep", "/help"], ["/pary", "/party"],
		["/emtoe wave", "/emote"], ["/daance", "/dance"], ["/lanten", "/lantern"], ["/VOLUM @Bee 5", "/volume"], ["/blcok @Bee", "/block"], ["/leave", "/party leave"], ["/leav", "/party leave"], ["/add @Bee", "/friend add"], ["/wav", "/wave"], ["/helicopter", ""], ["/x", ""], ["/123", ""], ["/", ""],
	]:
		await _begin()
		await _types(chat, one[0])
		chat._closed_for = one[0]
		await _enter()
		var typed: String = one[0].trim_prefix("/").get_slice(" ", 0)
		var says: String = ("There is no /%s. " % typed if typed else "") + ("Did you mean %s?" % one[1] if one[1] else "Type /help to see what there is.")
		is_equal([chat._field.text, _last_said()], [one[0], says], one[0] + " stays, and says what was meant")
		is_equal([_read(), Ui.game.did, Ui.game.volumes, Ui.game.blocked], [[[], {}, {}, []], [], {}, []], one[0] + " does nothing, and nobody reads it")

# Nobody else gets to know that they are there
func _for_staff_only() -> void:
	is_equal(await _hinted("/anounce hi"), "", "not for everyone")
	UiState.the.change({ &"players": { me = _one("me", "Ada").merged({ role = "developer" }, true) } })
	is_equal(await _hinted("/anounce hi"), "Did you mean /announce?", "but for those who have it")
