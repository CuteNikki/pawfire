extends "res://tests/sent_lines.gd"
# Several with the same name: what tells them apart comes from the server, friends come first, and the one who is highlighted is marked
# in the world as well.

class Points:
	extends Says
	var pointed: Array[String] = []
	func point_out(id: String) -> void: pointed.append(id)

func run() -> void:
	Ui.game = Points.new()
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	for part: Callable in [_apart, _words, _stays_in_order, _marked, _pill, _impostor, _friend_is_away, _in_menu, _player_list]:
		await _begin()
		_games.append(Ui.game)
		Ui.game = Points.new()
		await part.call()
	UiState.the.change({ &"friends": {}, &"party": {} })
	ui.free()

# Three who are called Bee, of whom the last is a friend, and Cat
func _bees() -> void:
	UiState.the.change({
		&"players": { me = _one("me", "Ada"), x = _one("x", "Bee"), y = _one("y", "bee"), c = _one("c", "Cat"), b = _one("b", "Bee") },
		&"friends": _friend("b"),
	})
	Ui.game.there = { you = { x = 0.0, z = 0.0 }, others = { x = { x = 1.0, z = 0.0 }, y = { x = 9.0, z = 0.0 }, c = { x = 3.0, z = 0.0 }, b = { x = 60.0, z = 0.0 } } }

func _ids() -> Array: return chat._suggested().map(func(one: Dictionary) -> String: return one.someone.id)
func _lines() -> Array: return chat.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return "Suggestion" in one.theme_type_variation).map(func(row: UiButton) -> Array: return row.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text.replace("\u00a0", " ")))

func _apart() -> void:
	_bees()
	await _types(chat, "/mute @")
	is_equal(_ids(), ["b", "x", "c", "y"], "the friend is the first Bee, and Cat stays where she is")
	is_equal(_lines(), [["@Bee", "80 steps away", "Friend"], ["@Bee", "Right next to you", "Not your friend"], ["@Cat"], ["@bee", "12 steps away", "Not your friend"]], "only those with the same name have more than that")
	await _types(chat, "/mute @C")
	is_equal(_lines(), [["@Cat"]], "nobody else is called Cat")

func _words() -> void:
	var state := UiState.the
	state.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Bee"), c = _one("c", "Bee") }, &"party": _party("p") })
	is_equal(WhoIsWho.words({ id = "b", name = "Bee" }), "", "nothing is known about them")
	var party := _party("p")
	party.members[1].player = "b"
	state.change({ &"party": party })
	is_equal(WhoIsWho.words({ id = "b", name = "Bee" }), "In your party", "by the id at the camp")
	is_equal(WhoIsWho.words({ id = "m2", name = "Bee" }), "In your party", "and by the one in the party")
	state.change({ &"players": state.players.merged({ b = _one("b", "Bee").merged({ isOwner = true }, true), c = _one("c", "Bee").merged({ role = "moderator", isCampModerator = true }, true) }, true), &"friends": _friend("b") })
	is_equal(WhoIsWho.words({ id = "b", name = "Bee" }), "Friend, in your party, owns this camp", "all of it")
	is_equal(WhoIsWho.words({ id = "c", name = "Bee" }), "Not your friend, game moderator, camp moderator", "whoever looks after it")
	var friends := _friend(null)
	friends.friends[0].merge({ inMenu = false, camp = { name = "Cozy corner", code = "BCDFGH" }, invites = false }, true)
	state.change({ &"friends": friends, &"party": {}, &"players": { me = _one("me", "Ada") } })
	is_equal(WhoIsWho.words({ id = "f", name = "Bee" }), "Friend, at Cozy corner", "a friend who is somewhere else")

func _stays_in_order() -> void:
	_bees()
	await _types(chat, "/pat @")
	var before := _ids()
	is_equal(before.find("b") < before.find("x"), true, "the friend before the other Bee, who is closer")
	Ui.game.there = { you = { x = 0.0, z = 0.0 }, others = { x = { x = 90.0, z = 0.0 }, y = { x = 1.0, z = 0.0 }, c = { x = 70.0, z = 0.0 }, b = { x = 2.0, z = 0.0 } } }
	chat.rerender()
	await process_frame
	is_equal(_ids(), before, "they stay where they are while everyone walks around")
	is_true(["@Bee", "120 steps away", "Not your friend"] in _lines(), "how far away they are is new")
	UiState.the.change({ &"players": UiState.the.players.merged({ z = _one("z", "Bee") }) })
	await process_frame
	is_equal(_ids(), before + ["z"], "whoever comes is the last one")
	await _types(chat, "/pat @b")
	is_true(_ids() != before.slice(0, 3), "and anew once something else is typed")

func _marked() -> void:
	_bees()
	var pointed: Array[String] = Ui.game.pointed
	await _types(chat, "/mute @")
	is_equal(pointed.slice(-1), ["b"], "the first one is marked")
	await _goes([KEY_DOWN])
	is_equal(pointed.slice(-1), ["x"], "and then the next one")
	await _goes([KEY_DOWN])
	is_equal(pointed.slice(-1), [""], "but not Cat, as there's only one")
	await _goes([KEY_UP, KEY_TAB])
	await _letters(" ")
	is_equal([chat._field.text, pointed.slice(-1)], ["/mute @Bee ", [""]], "nobody once it's picked")
	await _types(chat, "/mute @")
	chat.close()
	await process_frame
	is_equal(pointed.slice(-1), [""], "nor in the closed chat")

func _signs() -> Array: return chat.find_children("*", "UiIcon", true, false).filter(func(one: UiIcon) -> bool: return one.is_visible_in_tree()).map(func(one: UiIcon) -> StringName: return one.icon)

func _pill() -> void:
	_bees()
	UiState.the.write_to(ChatTalk.whispered("b", "Bee"))
	await process_frame
	is_true(&"users" in _signs(), "the friend has the sign for it")
	UiState.the.write_to(ChatTalk.whispered("x", "Bee"))
	await process_frame
	is_true(not &"users" in _signs(), "the other Bee doesn't")
	UiState.the.write_to(ChatTalk.whispered("b", "Bee"))
	UiState.the.change({ &"players": { me = _one("me", "Ada"), b = _one("b", "Bee") } })
	await process_frame
	is_true(not &"users" in _signs(), "nor the friend once there's nobody else with that name")

# Whoever calls themselves the same, looks the same and whispers first is still nobody who the player knows
func _impostor() -> void:
	_bees()
	UiState.the.change({ &"last_whisper": "x" })
	await _types(chat, "/w @B")
	is_equal(_ids().slice(0, 2), ["b", "x"], "the friend comes first, whoever wrote last")
	for row: Array in _lines(): is_equal(row[-1] == "Friend", "80 steps away" in row, "%s is what the server says" % [row])

# A friend doesn't have to be there, nor online, for somebody else to look like them
func _friend_is_away() -> void:
	for is_online: bool in [true, false]:
		await _begin()
		UiState.the.change({ &"players": { me = _one("me", "Ada"), x = _one("x", "bee"), c = _one("c", "Cat") }, &"friends": _friend(null, is_online) })
		Ui.game.there = { you = { x = 0.0, z = 0.0 }, others = { x = { x = 1.0, z = 0.0 }, c = { x = 3.0, z = 0.0 } } }
		await _types(chat, "/mute @")
		is_equal(_lines(), [["@bee", "Right next to you", "Not your friend"], ["@Cat"]], "it's said in the list")
		await _types(chat, "")
		UiState.the.write_to(ChatTalk.whispered("x", "bee"))
		await process_frame
		is_true(&"circle-question-mark" in _signs(), "and whoever writes to them sees it")
		UiState.the.write_to(ChatTalk.whispered("c", "Cat"))
		await process_frame
		is_true(not &"circle-question-mark" in _signs(), "but not with Cat")

func _in_menu() -> void:
	var friends := _friend(null)
	var other: Dictionary = friends.friends[0].duplicate()
	other.merge({ id = "g", inMenu = false, camp = { name = "Cozy corner", code = "BCDFGH" }, invites = false }, true)
	friends.friends[0].inMenu = true
	friends.friends.append(other)
	UiState.the.change({ &"phase": &"menu", &"players": {}, &"friends": friends })
	await process_frame
	chat.open()
	await _types(chat, "B")
	is_equal(_lines(), [["@Bee", "Friend, in the menu"], ["@Bee", "Friend, at Cozy corner"]], "two friends who are somewhere else")

func _player_list() -> void:
	_bees()
	for id: String in UiState.the.players: UiState.the.players[id].merge({ look = {}, isOwner = false, isCampModerator = false, role = null, afk = false })
	var list := PlayerList.new()
	list.props = { &"whisper": func(_id: String, _name: String) -> void: pass }
	root.add_child(list)
	await process_frame
	var labels := list.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text.replace("\u00a0", " "))
	for words: String in ["Friend, 80 steps away", "Not your friend, right next to you", "Not your friend, 12 steps away"]: is_equal(labels.count(words), 1, "'%s' is there once" % words)
	is_true(not "4 steps away" in labels, "but not for Cat")
	list.free()
	UiState.the.change({ &"players": UiState.the.players.keys().filter(func(id: String) -> bool: return id in ["me", "x"]).reduce(func(all: Dictionary, id: String) -> Dictionary: return all.merged({ id: UiState.the.players[id] }), {}), &"friends": _friend(null, false) })
	list = PlayerList.new()
	list.props = { &"whisper": func(_id: String, _name: String) -> void: pass }
	root.add_child(list)
	await process_frame
	labels = list.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text.replace("\u00a0", " "))
	is_true("Not your friend, right next to you" in labels, "also if the friend is offline")
	list.free()
