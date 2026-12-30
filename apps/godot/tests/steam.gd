extends "res://tests/checks.gd"
# What Steam's version does with Steam, with one that's made up: tests/steam/made_up_steam.gd. Signing in needs a server: tests/steam_accounts.gd

const MadeUp := preload("res://tests/steam/made_up_steam.gd")
const Program := preload("res://game/net/steam/steam_program.gd")
const SteamStatus := preload("res://game/net/steam/steam_status.gd")
const CODE := "BCDFGH"
const FOLDER := "user://test-steam"

func run() -> void:
	clear(FOLDER)
	without_steam()
	folders()
	await tickets()
	presence()
	await invitations()
	servers()

func clear(folder: String) -> void:
	for inside in DirAccess.get_directories_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): clear(folder.path_join(inside))
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)

func without_steam() -> void:
	is_equal([OS.has_feature("steam"), ClassDB.class_exists("Steam")], [false, false], "only Steam's version has any of it")
	var steam := MadeUp.new()
	steam.is_there = false
	var program := Program.new(steam)
	is_equal([program.line.is_open(), program.folder(FOLDER)], [false, Storage.USUAL], "without Steam, the game goes on with the usual folder")
	program.line.step()
	program.line.tell({ "status": "?" })
	is_equal([program.line.player(), program.line.is_big(), program.line.show_page("https://pawfire.xyz"), steam.tellings], ["", false, false, 0], "and nothing is asked or told")
	program.free()
	steam.free()

func folders() -> void:
	var usual := Storage.new(FOLDER.path_join("usual"))
	usual.write(Storage.GUEST, { name = "Ada" })
	usual.write(Storage.COOKIES, { a = "secret" })
	usual.write(Storage.COUNTER, { id = "one" })
	var ids: Array[int] = [76561190000000001, 76561190000000002]
	for i in 2:
		var steam := MadeUp.new()
		steam.id = ids[i]
		var program := Program.new(steam)
		is_equal(steam.app, JSON.parse_string(FileAccess.get_file_as_string("res://tools/steam/app.json")).app, "says which app it is")
		var own := program.folder(FOLDER.path_join("all"), usual.folder)
		is_equal(own, FOLDER.path_join("all").path_join(str(ids[i])), "a folder for each player")
		var saved := Storage.new(own)
		is_equal([saved.read_part(Storage.GUEST).get("name"), saved.read_part(Storage.COOKIES).get("a"), saved.read_part(Storage.COUNTER).is_empty()], ["Ada", "secret", true] if i == 0 else [null, null, true], "the first one goes on with what was there, player %d" % (i + 1))
		if i == 0 and OS.get_name() == "Linux": is_equal(FileAccess.get_unix_permissions(saved.path_of(Storage.COOKIES)), Storage.ONLY_ME, "readable by nobody else")
		saved.write(Storage.GUEST, { name = "Player %d" % i })
		is_equal([program.folder(FOLDER.path_join("all"), usual.folder), Storage.new(own).read_part(Storage.GUEST).name], [own, "Player %d" % i], "which is only copied once")
		program.free()
		steam.free()
	is_equal(usual.read_part(Storage.GUEST).name, "Ada", "and the usual one stays as it was")
	clear(FOLDER)

func tickets() -> void:
	var steam := MadeUp.new()
	var program := Program.new(steam)
	root.add_child(program)
	var ticket: Dictionary = await program.line.ticket()
	is_equal(ticket.words, str(steam.id).to_utf8_buffer().hex_encode(), "a ticket, without what's only room in it")
	is_equal(steam.open_tickets.size(), 1, "good until the server has seen it")
	program.line.cancel_ticket(ticket.number)
	is_equal(steam.open_tickets.size(), 0, "and not after that")
	steam.gives_tickets = false
	is_equal([await program.line.ticket(), steam.open_tickets.size()], [{}, 0], "Steam gives out none")
	steam.steam_shutdown.emit()
	is_equal([program.line.is_open(), await program.line.ticket()], [false, {}], "Steam was closed, and the game goes on")
	program.free()
	steam.free()

func at(session: Session, about: Dictionary, others := 0, is_mine := false) -> void:
	var players := { me = { isOwner = is_mine } }
	for i in others: players[str(i)] = { isOwner = false }
	session.update({ phase = "playing", you = "me", camp = { about = Camps.EVERYONES_CAMP.merged(about, true) } })
	session.players = players

# As Discord has it, see tests/discord.gd
func presence() -> void:
	var steam := MadeUp.new()
	var program := Program.new(steam)
	var session := Session.new(Storage.new(FOLDER.path_join("presence")))
	program.start(session)
	var status: SteamStatus = program.status
	var now := [100_000]
	var after := func(ms: int) -> Dictionary:
		now[0] += ms
		status.step(now[0])
		return steam.presence
	var tells := SteamStatus.TELLS_EVERY
	is_equal([after.call(tells), steam.tellings], [{}, 0], "nothing in the menu")
	at(session, {}, 2)
	is_equal(after.call(tells), {
		"steam_display": "#Camp", "status": "Everyone's camp: On the island", "camp": "Everyone's camp", "does": "On the island", "here": "3", "size": "100",
		"steam_player_group": "everyone", "steam_player_group_size": "3", "connect": "-- --camp=everyone",
	}, "everyone's camp")
	var tellings := steam.tellings
	is_equal([after.call(tells).size(), steam.tellings], [9, tellings], "told once")
	at(session, {}, 3)
	is_equal(after.call(300)["here"], "4", "someone comes")
	at(session, {}, 4)
	is_equal(after.call(300)["here"], "4", "and another one right after, which can wait")
	is_equal([after.call(tells)["here"], steam.tellings], ["5", tellings + 4], "for not more to be told than what's different")
	at(session, { code = CODE, name = "Foxes", isPublic = true, size = 4 }, 2)
	is_equal([after.call(tells)["connect"], steam.presence["steam_player_group"], steam.presence["camp"]], ["-- --camp=" + CODE, CODE, "Foxes"], "an open camp")
	at(session, { code = CODE, name = "Foxes", isPublic = true, size = 4 }, 3)
	is_equal(after.call(tells).has("connect"), false, "nobody can join where there's no room")
	for is_mine: bool in [false, true]:
		at(session, { code = CODE, name = "Secret", isPublic = false, size = 4 }, 1, is_mine)
		is_equal([after.call(tells)["camp"], steam.presence["here"]], [CampStatus.INVITE_ONLY, "2"], "an invite-only camp, mine: %s" % is_mine)
		is_true(not str(steam.presence).contains(CODE) and not str(steam.presence).contains("Secret"), "neither its name nor its code are anywhere")
	Settings.change({ &"discord_own": true }, false)
	is_equal([after.call(tells)["camp"], steam.presence["connect"]], ["Secret", "-- --camp=" + CODE], "unless its owner wants others to come")
	Settings.change({ &"discord_join": false }, false)
	after.call(tells)
	is_true(not str(steam.presence).contains(CODE), "without joining, there's no code either")
	for change: Dictionary in [{ &"discord": false }, { &"discord_camp": false }]:
		Settings.change({ &"discord": true, &"discord_camp": true }, false)
		is_equal(after.call(tells).is_empty(), false, "shown")
		Settings.change(change, false)
		is_equal(after.call(300), {}, "and gone right away: %s" % change)
	Settings.change(Settings.page_of(&"privacy", Settings.usual), false)
	session.privacy = Privacy.DEFAULT_PRIVACY.merged({ seen = "online" }, true)
	is_equal(after.call(tells), {}, "friends can't see where they are")
	session.privacy = {}
	is_equal(after.call(tells).is_empty(), false, "they can")
	session.ghost = { hidden = true, flying = false }
	is_equal(after.call(300), {}, "someone who looks after the game, unseen")
	program.free()
	session.free()
	steam.free()

func invitations() -> void:
	for link: String in ["-- --camp=BCDFGH", "--camp=BCDFGH", "\"C:\\Pawfire.exe\" -- --camp=BCDFGH --other"]: is_equal(SteamStatus.asked_for(link), CODE, link)
	is_equal(SteamStatus.asked_for("-- --camp=everyone"), CampCalls.EVERYONES, "everyone's")
	for link: String in ["", "--camp=", "--camp=BCD/../x", "--server=http://example.com", "x--camp=BCDFGH"]: is_equal(SteamStatus.asked_for(link), "", "nothing in '%s'" % link)
	var steam := MadeUp.new()
	steam.launched = "-- --camp=" + CODE
	var program := Program.new(steam)
	var session := Session.new(Storage.new(FOLDER.path_join("invited")), "http://127.0.0.1:1")
	root.add_child(session)
	program.start(session)
	session.camp_calls.start()
	is_equal([session.camp_calls.is_invited, session.target.get("code")], [true, CODE], "started by joining a friend")
	steam.join_game_requested.emit(1, "-- --camp=everyone")
	program._process(0)
	is_equal(session.phase, "menu", "waits until there's something to see")
	BrowserPage.is_covered = false
	program._process(0)
	is_equal(session.phase != "menu", true, "and goes there")
	BrowserPage.is_covered = true
	program.free()
	session.queue_free()
	await process_frame
	steam.free()
	clear(FOLDER)

# With Steam, nobody can have a friend start the game with a server of theirs
func servers() -> void:
	for address: String in ["http://127.0.0.1:4000", "http://localhost:3002", "http://localhost"]: is_true(ServerAddress.is_here(address), "here: " + address)
	for address: String in ["https://example.com", "http://127.0.0.1.example.com", "http://localhost@example.com", "http://localhost:1@example.com", "http://localhost:80/x", "x http://localhost"]: is_true(not ServerAddress.is_here(address), "not here: " + address)
