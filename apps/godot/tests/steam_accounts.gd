extends "res://tests/checks.gd"
# Signing in with Steam and connecting Discord and Steam, on a server started by tools/compare/run-accounts.ts, whose Valve is as made up
# as the Steam here

const MadeUp := preload("res://tests/steam/made_up_steam.gd")
const Program := preload("res://game/net/steam/steam_program.gd")
const Faulty := preload("res://tests/faulty_api.gd")
const FOLDER := "user://test-steam-accounts"
const PATIENCE := 10.0
# At Discord, someone who cancels
const NO := "no"

# Of a server that isn't used for anything else, so nobody has an account yet
var opened: Array[String] = []
var at_discord := ""

func run() -> void:
	var ada := new_player(76561190000000001)
	await until(func() -> bool: return ada.session.account == "guest", "plays as a guest")
	is_equal(ada.session.takes_steam, true, "the server takes Steam")
	ada.session.update({ my_name = "Ada" })
	await sign_in(ada)
	await connect_discord(ada)
	await two_accounts(ada)
	await disconnects(ada)
	await ada.session.accounts.sign_out()
	is_equal([ada.session.account, ada.session.connected], ["guest", {}], "signed out")
	ada.sign_in.start()
	await until(func() -> bool: return ada.session.account == "signed-in", "and back in")
	is_equal([ada.session.person.name, ada.session.my_name], ["discord-500", "Ada"], "with the same account")
	is_equal(await ada.session.accounts.delete_account(), true, "deletes it")
	ada.sign_in.start()
	await until(func() -> bool: return ada.session.account == "signed-in", "and gets a new one")
	is_equal([ada.session.person, ada.session.connected], [{}, { discord = false, steam = true }], "that knows nothing of Discord anymore")
	remove(ada)

func new_player(id: int, device := "") -> Program:
	var folder := FOLDER.path_join(str(id) + device)
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	var steam := MadeUp.new()
	steam.id = id
	var program := Program.new(steam)
	var session := Session.new(Storage.new(folder))
	root.add_child(session)
	root.add_child(program)
	program.start(session)
	program.sign_in.opens = func(address: String) -> void:
		opened.append(address)
		if at_discord: browse(address)
	session.accounts.program.opens = false
	session.start()
	return program

func remove(program: Program) -> void:
	var steam := program.line.steam
	program.session.queue_free()
	program.free()
	steam.free()

func until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE * 1000: await process_frame
	is_true(is_so.call(), what)

# What a browser does, in which whoever is `at_discord` says yes. It ends at a page that says how it went.
func browse(address: String) -> void:
	var line := HTTPRequest.new()
	line.max_redirects = 0
	root.add_child(line)
	var cookies := PackedStringArray()
	var is_at_discord := false
	for i in 6:
		line.request(address, PackedStringArray(["Cookie: " + "; ".join(cookies)]) if cookies else PackedStringArray())
		var answer: Array = await line.request_completed
		var to := ""
		for header: String in answer[2]:
			var value := header.substr(header.find(":") + 1).strip_edges()
			if header.to_lower().begins_with("location:"): to = value
			if header.to_lower().begins_with("set-cookie:"): cookies.append(value.get_slice(";", 0))
		if "/link/" in to:
			opened.append(to)
			break
		if not is_at_discord and "state=" in to:
			is_at_discord = true
			to = "%s/callback?%s&state=%s" % [address.get_slice("/api/", 0) + Accounts.SIGN_IN, "error=access_denied" if at_discord == NO else "code=" + at_discord, to.get_slice("state=", 1).get_slice("&", 0)]
		if not to: break
		address = to
	line.queue_free()

func sign_in(ada: Program) -> void:
	var session := ada.session
	var steam: MadeUp = ada.line.steam
	session.wardrobe.count_catch({ kind = "perch", size = 20, rare = false })
	steam.gives_tickets = false
	ada.sign_in.start()
	is_equal(session.signing_in, { state = "starting" }, "asks Steam")
	await until(func() -> bool: return session.signing_in.get("state") == "no_steam", "which gives out no ticket")
	steam.gives_tickets = true
	steam.id = 1
	ada.sign_in.start()
	await until(func() -> bool: return session.signing_in.get("state") == "failed", "Valve knows nobody by this ticket")
	steam.id = 76561190000000001
	# Discord, given up for Steam
	session.accounts.sign_in()
	await until(session.accounts.program.is_waiting, "the browser is open")
	ada.sign_in.start()
	await until(func() -> bool: return session.account == "signed-in" and session.signing_in.is_empty(), "signed in with nothing to type")
	is_equal([session.connected, session.person, session.my_name, session.catches.size()], [{ discord = false, steam = true }, {}, "Ada", 1], "with what the guest had")
	is_equal(steam.open_tickets.size(), 0, "and no ticket is good anymore")

func connect_discord(ada: Program) -> void:
	var session := ada.session
	opened.clear()
	at_discord = ""
	ada.sign_in.connect_discord()
	await until(func() -> bool: return session.connecting.get("state") == "waiting", "waits for the browser")
	is_true(opened.size() == 1 and opened[0].begins_with(session.api.origin + "/api/auth/discord/connect?link="), "which opens a page of the server")
	ada.sign_in.open()
	is_equal([opened.size(), opened[0]], [2, opened[-1]], "again")
	await browse("http://127.0.0.1:%d/?grant=%s" % [ada.sign_in.door._server.get_local_port(), "x".repeat(43)])
	is_equal([opened[-1], session.connecting.get("state")], [session.api.origin + "/link/not-connected", "waiting"], "whatever else is brought there, it still waits")
	ada.sign_in.cancel()
	is_equal(session.connecting, {}, "gives up")
	opened.clear()
	at_discord = NO
	ada.sign_in.connect_discord()
	await until(func() -> bool: return opened.size() == 2, "cancels at Discord")
	is_equal([opened[-1], session.connecting], [session.api.origin + "/link/not-connected", { state = "canceled", to = "discord" }], "and the game knows")
	opened.clear()
	at_discord = "500"
	ada.sign_in.connect_discord()
	await until(func() -> bool: return opened.size() == 2, "goes to Discord and back")
	is_equal(opened[-1], session.api.origin + "/link/connected", "the browser says that it worked")
	is_equal([session.connecting, session.connected, session.person.name], [{}, { discord = true, steam = true }, "discord-500"], "and so does the game")

# Everything stays, and nobody is signed out
func disconnects(ada: Program) -> void:
	var session := ada.session
	var steam: MadeUp = ada.line.steam
	var phone := new_player(76561190000000001, "phone")
	phone.sign_in.start()
	await until(func() -> bool: return phone.session.account == "signed-in", "on another device")
	session.join({})
	await until(func() -> bool: return session.phase == "playing", "at everyone's camp")
	var before := session.you
	var phases := []
	session.changed.connect(func(what: StringName) -> void: if what in [&"phase", &"is_moving"]: phases.append("lost" if session.phase == "reconnecting" and not session.is_moving else session.phase))
	is_equal(await session.accounts.disconnect_from("discord"), "done", "disconnects Discord")
	await until(func() -> bool: return session.you != before and session.phase == "playing" and not session.is_moving, "and is still there")
	is_true(["menu", "joining", "lost"].all(func(phase: String) -> bool: return phase not in phases), "without leaving the camp or losing it: %s" % [phases])
	is_equal([session.account, session.connected, session.person, session.my_name], ["signed-in", { discord = false, steam = true }, {}, "Ada"], "and is still who they were")
	is_equal(await session.accounts.disconnect_from("steam"), "last", "but never the last one")
	is_equal(session.connected, { discord = false, steam = true }, "which stays")
	is_true(not session.is_moving and session.phase == "playing", "and the player as well")
	session.leave()
	await phone.session.accounts.check()
	is_equal([phone.session.account, phone.session.connected], ["signed-in", { discord = false, steam = true }], "the other device stays signed in")
	remove(phone)
	opened.clear()
	at_discord = "500"
	ada.sign_in.connect_discord()
	await until(func() -> bool: return session.connected.get("discord") == true, "and Discord can come back")
	var api := Faulty.give(session, { "DELETE /api/account/steam": &"lost" })
	is_equal(await session.accounts.disconnect_from("steam"), "done", "disconnects Steam, also if the answer to that gets lost")
	api.goes_wrong = { "DELETE /api/account/discord": &"nowhere" }
	is_equal([await session.accounts.disconnect_from("discord"), session.connected], ["", { discord = true, steam = false }], "but not if it never got there")
	api.goes_wrong = {}
	is_equal([session.connected, session.person.name], [{ discord = true, steam = false }, "discord-500"], "whoever is there now")
	await ada.sign_in.connect_steam()
	is_equal([session.connected, session.connecting, steam.open_tickets.size()], [{ discord = true, steam = true }, {}, 0], "which comes back as well")

# Neither ever becomes a part of the other
func two_accounts(ada: Program) -> void:
	var bee := new_player(76561190000000002)
	var session := bee.session
	await until(func() -> bool: return session.account == "guest", "someone else")
	bee.sign_in.start()
	await until(func() -> bool: return session.account == "signed-in", "with an account of their own")
	opened.clear()
	bee.sign_in.connect_discord()
	await until(func() -> bool: return opened.size() == 2, "goes to Discord as the first one")
	is_equal([session.connecting, opened[-1]], [{ state = "taken", to = "discord" }, session.api.origin + "/link/not-connected"], "whose account it stays")
	is_equal([session.connected, ada.session.connected], [{ discord = false, steam = true }, { discord = true, steam = true }], "nothing has changed")
	(ada.line.steam as MadeUp).id = 76561190000000003
	await ada.sign_in.connect_steam()
	is_equal(ada.session.connecting, { state = "other", to = "steam" }, "nor does an account get another Steam")
	(ada.line.steam as MadeUp).id = 76561190000000001
	is_equal(await session.accounts.delete_account(), true, "the second account goes")
	is_equal(session.connecting, {}, "and what was said about it")
	remove(bee)
