extends "res://tests/checks.gd"
# What Steam's version does with Steam, with one that's made up: tests/steam/made_up_steam.gd. Signing in needs a server: tests/steam_accounts.gd

const MadeUp := preload("res://tests/steam/made_up_steam.gd")
const Program := preload("res://game/net/steam/steam_program.gd")
const SteamStatus := preload("res://game/net/steam/steam_status.gd")
const CODE := "BCDFGH"
const FOLDER := "user://test-steam"
const NOT_CONNECTED := "/link/not-connected"

# A server that says of a browser's grant what's in `knows`, and otherwise that it isn't one
class MadeUpApi extends Api:
	const PAGE := "/api/auth/discord/connect?link="
	var knows: Dictionary[String, Dictionary] = {}
	var has_discord := false
	# How many frames each answer takes
	var takes := 1
	func ask(method: String, path: String, body: Variant = null, _more: Dictionary = {}) -> Dictionary:
		for i in takes: await Engine.get_main_loop().process_frame
		if path == Accounts.ADDRESS: return said({ status = "signed-in", id = "one", person = null, connected = { discord = has_discord, steam = true }, revision = 0, save = null, steam = true })
		if method == "POST" and path == "/api/account/discord": return said({ page = PAGE + "x".repeat(43), seconds = 600 })
		if path != "/api/account/discord": return said({}, 404)
		return knows.get(body.grant, said({ error = "nobody" }, 400))
	static func said(words: Dictionary, status := 200) -> Dictionary: return { status = status, bytes = PackedByteArray(), body = words }

func run() -> void:
	clear(FOLDER)
	without_steam()
	folders()
	bring_all_or_nothing()
	bring_only_theirs()
	await tickets()
	presence()
	await invitations()
	await connects()
	await pages()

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

# One of the files can't be read, which stands for a full disk or whatever else goes wrong in the middle of it
func bring_all_or_nothing() -> void:
	if OS.get_name() != "Linux": return
	var all := FOLDER.path_join("all")
	var usual := Storage.new(FOLDER.path_join("usual"))
	var steam := MadeUp.new()
	steam.id = 76561190000000001
	var program := Program.new(steam)
	var own := all.path_join(str(steam.id))
	for makes_something: bool in [false, true]:
		usual.write(Storage.GUEST, { name = "Ada" })
		usual.write(Storage.VOLUMES, { a = 60 })
		usual.write(Storage.COOKIES, { a = "secret" })
		FileAccess.set_unix_permissions(usual.path_of(Storage.VOLUMES), 0 as FileAccess.UnixPermissionFlags)
		is_equal(program.folder(all, usual.folder), own, "goes on without it")
		FileAccess.set_unix_permissions(usual.path_of(Storage.VOLUMES), Storage.ONLY_ME)
		is_equal([Array(DirAccess.get_directories_at(all)), Array(DirAccess.get_files_at(own))], [[str(steam.id)], []], "with nothing half there")
		# As the game does by itself
		Storage.new(own).write(Storage.ISLAND, { size = "small", seed = 7 })
		if makes_something: Storage.new(own).write(Storage.GUEST, { name = "Bee" })
		# Ended in the middle of it, another time
		Storage.new(own + Program.UNFINISHED).write(Storage.GUEST, {})
		var saved := Storage.new(program.folder(all, usual.folder))
		is_equal([saved.read_part(Storage.GUEST).name, saved.read_part(Storage.COOKIES).get("a"), saved.read_part(Storage.VOLUMES).get("a")], ["Bee", null, null] if makes_something else ["Ada", "secret", 60.0], "brings it the next time, unless there's something of their own")
		is_equal(Array(DirAccess.get_directories_at(all)), [str(steam.id)], "and leaves nothing behind")
		is_equal(usual.read_part(Storage.GUEST).name, "Ada", "the usual one stays as it was")
		clear(FOLDER)
	program.free()
	steam.free()

# What somebody else saves with the usual program later isn't the first Steam player's
func bring_only_theirs() -> void:
	var all := FOLDER.path_join("all")
	var usual := Storage.new(FOLDER.path_join("usual"))
	var steam := MadeUp.new()
	steam.id = 76561190000000001
	var program := Program.new(steam)
	var own := program.folder(all, usual.folder)
	usual.write(Storage.GUEST, { name = "Bee" })
	usual.write(Storage.COOKIES, { a = "secret" })
	program.folder(all, usual.folder)
	is_equal([Storage.new(own).read_part(Storage.GUEST), Storage.new(own).read_part(Storage.COOKIES)], [{}, {}], "when there was nothing at the first start, nothing comes later")
	Program._remove(own)
	# Another player's first start ended in the middle of it, and the usual program is just writing
	DirAccess.make_dir_recursive_absolute(all.path_join("76561190000000002" + Program.UNFINISHED))
	DirAccess.copy_absolute(usual.path_of(Storage.GUEST), usual.path_of(Storage.GUEST) + ".new")
	program.folder(all, usual.folder)
	is_equal(Storage.new(own).read_part(Storage.GUEST).get("name"), "Bee", "who never got a folder doesn't count as the first one")
	is_equal(Array(DirAccess.get_files_at(own)).filter(func(file: String) -> bool: return file.ends_with(".new")), [], "and what isn't all there stays where it is")
	program.free()
	steam.free()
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
	session.account = "signed-in"
	is_equal(after.call(tells), {}, "nor while the server hasn't said yet whether they can")
	session.privacy = Privacy.DEFAULT_PRIVACY
	is_equal(after.call(tells).is_empty(), false, "they can, as soon as it has")
	session.privacy = {}
	session.account = "guest"
	is_equal(after.call(tells).is_empty(), false, "and guests have nothing to choose")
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
	session.camp_calls.is_invited = false
	BrowserPage.is_covered = false
	var asked := []
	session.name_wanted.connect(func() -> void: asked.append(session.target))
	program._process(0)
	is_equal([session.phase, asked], ["menu", [{}]], "whoever has no name yet is asked for one")
	is_equal(session.camp_calls.is_invited, true, "also if the game still loads, and only asks later")
	session.update({ my_name = "Mochi" })
	steam.join_game_requested.emit(1, "-- --camp=everyone")
	program._process(0)
	is_equal([session.phase, asked.size()], ["joining", 1], "and goes there")
	BrowserPage.is_covered = true
	program.free()
	session.queue_free()
	await process_frame
	steam.free()
	clear(FOLDER)

# What a browser brings while the player connects their Discord
func connects() -> void:
	var steam := MadeUp.new()
	var program := Program.new(steam)
	var session := Session.new(Storage.new(FOLDER.path_join("connects")), "http://127.0.0.1:1")
	var api := MadeUpApi.new(session.storage, session.api.origin)
	session.api.free()
	session.api = api
	session.add_child(api)
	program.start(session)
	var connect_box := program.sign_in
	connect_box.opens = func(_address: String) -> void: pass
	var state := func() -> String: return session.connecting.get("state", "")
	await connect_box.connect_discord()
	is_equal(state.call(), "waiting", "waits for the browser")
	api.knows.many = MadeUpApi.said({ error = "too often" }, 429)
	for made_up: String in ["made-up", "many"]:
		is_equal(await connect_box._take(made_up), api.origin + NOT_CONNECTED, "something else on this computer brings one that's " + made_up)
		is_equal([state.call(), connect_box.door._server.is_listening()], ["waiting", true], "and it still waits")
	# At the same time as the real one, and answered after it
	api.knows.good = MadeUpApi.said({ result = "done" })
	api.has_discord = true
	var later: Array[String] = []
	var late := func() -> void: later.append(await connect_box._take("late"))
	api.knows.late = MadeUpApi.said({ error = "?" }, 500)
	api.takes = 3
	late.call()
	api.takes = 1
	is_equal(await connect_box._take("good"), api.origin + "/link/connected", "the browser is back")
	for i in 5: await process_frame
	is_equal([state.call(), session.connected.get("discord"), later], ["", true, [api.origin + NOT_CONNECTED]], "connected, whatever else comes")
	api.has_discord = false
	await connect_box.connect_discord()
	api.knows.no = MadeUpApi.said({ result = "canceled" })
	is_equal([await connect_box._take("no"), state.call(), connect_box.door._server.is_listening()], [api.origin + NOT_CONNECTED, "canceled", false], "they said no at Discord")
	await connect_box.connect_discord()
	var began := ServerClock.here()
	connect_box.step(began + 590_000)
	is_equal(state.call(), "waiting", "waits for as long as the page is good")
	api.takes = 3
	late.call()
	connect_box.step(began + 601_000)
	is_equal(state.call(), "waiting", "and until the server has said something about whoever was just there")
	for i in 5: await process_frame
	api.takes = 1
	await connect_box.connect_discord()
	connect_box.step(ServerClock.here() + 601_000)
	is_equal([state.call(), connect_box.door._server.is_listening()], ["over", false], "and not longer")
	await connect_box.connect_discord()
	var both := func() -> void: later.append(await connect_box._take("good"))
	both.call()
	connect_box.cancel()
	api.has_discord = true
	for i in 5: await process_frame
	is_equal([later[-1], state.call(), session.connected.get("discord")], [api.origin + "/link/connected", "", true], "canceled when it had just worked")
	program.free()
	session.free()
	steam.free()
	clear(FOLDER)

# On a Steam Deck, nobody would see a browser behind the game
func pages() -> void:
	is_equal(scripts_with("shell_open", "res://game"), ["res://game/net/web_page.gd"], "one place opens pages")
	var steam := MadeUp.new()
	steam.is_big = true
	var program := Program.new(steam)
	var session := Session.new(Storage.new(FOLDER.path_join("pages")), "http://127.0.0.1:1")
	program.start(session)
	WebPage.open("https://pawfire.xyz/terms")
	session.signing_in = { state = "waiting", code = "ABCD-EFGH" }
	session.accounts.program.open()
	is_equal(steam.pages, ["https://pawfire.xyz/terms", "http://127.0.0.1:1/link?code=ABCD-EFGH"], "in Steam's own browser")
	steam.pages.clear()
	for i in 3: WebPage.open("https://pawfire.xyz/privacy")
	is_equal(steam.pages, ["https://pawfire.xyz/privacy"], "once for a button that's held or pressed several times")
	# By the same clock, as a timer runs out early after a frame that took long
	var until := Time.get_ticks_msec() + WebPage.PAUSE + 100
	while Time.get_ticks_msec() < until: await process_frame
	WebPage.open("https://pawfire.xyz/privacy")
	is_equal(steam.pages.size(), 2, "and again for whoever asks for it later")
	root.add_child(program)
	root.remove_child(program)
	is_equal(WebPage.shows.is_valid(), false, "until Steam is gone")
	program.free()
	session.free()
	steam.free()
	clear(FOLDER)
