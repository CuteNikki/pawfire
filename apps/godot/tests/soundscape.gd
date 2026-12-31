extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/soundscape.gd: that all sounds hear from the session, the settings and
# the interface

var heard: Array[StringName] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, _volume: float, _pitch: float, _place: Variant) -> void: heard.append(name))
	await process_frame
	await process_frame
	var session := Session.new(Storage.new("user://test-soundscape"))
	root.add_child(session)
	var soundscape := Soundscape.new(session)
	root.add_child(soundscape)
	for name in [&"message", &"partyMessage", &"whisper", &"sent", &"joined", &"left", &"asked", &"friendly", &"wrong"]: session.sound_wanted.emit(name, 1.1)
	is_equal(heard, [&"message", &"party_message", &"whisper", &"sent", &"joined", &"left", &"asked", &"friendly", &"wrong"], "messages")
	heard.clear()
	await create_timer(0.1).timeout
	session.you = "ada"
	session.sounds.play_for({ type = "offer", id = "ben", to = "cleo" })
	is_equal(heard, [], "what someone offers to others")
	session.sounds.play_for({ type = "offer", id = "ben", to = "ada" })
	is_equal(heard, [&"whisper"], "what someone offers to the player")
	heard.clear()
	session.sounds.play_for({ type = "camp-moderator", id = "ben", on = true })
	is_equal(heard, [], "someone else helps the owner")
	session.sounds.play_for({ type = "camp-moderator", id = "ada", on = true, camp = "Cozy" })
	is_equal(heard, [&"friendly"], "the player does")
	await _hears_the_game(session)
	Settings.change({ &"menu_volume": 40, &"hears_until": 30, &"silenced": [&"rain"] })
	await process_frame
	is_equal([Sounds.the().settings.menu_volume, soundscape.voice._settings.hears_until, Sounds.the().is_silenced(&"rain")], [40, 30, true], "settings")
	Settings.change({ &"menu_volume": 100, &"hears_until": 20, &"silenced": [] })
	await interface()
	soundscape.free()
	_company(session)
	_next_game(session)
	_hug(session)
	session.free()

# What the game itself says sounds like what others want or do, and only what the player has to notice
func _hears_the_game(session: Session) -> void:
	var news := { name = "Cat", by = "Bee", look = session.look }
	for one: Array in [
		[{ type = "reports", open = 1, news = news }, &"asked"], [{ type = "reports", open = 1, news = null }, &""],
		[{ type = "announcement", text = "Good evening" }, &"asked"], [{ type = "announcement", text = "That message wasn't sent", failed = true }, &"wrong"],
		[{ type = "role", id = "ada", role = "moderator", isNew = true }, &"friendly"], [{ type = "role", id = "ada", role = null, isNew = true }, &"left"],
		[{ type = "role", id = "ben", role = "moderator" }, &""], [{ type = "camp-moderator", id = "ada", on = false, camp = "Cozy" }, &"left"],
		[{ type = "game-moderator", on = true }, &"friendly"], [{ type = "game-moderator", on = false }, &"left"],
		[{ type = "measure", measure = "chat", lifted = true }, &"friendly"], [{ type = "measure", measure = "chat", lifted = false }, &""],
	]:
		await create_timer(0.1).timeout
		heard.clear()
		session.sounds.play_for(one[0])
		is_equal(heard, [one[1]] if one[1] else [], "%s" % one[0])
	heard.clear()

# Open arms are heard once, whether the "Hug?" that goes with them gets there or not
func _hug(session: Session) -> void:
	var sounds: Array[StringName] = []
	session.sound_wanted.connect(func(sound: StringName, _pitch: float) -> void: sounds.append(sound))
	session.you = "ada"
	var ask := func(id: String, to: String) -> void: session.sounds.play_for({ type = "emote", id = id, to = to, emote = "openArms", dance = null })
	var whispers := { type = "chat", id = "ben", name = "Ben", text = "Hug?", to = "ada" }
	ask.call("cleo", "ben")
	is_equal(sounds, [], "arms that are open for someone else")
	ask.call("ben", "ada")
	is_equal(sounds, [&"whisper"], "open arms for the player")
	session.sounds.play_for(whispers)
	is_equal(sounds, [&"whisper"], "not again with the words")
	session.sounds.play_for(whispers)
	is_equal(sounds, [&"whisper", &"whisper"], "but whatever they whisper after that is")
	# Whoever takes no whispers sees the arms all the same
	session.players = { ben = { id = "ben", name = "Ben", look = session.look, role = null, number = 0.0 }, ada = { id = "ada", name = "Ada", look = session.look, role = null, number = 0.0 } }
	var lines := session.chat.lines.size()
	session.emote("openArms", -1, "ben")
	session.handle({ type = "whisper-closed", to = "ben" }, 0.0, 0)
	is_equal(session.chat.lines.size(), lines, "a hug they can still say yes to")
	session.handle({ type = "whisper-closed", to = "ben" }, 0.0, 0)
	is_equal(session.chat.lines.size(), lines + 1, "a whisper that didn't get there")

# At everyone's camp only friends and the party are heard as they come and go
func _company(session: Session) -> void:
	var sounds: Array[StringName] = []
	session.sound_wanted.connect(func(sound: StringName, _pitch: float) -> void: sounds.append(sound))
	session.you = "ada"
	session.camp = { about = { code = null } }
	var hear := func(event: Dictionary) -> Array[StringName]:
		sounds.clear()
		session.sounds.play_for(event)
		session.updates.apply(event)
		return sounds.duplicate()
	var comes := func(id: String, number: int, is_back := false) -> Array[StringName]:
		return hear.call({ type = "joined", isBack = is_back, player = { id = id, number = number, name = id, look = { species = "cat" }, pose = { x = 0.0, y = 0.0, z = 0.0, yaw = 0.0, speed = 0.0, grounded = true, low = 0 } } })
	is_equal(comes.call("ben", 1), [], "a stranger comes")
	is_equal(hear.call({ type = "left", id = "ben" }), [], "and leaves")
	is_equal(comes.call("cleo", 2), [], "someone else comes")
	session.update({ friends = { friends = [{ id = "f", player = "cleo" }] } })
	is_equal(sounds, [&"joined"], "who turns out to be a friend")
	session.update({ friends = { friends = [{ id = "f", player = "cleo", isOnline = true }] } })
	is_equal(sounds, [&"joined"], "which is only heard once")
	session.update({ friends = { friends = [{ id = "f", player = null }] } })
	var stays_away := func() -> Array[StringName]:
		sounds.clear()
		session.comings.step(ServerClock.here() + Comings.BACK_WITHIN)
		return sounds.duplicate()
	hear.call({ type = "left", id = "cleo" })
	is_equal(stays_away.call(), [&"left"], "and leaves, also if that's known already")
	session.update({ party = { members = [{ id = "m", player = "dan" }] } })
	is_equal(comes.call("dan", 3), [&"joined"], "someone of the party")
	session.arrivals = {}
	session.close_here = {}
	sounds.clear()
	session.update({ party = { members = [{ id = "m", player = "dan" }], you = "x" } })
	is_equal(sounds, [], "whoever was there before the player")
	session.camp = { about = { code = "abc" } }
	is_equal(comes.call("eve", 4), [&"joined"], "anyone at a camp of one's own")
	var lines := func() -> Array: return session.chat.lines.slice(-2).map(func(line: Dictionary) -> String: return line.tone)
	is_equal(lines.call()[-1], "joined", "with a line")
	session.chat.clear()
	# A bad connection
	var all: Array[StringName] = []
	for i in 14:
		all += hear.call({ type = "left", id = "eve" })
		session.comings.step(ServerClock.here() + Comings.BACK_WITHIN / 2)
		all += comes.call("eve", 4, true)
	is_equal([all, stays_away.call(), lines.call()], [[], [], []], "but nobody hears or reads of a moment away")
	is_equal(hear.call({ type = "left", id = "eve" }), [], "nor right away that they left")
	is_equal([stays_away.call(), lines.call()], [[&"left"], ["left"]], "only once they stay away")
	is_equal([comes.call("eve", 4), lines.call()], [[&"joined"], ["left", "joined"]], "and after that, they come anew")
	# Sent out and back at once, or as someone who looks like them, or with an older server
	session.chat.clear()
	hear.call({ type = "left", id = "eve" })
	is_equal([comes.call("eve", 4), lines.call()], [[&"left", &"joined"], ["left", "joined"]], "whoever didn't lose the connection comes anew, in that order")
	# With another name, and whoever stays is never the one who left last
	session.chat.clear()
	hear.call({ type = "left", id = "eve" })
	is_equal([comes.call("flo", 5, true), lines.call(), stays_away.call()], [[&"left", &"joined"], ["left", "joined"], []], "nobody left after someone came")
	hear.call({ type = "left", id = "flo" })
	session.clear_camp()
	is_equal(stays_away.call(), [], "at another camp, nobody hears of it")

func interface() -> void:
	var after := func(names: Array) -> Array[StringName]:
		await create_timer(0.2).timeout
		heard.clear()
		for name: StringName in names: InterfaceSounds.play(name)
		await process_frame
		await process_frame
		return heard
	is_equal(await after.call([&"tick"]), [&"tick"], "the mouse is on a button")
	is_equal(await after.call([&"click"]), [&"click"], "it's clicked")
	is_equal(await after.call([&"click", &"open"]), [&"open"], "a menu opens with it")
	is_equal(await after.call([&"switchOn", &"click"]), [&"switch_on"], "a switch")
	is_equal(await after.call([&"open", &"tick"]), [&"open"], "what comes up under the mouse")
	InterfaceSounds.play(&"tick")
	is_equal(heard, [&"open"], "for a moment")
	heard.clear()
	await after.call([&"click"])
	InterfaceSounds.play(&"close")
	is_equal(heard, [&"click"], "a menu that closes after its click")
	await after.call([&"tick"])
	for i in 2:
		await create_timer(0.03).timeout
		InterfaceSounds.play(&"tick")
	is_equal(heard, [&"tick"], "the mouse crosses a whole menu in a moment")

# Whoever sits there hears that the other one wants to play, once, and nobody else does
func _next_game(session: Session) -> void:
	var sounds: Array[StringName] = []
	session.sound_wanted.connect(func(sound: StringName, _pitch: float) -> void: sounds.append(sound))
	session.players = { ada = { name = "Ada" }, ben = { name = "Ben" } }
	session.updates.set_table(0, TableRules.empty_table("chess"))
	var over: Dictionary = TableRules.empty_table("chess").merged({ seats = ["ada", "ben"], ended = { winner = null, how = "played" } }, true)
	var hears := func(who: String, wants: Array) -> Array[StringName]:
		sounds.clear()
		session.you = who
		var event := { type = "table", table = 0, state = over.merged({ wants = wants }, true) }
		session.sounds.play_for(event)
		return sounds.duplicate()
	for who: Array in [["ada", [null, "chess"]], ["ben", ["checkers", null]]]:
		session.updates.set_table(0, over)
		is_equal(hears.call(who[0], [null, null]), [], "nobody wants to play yet")
		is_equal(hears.call(who[0], who[1]), [&"whisper"], "the other one wants to")
		is_equal(hears.call("cleo", who[1]), [], "but not from someone who watches")
		session.updates.set_table(0, over.merged({ wants = who[1] }, true))
		is_equal(hears.call(who[0], who[1]), [], "and only once")
		is_equal(hears.call(who[0], who[1].map(func(game: Variant) -> Variant: return "ticTacToe" if game else null)), [&"whisper"], "or something else")
	session.updates.set_table(0, over)
	is_equal(hears.call("ada", ["chess", null]), [], "nobody hears what they want themselves")
