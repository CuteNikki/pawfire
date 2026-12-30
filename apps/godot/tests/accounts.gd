extends "res://tests/checks.gd"
# Accounts, friends, parties, camps of one's own and moderation, on a server started by tools/compare/run-accounts.ts

const PATIENCE := 10.0
# At a Discord made up by the script, the code is who signs in. The last one runs the game.
const IDS := { ada = "100", bee = "200", dev = "900" }

var ada: Session
var bee: Session
var cat: Session
var dev: Session
var sounds := {}
# Ada plays with the interface, which knows everything only from the bridge
var bridge: SessionBridge
var game: PawfireGame

func run() -> void:
	ada = new_player("ada", "ada")
	bee = new_player("bee", "bee")
	cat = new_player("cat", "cat")
	dev = new_player("dev", "dev")
	bridge = SessionBridge.new(ada)
	game = PawfireGame.new(ada)
	Ui.game = game
	for session: Session in [ada, bee, cat, dev]: await until(func() -> bool: return session.account == "guest", "plays as a guest")
	await sign_in_everyone()
	await is_shown("sign_in_everyone")
	await sign_in_with_the_program()
	await is_shown("sign_in_with_the_program")
	await share_a_save()
	await is_shown("share_a_save")
	await have_a_camp()
	await is_shown("have_a_camp")
	await make_friends()
	await is_shown("make_friends")
	await have_a_party()
	await is_shown("have_a_party")
	await keep_secrets()
	await is_shown("keep_secrets")
	await keep_someone_out()
	await is_shown("keep_someone_out")
	await have_help_with_a_camp()
	await is_shown("have_help_with_a_camp")
	await look_after_the_game()
	await is_shown("look_after_the_game")
	await end_accounts()
	await is_shown("end_accounts")
	Ui.game = UiGame.new()
	await process_frame
	for session: Session in [ada, bee, cat, dev]: session.free()

func is_shown(after: String) -> void:
	await process_frame
	await process_frame
	var state := UiState.the
	for part: StringName in SessionBridge.SAME + SessionBridge.NAMES: is_equal(state.get(part), ada.get(part), "the interface shows '%s' after %s" % [part, after])
	is_equal([state.players.keys(), state.chat], [ada.players.keys(), ada.chat.lines], "and who is there, and the chat")
	is_equal(state.about(), ada.camp.get("about", {}), "and the camp")

func new_player(called: String, folder_name: String) -> Session:
	var folder := "user://test-accounts/" + folder_name
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	var session := Session.new(Storage.new(folder))
	sounds[session] = []
	session.sound_wanted.connect(func(sound: StringName, _pitch: float) -> void: sounds[session].append(sound))
	root.add_child(session)
	session.update({ my_name = called.capitalize() })
	session.start()
	return session

func until(is_so: Callable, what: String, patience := PATIENCE) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < patience * 1000: await process_frame
	is_true(is_so.call(), what)

func lines_of(session: Session) -> Array:
	return session.chat.lines.map(func(line: Dictionary) -> String: return "".join(line.parts.map(func(part: Dictionary) -> String: return part.text)))

func says(session: Session, text: String) -> void:
	await until(func() -> bool: return text in lines_of(session), "'%s'" % text)
	if text not in lines_of(session): printerr("    the last lines: ", lines_of(session).slice(-4))

func type(session: Session, text: String) -> void:
	if session == ada:
		ChatTalk.send(text)
		return
	var input := ChatInput.new(session)
	input.type(text)
	input.submit()

# What a browser does on the way to Discord and back
func sign_in(session: Session, id: String) -> void:
	var line := HTTPRequest.new()
	line.max_redirects = 0
	root.add_child(line)
	line.request(session.api.origin + Accounts.SIGN_IN, session.api.headers())
	var answer: Array = await line.request_completed
	session.api.keep_cookies(answer[2])
	var state := ""
	for header: String in answer[2]: if header.to_lower().begins_with("location:"): state = header.get_slice("state=", 1).get_slice("&", 0).strip_edges()
	line.request("%s%s/callback?code=%s&state=%s" % [session.api.origin, Accounts.SIGN_IN, id, state], session.api.headers())
	answer = await line.request_completed
	session.api.keep_cookies(answer[2])
	line.queue_free()
	await session.accounts.check()

func sign_in_everyone() -> void:
	ada.wardrobe.set_hat("frog")
	ada.wardrobe.keep()
	ada.wardrobe.count_catch({ kind = "perch", size = 20, rare = false })
	var was: Dictionary = ada.look
	var caught: Dictionary = ada.catches
	is_equal(caught.size(), 1, "caught something as a guest")
	await sign_in(ada, IDS.ada)
	is_equal([ada.account, ada.person.name], ["signed-in", "discord-100"], "signed in")
	is_equal([ada.look, ada.catches, ada.my_name], [was, caught, "Ada"], "with what the guest had")
	is_equal(ada.storage.read_guest().catches, {}, "which moved into the account")
	is_equal(ada.privacy, Privacy.DEFAULT_PRIVACY, "and the usual privacy")
	await sign_in(bee, IDS.bee)
	await sign_in(dev, IDS.dev)
	is_equal(Storage.new("user://test-accounts/ada").read_part(Storage.COOKIES).size(), 1, "stays signed in on this device")
	for session: Session in [ada, bee, dev]: await until(func() -> bool: return not session.accounts.is_news(), "the server has it")

# What the page that the program opens is for: this browser is signed in already, sees who asks, and answers
func answer_page(browser: Session, code: String, says: String, is_here := false) -> String:
	var leads_to := func(address: String, headers: PackedStringArray, method := HTTPClient.METHOD_GET, fields := "") -> String:
		var line := HTTPRequest.new()
		line.max_redirects = 0
		root.add_child(line)
		line.request(address, headers, method, fields)
		var answer: Array = await line.request_completed
		line.queue_free()
		for header: String in answer[2]: if header.to_lower().begins_with("location:"): return header.substr(header.find(":") + 1).strip_edges()
		return ""
	var headers := browser.api.headers()
	# What the page remembers when the program itself has opened it
	if is_here: headers[headers.find(Array(headers).filter(func(one: String) -> bool: return one.begins_with("Cookie:"))[0])] += "; program-code=%s.here" % code
	var to: String = await leads_to.call(browser.api.origin + "/link/answer", headers + PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]), HTTPClient.METHOD_POST, "code=%s&account=%s&answer=%s" % [code, browser.accounts.copy.id, says])
	if to.begins_with("http://%s:" % SignInDoor.HERE) and "grant=" in to: to = await leads_to.call(to, PackedStringArray())
	return to.get_slice("/link/", 1) if "/link/" in to else ""

func sign_in_with_the_program() -> void:
	var other := new_player("ada", "ada-3")
	await until(func() -> bool: return other.account == "guest", "a program without an account")
	if (await other.api.ask("POST", ProgramSignIn.CANCEL, { secret = ProgramSignIn.new_secret() })).status == HTTPClient.RESPONSE_NOT_FOUND:
		other.accounts.sign_in()
		await until(func() -> bool: return other.signing_in.get("state") == "too_old", "a server that can't do that yet")
		other.queue_free()
		print("  This server can't sign in programs, so that isn't tested")
		return
	var program := other.accounts.program
	program.opens = false
	for says: String in ["no", "nothing", "yes", "here"]:
		if says == "here": await other.accounts.sign_out()
		other.accounts.sign_in()
		await until(program.is_waiting, "waits with a code")
		is_equal(other.signing_in.address, other.api.origin.trim_prefix("http://") + "/link", "and where to type it")
		var code: String = other.signing_in.code
		var secret := program.secret
		if says == "nothing":
			program.cancel()
			is_equal([other.signing_in, program.secret], [{}, ""], "gives up")
			await create_timer(0.3).timeout
			is_equal(await answer_page(ada, code, "yes"), "", "and nobody gets in with that anymore")
			continue
		is_equal(other.signing_in.is_easy, true, "a browser here can do without the code")
		if says == "here":
			# From here on only the browser can tell the program
			program.ask_every = 1e9
			program.ask_at = INF
		is_equal(await answer_page(ada, code, "yes" if says == "here" else says, says == "here"), "declined" if says == "no" else "done", "answered in the browser")
		if says != "here": program.ask_now()
		await until(func() -> bool: return not program.is_waiting() and not other.signing_in.get("state") == "starting", "hears that")
		is_equal([other.signing_in, program.secret], [{} if says != "no" else { state = "over" }, ""], "and forgets the secret")
		is_true(not secret in str(other.storage.read_part(Storage.COOKIES)), "which was never saved")
	is_equal([other.account, other.person.name, other.my_name], ["signed-in", "discord-100", "Ada"], "signed in as whoever said yes")
	var file := other.storage.path_of(Storage.COOKIES)
	is_equal(other.storage.read_part(Storage.COOKIES).keys(), [other.api.origin], "kept for this server only")
	if OS.get_name() == "Linux": is_equal(FileAccess.get_unix_permissions(file), Storage.ONLY_ME, "and readable by nobody else")
	is_equal(Api.new(Storage.new("user://test-accounts/ada-3"), "http://127.0.0.1:1").cookies, {}, "so that others don't get it")
	is_equal(await other.accounts.sign_out(), true, "signs out")
	is_equal([other.account, other.api.cookies, ada.account], ["guest", {}, "signed-in"], "only there")
	other.queue_free()

# Two devices with the same account change something at the same time
func share_a_save() -> void:
	var other := new_player("someone", "ada-2")
	await sign_in(other, IDS.ada)
	is_equal([other.look, other.my_name], [ada.look, "Ada"], "the same on another device")
	other.wardrobe.change({ clothes = "none" })
	other.wardrobe.set_species("fox" if "fox" in Looks.SPECIES_COATS else "dog")
	await until(func() -> bool: return not other.accounts.is_news(), "saved there")
	ada.update({ my_name = "Adah" })
	await until(func() -> bool: return not ada.accounts.is_news(), "saved here")
	is_equal([ada.my_name, ada.look.species], ["Adah", other.look.species], "with both changes")
	await other.accounts.check()
	is_equal([other.my_name, other.accounts.copy.revision], ["Adah", ada.accounts.copy.revision], "also there")
	is_equal(await other.accounts.sign_out(), true, "signs out")
	is_equal([other.account, other.my_name, other.catches], ["guest", "Someone", {}], "and is who they were")
	other.queue_free()
	ada.update({ my_name = "Ada" })
	await until(func() -> bool: return not ada.accounts.is_news(), "called Ada again")

func have_a_camp() -> void:
	is_equal(await ada.camp_calls.read_own(), null, "no camp yet")
	var details := { name = "Cozy corner", isPublic = true, accountsOnly = false, voice = false, size = 6, tags = ["quiet"], island = "small", seed = 77 }
	var made := await ada.camp_calls.make(details, [{ type = "weather", change = "fog" }])
	is_equal([made.name, Camps.parse_code(made.code)], ["Cozy corner", made.code], "a camp")
	is_equal((await bee.camp_calls.find(made.code)).seed, 77, "found by its code")
	is_equal(await bee.camp_calls.find("BBBBBB"), null, "there's no other one")
	await game.read_camps()
	is_equal([UiState.the.camps.mine.code, UiState.the.is_camps_unreachable], [made.code, false], "on the list")
	is_equal(await ada.camp_calls.change_own(details.merged({ name = "Cozier corner" }, true), [{ type = "season", change = "winter" }]), true, "changed")
	is_equal((await ada.camp_calls.read_own()).camp.name, "Cozier corner", "to that")
	# The island is made before anything of the camp is shown, however long it takes
	var order := []
	ada.make_island = func(size: String, its_seed: int) -> void:
		order.append([size, its_seed, ada.phase])
		await create_timer(0.3).timeout
		order.append("made")
	ada.changed.connect(func(what: StringName) -> void: if what == &"phase": order.append(ada.phase))
	ada.join({ code = made.code, name = "" })
	await until(func() -> bool: return ada.phase == "playing", "goes there")
	is_equal(order, ["joining", ["small", 77, "joining"], "made", "playing"], "once the island is there")
	ada.make_island = Callable()
	is_equal([ada.camp.mayChange, ada.weather(), ada.season(), ada.target], [true, "fog", "winter", { code = made.code, name = "Cozier corner" }], "how it was made")
	bee.join({ code = made.code, name = "" })
	cat.join({ code = made.code, name = "" })
	await until(func() -> bool: return ada.players.size() == 3 and bee.phase == "playing" and cat.phase == "playing", "others come")
	await says(ada, "Cat joined")
	is_equal(bee.camp.mayChange, false, "who can't change it")
	type(bee, "/weather rain")
	await says(bee, ChatInput.ONLY_TEAM)
	type(ada, "/seed 78")
	await until(func() -> bool: return bee.island.seed == 78 and ada.island.seed == 78, "another island for everyone")

func make_friends() -> void:
	type(ada, "/friend add @bee")
	await says(ada, "You asked Bee to be friends")
	await until(func() -> bool: return bee.friends.get("asking", []).size() == 1, "she hears it")
	is_true(&"asked" in sounds[bee], "with a sound")
	await until(func() -> bool: return ada.friends.get("asked", []).size() == 1, "she knows that she asked")
	is_equal([bee.friend_calls.relation_to(ada.you), ada.friend_calls.relation_to(bee.you)], ["asking", "asked"], "what they are now")
	type(bee, "/friend accept Ada")
	await says(bee, "You and Ada are friends now")
	await until(func() -> bool: return ada.friends.friends.size() == 1 and bee.friends.friends.size() == 1, "friends")
	is_equal(FriendCalls.status_of(ada.friends.friends[0]), "Here with you", "where she is")
	type(ada, "/friend add @cat")
	await says(ada, "Cat plays without an account, and needs one to be friends")
	bee.leave()
	await until(func() -> bool: return FriendCalls.status_of(ada.friends.friends[0]) == "In the menu", "she went to the menu")
	is_equal(FriendCalls.status_of(bee.friends.friends[0]), "At Cozier corner", "and sees where her friend is")
	type(ada, "/w bee are you coming back?")
	await says(bee, "are you coming back?")
	is_equal(bee.last_whisper, bee.friends.friends[0].id, "from a friend, in the menu")
	type(bee, "/w ada soon")
	await says(ada, "soon")
	is_equal(await bee.accounts.change_privacy({ whispers = "nobody" }), true, "no more whispers")
	type(ada, "/w bee hello?")
	await says(ada, "Bee doesn't take whispers right now, so they didn't get that")
	await bee.accounts.change_privacy({ whispers = "everyone" })
	is_equal(await ada.friend_calls.invite(ada.friends.friends[0].id), true, "invites her")
	await until(func() -> bool: return bee.friends.friends[0].invites, "which she sees")
	bee.voices.set_volume(bee.friends.friends[0].id, 60)
	is_equal(Storage.new("user://test-accounts/bee").read_part(Storage.VOLUMES).values(), [60], "how loud a friend is, is kept")

func have_a_party() -> void:
	is_equal(await ada.party_calls.invite(ada.friends.friends[0].id, "Bee"), true, "invites a friend")
	await until(func() -> bool: return bee.party_invites.size() == 1, "she hears it in the menu")
	await says(bee, "Ada invites you to their party. Answer under Party")
	type(bee, "/party join Ada")
	await says(bee, "You joined the party of Ada")
	await until(func() -> bool: return ada.party.members.size() == 2 and bee.party.get("members", []).size() == 2, "a party")
	is_equal([ada.party_calls.is_leader(), bee.party_calls.is_leader(), ada.party_calls.others()[0].name], [true, false, "Bee"], "whose it is")
	type(bee, "/pc hello party")
	await says(ada, "hello party")
	is_equal(ada.chat.lines[-1].tone, "party", "in the chat")
	type(ada, "/party invite @cat")
	await until(func() -> bool: return cat.party_invites.size() == 1, "guests can come, too")
	type(cat, "/party join ada")
	await until(func() -> bool: return cat.party.get("members", []).size() == 3, "three of them")
	# Whoever comes along goes where the leader goes
	await cat.party_calls.set_comes_along(true)
	await bee.party_calls.set_comes_along(true)
	ada.move_to_camp({})
	await until(func() -> bool: return ada.phase == "playing" and Camps.is_hub(ada.camp.about), "the leader goes to everyone's camp")
	await until(func() -> bool: return cat.camp.get("about") and Camps.is_hub(cat.camp.about) and bee.phase == "playing", "the others go along")
	await says(cat, "You went along with Ada")
	is_true("hello party" in lines_of(ada) and "Cat joined" not in lines_of(ada), "only what the party wrote comes along")
	type(ada, "/party public")
	await until(func() -> bool: return bee.party.isPublic, "for everyone")
	is_equal((await dev.party_calls.read_public()).size(), 1, "on the list")
	type(ada, "/party promote bee")
	await says(bee, "You lead the party now")
	type(bee, "/party kick cat")
	await until(func() -> bool: return cat.party.is_empty(), "one less")
	type(ada, "/party leave")
	await says(ada, "You left the party")
	await until(func() -> bool: return ada.party.is_empty(), "and out")
	type(bee, "/party disband")
	await until(func() -> bool: return bee.party.is_empty(), "it's over")

# What's written while someone was picked never goes to everyone by itself, whatever happened to them
func keep_secrets() -> void:
	var public := []
	ada.heard.connect(func(event: Dictionary, _arrived: float) -> void: if event.type == "chat" and not event.has("to"): public.append(event.text))
	var stays := func(what: String) -> void: is_equal(ChatTalk.send(what), { text = what, closes = false }, "'%s' stays in the field" % what)
	var goes := func(what: String) -> void: is_equal(ChatTalk.send(what), { text = "", closes = true }, "'%s' is sent" % what)
	const GONE := "They aren't there anymore, so they didn't get that"
	const CLOSED := "Bee doesn't take whispers right now, so they didn't get that"
	const NEWS := "Now everyone may know"
	await until(func() -> bool: return ada.players.has(cat.you) and ada.players.has(bee.you), "all at everyone's camp")

	# On its way while they leave
	goes.call("/w cat psst")
	await says(cat, "psst")
	var was := cat.you
	cat.leave()
	await until(func() -> bool: return not ada.players.has(was), "Cat left")
	game.whisper("crossed", was)
	await says(ada, GONE)
	stays.call("after Cat left")
	cat.join({})
	await until(func() -> bool: return cat.phase == "playing" and ada.players.has(cat.you), "Cat is back")
	stays.call("after Cat came back")

	# Those at the camp who take none
	await bee.accounts.change_privacy({ whispers = "nobody" })
	goes.call("/w bee hello")
	await says(ada, CLOSED)
	goes.call("hello again")
	await until(func() -> bool: return lines_of(ada).count(CLOSED) == 1 and ada.chat.lines[-1].tone == "error", "nor this one")
	await bee.accounts.change_privacy({ whispers = "everyone" })

	# Another camp
	goes.call("/w cat over here")
	ada.move_to_camp({ code = (await ada.camp_calls.read_own()).camp.code, name = "" })
	await until(func() -> bool: return not ada.is_moving and not Camps.is_hub(ada.camp.about), "Ada goes home")
	stays.call("after moving")

	# A party that takes someone along from the menu, and ends
	bee.party_calls.create()
	await until(func() -> bool: return not bee.party.is_empty(), "a party of Bee's")
	bee.party_calls.invite(bee.friends.friends[0].id, "Ada")
	await until(func() -> bool: return ada.party_invites.size() == 1, "for Ada")
	type(ada, "/party join bee")
	await until(func() -> bool: return bee.party.members.size() == 2, "who joins")
	await ada.party_calls.set_comes_along(true)
	ada.leave()
	await until(func() -> bool: return game.is_heard() and FriendCalls.status_of(bee.friends.friends[0]) == "In the menu", "from the menu")
	ChatTalk.send("/pc")
	goes.call("before going along")
	await says(bee, "before going along")
	bee.leave()
	await until(func() -> bool: return bee.phase == "menu" and bee.party.get("members", []).size() == 2, "Bee is in the menu, too")
	bee.join({})
	await until(func() -> bool: return ada.phase == "playing", "goes along")
	goes.call("after going along")
	await says(bee, "after going along")
	type(bee, "/party disband")
	await until(func() -> bool: return ada.party.is_empty(), "over")
	stays.call("after the party")

	# Someone who isn't a friend anymore, and isn't here
	await until(func() -> bool: return ada.friends.friends[0].player == bee.you, "known to be here")
	goes.call("/w bee here")
	bee.leave()
	await until(func() -> bool: return FriendCalls.status_of(ada.friends.friends[0]) == "In the menu", "Bee left")
	goes.call("to the menu")
	await says(bee, "to the menu")
	await ada.friend_calls.drop(ada.friends.friends[0].id)
	await until(func() -> bool: return ada.friends.friends.is_empty(), "no friends")
	ChatTalk.send("after being friends")
	await process_frame
	is_equal([public, UiState.the.whisper_to.name], [[], "Bee"], "nobody else reads any of it")

	ChatTalk.write_to_everyone()
	goes.call(NEWS)
	await until(func() -> bool: return public == [NEWS], "until Ada wants that")
	bee.join({})
	await until(func() -> bool: return ada.players.has(bee.you), "Bee is here")
	type(ada, "/friend add @bee")
	await until(func() -> bool: return bee.friends.get("asking", []).size() == 1, "asked again")
	type(bee, "/friend accept Ada")
	await until(func() -> bool: return ada.friends.friends.size() == 1, "friends again")

func keep_someone_out() -> void:
	var code: String = (await ada.camp_calls.read_own()).camp.code
	for session: Session in [ada, cat, bee]: session.join({ code = code, name = "" })
	await until(func() -> bool: return ada.players.size() == 3 and cat.phase == "playing" and bee.phase == "playing", "at her camp again")
	ada.camp_team.send_out(cat.you, "Cat", false)
	await until(func() -> bool: return cat.phase == "menu", "sent out")
	is_equal(cat.error, Session.ERRORS.kicked, "by the owner, and not by a game moderator")
	cat.join({ code = code, name = "" })
	await until(func() -> bool: return cat.phase == "playing" and ada.players.size() == 3, "but can come back")
	ada.camp_team.send_out(cat.you, "Cat", true)
	await until(func() -> bool: return cat.phase == "menu", "kept out")
	is_equal([cat.target, cat.error], [{}, Session.ERRORS.blocked], "and not back there the next time")
	var kept: Array = await ada.camp_team.read_kept_out(CampTeamCalls.OWN)
	is_equal([kept.size(), kept[0].name, kept[0].isGuest], [1, "Cat", true], "who can't come")
	is_equal(await ada.camp_team.let_in(CampTeamCalls.OWN, kept[0].id), true, "can again")
	type(ada, "/block @bee")
	await says(ada, "You blocked Bee")
	await until(func() -> bool: return ada.friends.blocked.size() == 1 and ada.friends.friends.is_empty(), "no friend anymore")
	type(ada, "/unblock bee")
	await says(ada, "You unblocked Bee")

func share_benchmarks() -> void:
	var report := "# Pawfire benchmark (Godot), 2026-12-29 12:35 UTC\nBuild 1325 (77d2af9), made 2026-12-29 09:05 UTC\n- It doesn't run smoothly.\n\nruns in: Mozilla/5.0 (iPhone) Version/27.2 Mobile/15E148 Safari/604.1, Godot 4.8\n" + "a line of a long table\n".repeat(5000)
	is_equal(await cat.benchmarks.share(report), true, "guests can share one, however long it is")
	is_equal(await cat.benchmarks.share("Hello"), false, "and nothing else")
	is_equal([await cat.benchmarks.read(), await ada.benchmarks.read()], [null, null], "nobody but developers reads them, not even game moderators")
	var all: Array = await dev.benchmarks.read()
	is_equal([all.size(), SharedBenchmarks.device_of(all[0].start), SharedBenchmarks.findings(all[0].start)], [1, "iPhone, Safari 27.2", ["- It doesn't run smoothly."]], "what it's about")
	is_equal(await dev.benchmarks.read_one(all[0].id), report, "all of it")
	is_equal(await dev.benchmarks.drop(all[0].id), true, "deleted")
	is_equal([await dev.benchmarks.read(), await dev.benchmarks.read_one(all[0].id)], [[], ""], "and gone")

func look_after_the_game() -> void:
	for session: Session in [ada, bee, cat, dev]: session.join({})
	await until(func() -> bool: return dev.players.size() == 4 and cat.players.size() == 4 and ada.phase == "playing" and bee.phase == "playing", "at everyone's camp")
	is_equal([dev.my_role(), ada.my_role(), dev.camp.mayChange, ada.camp.mayChange], ["developer", "", true, false], "who runs it")
	type(ada, "/block @dev")
	await says(ada, "Dev looks after the game, so nobody can block them. If they misuse that, report them")
	is_equal(ada.friends.blocked.size(), 0, "nobody is blocked")
	bee.moderation.report(cat.you, "Cat", "spam", "all the time")
	await says(bee, "Thank you, a game moderator will look at what Cat did. You can also block them")
	await until(func() -> bool: return dev.reports == 1, "heard")
	var known := await dev.moderation.read()
	is_equal([known.reports[0].name, known.reports[0].note], ["Cat", "all the time"], "what for")
	is_equal(await dev.moderation.take_measure({ player = cat.you }, "Cat", { measure = "chat", reason = "spam", note = "", hours = Moderation.BAN_HOURS[0] }), true, "can't write")
	await until(func() -> bool: return cat.bars.get("chat") != null, "and knows")
	type(cat, "but why")
	is_true(lines_of(cat)[-1].begins_with("You can't write until "), "why nobody reads it: " + lines_of(cat)[-1])
	known = await dev.moderation.read()
	await dev.moderation.lift_measure(known.measures[0].id)
	await says(cat, "You can write again")
	is_equal(await dev.moderation.close_report(known.reports[0].id), true, "dealt with")
	type(dev, "/announce Good evening")
	await says(ada, "Good evening")
	type(dev, "/vanish")
	await until(func() -> bool: return dev.ghost.hidden and ada.players.size() == 3, "unseen")
	type(dev, "/vanish")
	await until(func() -> bool: return ada.players.size() == 4, "and seen again")
	dev.set_flying(true)
	await until(func() -> bool: return dev.ghost.flying, "flies")
	type(dev, "/bring ada")
	await says(ada, "Dev brought you here")
	is_equal(await dev.moderation.take_measure({ player = cat.you }, "Cat", { measure = "kick", reason = "spam", note = "" }), true, "sent out")
	await until(func() -> bool: return cat.phase == "menu", "and in the menu")
	is_equal(cat.error, Session.ERRORS.sent_out + " Reason: Spam", "by a game moderator, and not by an owner, and why")
	await pick_a_game_moderator()
	await share_benchmarks()
	is_equal(await dev.moderation.take_measure({ player = bee.you }, "Bee", { measure = "game", reason = "other", note = "a test", hours = Moderation.BAN_HOURS[0] }), true, "banned")
	await until(func() -> bool: return bee.phase == "menu", "and gone")
	is_true(bee.error.begins_with("You can't play until") and bee.error.ends_with("a test"), "and hears until when, and why: got %s" % bee.error)
	bee.join()
	await until(func() -> bool: return bee.phase == "menu", "nor gets in again")
	is_true(bee.error.begins_with("You can't play until") and bee.error.ends_with("a test"), "for the same reason: got %s" % bee.error)

# Bee helps with Ada's camp, and with nothing else
func have_help_with_a_camp() -> void:
	var about: Dictionary = ada.camp.about
	# Blocking someone sends them out
	for session: Session in [cat, bee]: session.join({ code = about.code, name = "" })
	await until(func() -> bool: return cat.phase == "playing" and bee.phase == "playing" and ada.players.size() == 3, "all of them are there")
	is_equal([ada.camp_rank(), bee.camp_rank(), ada.players[bee.you].isCampModerator], ["owner", "", false], "nobody helps yet")
	is_equal([await bee.camp_team.read(about.code), await bee.camp_team.read_history(about.code)], [null, {}], "which is nobody else's business")
	type(cat, "/camp-moderator @bee")
	await says(cat, "There is no /camp-moderator. Type /help to see what there is.")
	type(ada, "/camp-moderator @bee")
	is_equal(ada.asking, { about = "camp-moderator", id = bee.you, name = "Bee" }, "asks first")
	ada.update({ asking = {} })
	ada.camp_team.pick(cat.you, "Cat")
	await says(ada, "Cat needs an account for that")
	ada.camp_team.pick(bee.you, "Bee")
	await says(ada, "Bee is a camp moderator of %s now" % about.name)
	await says(bee, "You are a camp moderator of %s now, and only there. Look under Menu > Camp, or interact with someone" % about.name)
	is_equal([bee.camp_rank(), bee.my_role(), bee.camp.mayChange, cat.players[bee.you].isCampModerator], ["camp-moderator", "", false, true], "right away, which everyone sees")
	# What they can do
	type(bee, "/weather storm")
	await until(func() -> bool: return cat.weather() == "storm", "a storm for everyone")
	type(bee, "/seed 5")
	await says(bee, ChatInput.ONLY_OWNER)
	bee.change_details(about.merged({ name = "Cosiest corner", seed = 5, size = 2, isPublic = false }, true))
	await until(func() -> bool: return ada.camp.about.name == "Cosiest corner", "another name")
	is_equal(ada.camp.about, about.merged({ name = "Cosiest corner" }, true), "and nothing else")
	# Changing something back hides nothing
	for its_name: String in ["Something rude", "Cosiest corner"]: bee.change_details(ada.camp.about.merged({ name = its_name }, true))
	await create_timer(0.3).timeout
	bee.camp_team.send_out(ada.you, "Ada", true)
	await says(bee, "Ada looks after this camp too")
	bee.camp_team.send_out(cat.you, "Cat", false)
	await until(func() -> bool: return cat.phase == "menu", "she is out for now")
	is_equal(cat.error, Session.ERRORS.kicked, "by a camp moderator, and not by a game moderator")
	cat.join({ code = about.code, name = "" })
	await until(func() -> bool: return cat.phase == "playing" and bee.players.size() == 3, "and back")
	bee.camp_team.send_out(cat.you, "Cat", true)
	await says(bee, "Cat can't come to Cosiest corner anymore")
	await until(func() -> bool: return cat.phase == "menu", "she is out")
	is_equal(cat.error, "Those who look after this camp don't let you in.", "and hears nothing about the owner, who had no part in it")
	var kept: Array = await bee.camp_team.read_kept_out(bee.camp_team.here())
	is_equal([kept.size(), await bee.camp_team.let_in(about.code, kept[0].id)], [1, true], "and let in again")
	is_equal([await bee.moderation.read(), await bee.moderation.read_history()], [{}, {}], "nothing about the whole game")
	bee.moderation.pick_game_moderator(ada.you, "Ada", "Ada")
	await says(bee, FriendCalls.FAILED)
	is_equal(ada.my_role(), "", "least of all this")
	# What there is to read about it
	var past: Array = (await ada.camp_team.read_history(CampTeamCalls.OWN)).events
	is_equal(past.slice(0, 5).map(func(event: Dictionary) -> Array: return [event.by.name, HistoryWords.camp_event(event)]), [
		["Bee", "Let Cat, a guest in again"], ["Bee", "Kept out Cat, a guest"], ["Bee", "Sent out Cat, a guest"], ["Bee", "Changed the camp"], ["Ada", "Made Bee a camp moderator"],
	], "who did what")
	is_equal(past[3].edits.map(HistoryWords.edit).filter(func(words: Array) -> bool: return words[0] == "Name"), [
		["Name", about.name, "Cosiest corner"], ["Name", "Cosiest corner", "Something rude"], ["Name", "Something rude", "Cosiest corner"],
	], "with what it was before, also what was changed back")
	is_equal((await bee.camp_team.read_history(about.code)).events, past, "the same for her")
	var before: String = past[1].id
	is_equal((await ada.camp_team.read_history(CampTeamCalls.OWN, before)).events, past.slice(2), "and what was before something")
	# And not anymore, with the same command, which asks first as well
	is_equal((await ada.camp_team.read(CampTeamCalls.OWN)).map(func(one: Dictionary) -> String: return one.name), ["Bee"], "who helps")
	type(ada, "/camp-moderator @bee")
	is_equal([ada.asking, bee.camp_rank()], [{ about = "drop-camp-moderator", id = bee.you, name = "Bee" }, "camp-moderator"], "nobody is removed by mistake")
	ada.update({ asking = {} })
	game.drop_camp_moderator(bee.you, "Bee", ada.camp.about.name)
	await says(ada, "Bee isn't a camp moderator of Cosiest corner anymore")
	await says(bee, "You aren't a camp moderator of Cosiest corner anymore")
	is_equal([bee.camp_rank(), await bee.camp_team.read_kept_out(about.code)], ["", null], "nor can she do any of it")
	type(bee, "/weather rain")
	await until(func() -> bool: return lines_of(bee)[-1] == ChatInput.ONLY_TEAM, "and is told so")

# Only a developer can, by typing the name, and everyone who looks after the game hears about it
func pick_a_game_moderator() -> void:
	dev.moderation.pick_game_moderator(ada.you, "Ada", "Bee")
	await says(dev, "That isn't Ada's name")
	is_equal(ada.my_role(), "", "nothing by accident")
	dev.moderation.pick_game_moderator(ada.you, "Ada", " ada ")
	await until(func() -> bool: return ada.my_role() == "moderator", "looks after the game now")
	await says(ada, "You are a game moderator now, and look after the whole game, at every camp. Look under Menu > Game moderation, or interact with someone")
	ada.moderation.pick_game_moderator(bee.you, "Bee", "Bee")
	await says(ada, FriendCalls.FAILED)
	is_equal(bee.my_role(), "", "only developers can")
	dev.moderation.pick_game_moderator(bee.you, "Bee", "Bee")
	await says(ada, "Bee is a game moderator now, picked by Dev")
	var known := await dev.moderation.read()
	var since: float = known.playing.filter(func(one: Dictionary) -> bool: return one.player == ada.you)[0].since
	is_true(absf(since - CampTime.calendar()) < 600_000, "since when she has an account, to tell her from another Ada")
	is_true((await ada.moderation.read()).playing.all(func(one: Dictionary) -> bool: return not one.has("since")), "which is only for developers")
	is_equal(known.moderators.map(func(one: Dictionary) -> String: return one.name), ["Ada", "Bee"], "both on the list")
	is_equal(await dev.moderation.drop_game_moderator(known.moderators[1].id), true, "removed in one step")
	await says(ada, "Bee isn't a game moderator anymore, removed by Dev")
	await says(bee, "You aren't a game moderator anymore")
	var past: Array = (await ada.moderation.read_history()).events.map(func(event: Dictionary) -> String: return HistoryWords.staff_event(event)[0])
	for line: String in ["Removed Bee as a game moderator", "Made Bee a game moderator", "Made Ada a game moderator", "Kick for Cat, a guest", "Told everyone who plays", "Closed a report about Cat, a guest", "Was unseen at Everyone's camp"]:
		is_true(line in past, "'%s' is in the history" % line)
	is_equal((await ada.moderation.read_history("reports", "cat")).events.size(), 1, "or only some of it")

func end_accounts() -> void:
	var folder := "user://test-accounts/downloads"
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	is_equal([await ada.accounts.download_data(folder), await ada.accounts.download_data(folder)], [folder.path_join("pawfire-data.json"), folder.path_join("pawfire-data-2.json")], "saves what's stored about her, twice")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("pawfire-data-2.json")))
	is_true(data is Dictionary and data.account.id, "with who she is")
	is_equal(await cat.accounts.download_data(folder), "", "but nothing for guests")
	var look: Dictionary = ada.look
	is_equal(await ada.accounts.delete_account(), true, "deletes the account")
	is_equal([ada.account, ada.look, ada.catches.size(), ada.api.cookies], ["guest", look, 1, {}], "with everything still on this device")
