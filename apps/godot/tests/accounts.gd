extends "res://tests/checks.gd"
# Accounts, friends, parties, camps of one's own and moderation, on a server started by tools/compare/run-accounts.ts

const Typist := preload("res://tests/typist.gd")
const Faulty := preload("res://tests/faulty_api.gd")
const PATIENCE := 10.0
# At a Discord made up by the script, the code is who signs in. The last one runs the game.
const IDS := { ada = "100", bee = "200", eve = "300", dev = "900" }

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
	await get_a_new_code()
	await is_shown("get_a_new_code")
	await write_hateful_words()
	await is_shown("write_hateful_words")
	await have_a_party()
	await is_shown("have_a_party")
	await sign_out_at_a_camp()
	await is_shown("sign_out_at_a_camp")
	await sign_out_where_only_accounts_are()
	await is_shown("sign_out_where_only_accounts_are")
	await end_it_elsewhere()
	await is_shown("end_it_elsewhere")
	await keep_secrets()
	await is_shown("keep_secrets")
	await sign_out_while_writing()
	await is_shown("sign_out_while_writing")
	await block_a_reader()
	await is_shown("block_a_reader")
	await hear_it_late()
	await is_shown("hear_it_late")
	await sign_out_with_trouble()
	await is_shown("sign_out_with_trouble")
	await leave_the_camp_behind()
	await is_shown("leave_the_camp_behind")
	await be_nobody_yet()
	await is_shown("be_nobody_yet")
	await keep_someone_out()
	await is_shown("keep_someone_out")
	await call_someone_kept_out()
	await is_shown("call_someone_kept_out")
	await go_to_the_leader()
	await is_shown("go_to_the_leader")
	await block_a_member()
	await is_shown("block_a_member")
	await block_the_leader()
	await is_shown("block_the_leader")
	await block_a_friend()
	await is_shown("block_a_friend")
	await have_help_with_a_camp()
	await is_shown("have_help_with_a_camp")
	await look_after_the_game()
	await is_shown("look_after_the_game")
	await stop_looking_after_the_game()
	await is_shown("stop_looking_after_the_game")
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

# Not more at once than the server takes
func may_write() -> void:
	while not ada.paces.values().all(func(pace: ChatPace) -> bool: return pace.has_room(ServerClock.here())): await process_frame

func type(session: Session, text: String) -> void:
	if session == ada:
		ChatTalk.send(text)
		return
	Typist.send(session, text)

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
	# What the page remembers when the program itself has opened it, and only shows the code otherwise
	if is_here: headers[headers.find(Array(headers).filter(func(one: String) -> bool: return one.begins_with("Cookie:"))[0])] += "; program-code=%s.here" % code
	var to: String = await leads_to.call(browser.api.origin + "/link/answer", headers + PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]), HTTPClient.METHOD_POST, "code=%s&account=%s&answer=%s%s" % [code, browser.accounts.copy.id, says, "" if is_here else "&compared=yes"])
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
	ada.make_island = func(size: String, its_seed: int, _is_wanted: Callable) -> void:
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
	await says(bee, Command.ONLY_TEAM)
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
	is_equal([sounds[ada].count(&"friendly"), sounds[bee].count(&"friendly")], [1, 1], "which both of them hear")
	is_equal(FriendCalls.status_of(ada.friends.friends[0]), "Here with you", "where she is")
	type(ada, "/friend add @cat")
	await says(ada, "Cat plays without an account, and needs one to be friends")
	bee.leave()
	await until(func() -> bool: return FriendCalls.status_of(ada.friends.friends[0]) == "In the menu", "she went to the menu")
	await until(func() -> bool: return FriendCalls.status_of(bee.friends.friends[0]) == "At Cozier corner", "and sees where her friend is")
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

# Bee is in the menu and invited, Cat is at the camp, and Ada also has the game open on her phone
func get_a_new_code() -> void:
	var own: Dictionary = ada.camp.about
	var was := { code = own.code, name = own.name }
	var phone := new_player("ada", "ada-phone")
	await sign_in(phone, IDS.ada)
	phone.camp_calls.set_target(was)
	await phone.camp_calls.list()
	is_equal([phone.target, bee.target.code], [was, was.code], "the old code leads there")
	var before := [ada.you, cat.you, ada.place, cat.place]
	is_equal(await game.recode_camp(was), "", "a new code")
	var code: String = UiState.the.camps.mine.code
	is_equal([Camps.parse_code(code), code != was.code], [code, true], "is another one")
	await until(func() -> bool: return ada.camp.about.code == code and cat.camp.about.code == code, "everyone there has it")
	is_equal([ada.phase, cat.phase, ada.target.code, cat.target.code], ["playing", "playing", code, code], "stays, and comes back with it")
	is_equal([ada.you, cat.you, ada.place, cat.place], before, "nobody is anybody else, or anywhere else")
	is_equal(await game.recode_camp(was), "", "asked for the same once more")
	is_equal(UiState.the.camps.mine.code, code, "it's still that one")
	is_equal([await bee.camp_calls.find(was.code), await bee.camp_calls.find("BBBBBB")], [null, null], "the old one is like one that never was")
	cat.connection.line.close()
	cat.connection.closed(-1)
	is_equal(cat.phase, "reconnecting", "Cat loses the connection")
	await until(func() -> bool: return cat.phase == "playing", "and is back")
	is_equal([cat.camp.about.code, cat.place], [code, before[3]], "at the same camp")
	await phone.camp_calls.list()
	is_equal(phone.target, { code = code, name = was.name }, "her phone knows the way as well")
	is_equal((await game.read_camp_history(CampTeamCalls.OWN, "")).events[0].action, "new-code", "the history has it")
	is_equal(await phone.accounts.sign_out(), true, "signs out on the phone")
	is_equal([await phone.camp_calls.recode(was), phone.camp_calls.own_code], [CampCalls.NO_NEW_CODE, ""], "who has no camp gets no code")
	phone.queue_free()
	# She was invited before that
	await until(func() -> bool: return bee.friends.friends[0].camp.code == code, "a friend who may come hears it")

# Which ones those are only the server knows. Bee is in the menu.
func write_hateful_words() -> void:
	const NOT_SENT := "That message wasn't sent, as it has a word that isn't allowed here."
	type(cat, "n i g g e r")
	await says(cat, NOT_SENT)
	type(bee, "/w ada n i g g e r")
	await says(bee, NOT_SENT)
	is_equal(bee.chat.lines[-1].from, {}, "from the game, and not from someone in a party")
	is_equal([cat.bars, bee.bars], [{}, {}], "which may be a coincidence")
	type(cat, "you nigger")
	await until(func() -> bool: return cat.bars.get("chat") != null, "this one isn't")
	is_equal(lines_of(cat).count(NOT_SENT), 2, "not sent either")
	is_true(lines_of(cat)[-1].begins_with("You can't write until ") and lines_of(cat)[-1].ends_with("Reason: a word that isn't allowed here"), "and why nothing else is: " + lines_of(cat)[-1])
	type(cat, "hello")
	for session: Session in [ada, bee, cat]: is_equal(lines_of(session).filter(func(line: String) -> bool: return "g g e r" in line or "nigger" in line or line == "hello"), [], "nobody reads any of it, also not who wrote it")
	dev.join()
	await until(func() -> bool: return dev.my_role() == "developer", "someone looks at it")
	var known: Dictionary = (await dev.moderation.read()).measures[0]
	is_equal([known.name, known.by, known.reason, known.tried, known.isOn], ["Cat", "Automatic", "other", "you nigger", true], "what it was")
	await dev.moderation.lift_measure(known.id)
	await says(cat, "You can write again")
	dev.leave()
	# Names say it where they are typed
	ada.update({ my_name = "N1gger" })
	await until(func() -> bool: return ada.bad_name == "N1gger", "a name like that isn't allowed either")
	ada.update({ my_name = "Ada" })
	is_equal(ada.bad_name, "", "until there's another one")
	var details := CampDetails.only(ada.camp.about)
	is_equal(await ada.camp_calls.change_own(Camps.with_change(details, { name = "Nigger camp" }), []), false, "nor a camp's")
	is_equal(ada.bad_name, "Nigger camp", "which is said")
	ada.update({ bad_name = "" })
	ada.change_details(Camps.with_change(details, { name = "Nigger camp" }))
	await until(func() -> bool: return ada.bad_name == "Nigger camp", "also of the one they are at")
	is_equal([await ada.camp_calls.change_own(Camps.with_change(details, { name = "Cozier corner" }), []), ada.camp.about.name], [true, "Cozier corner"], "it's still called the same")
	ada.update({ bad_name = "" })

func have_a_party() -> void:
	is_equal(await ada.party_calls.invite(ada.friends.friends[0].id, "Bee"), true, "invites a friend")
	await until(func() -> bool: return bee.party_invites.size() == 1, "she hears it in the menu")
	await says(bee, "Ada invites you to their party. Answer under Party")
	var heard: int = sounds[bee].count(&"friendly")
	type(bee, "/party join Ada")
	await says(bee, "You joined the party of Ada")
	await until(func() -> bool: return ada.party.members.size() == 2 and bee.party.get("members", []).size() == 2, "a party")
	is_equal([ada.party_calls.is_leader(), bee.party_calls.is_leader(), ada.party_calls.others()[0].name], [true, false, "Bee"], "whose it is")
	is_equal(sounds[bee].count(&"friendly"), heard + 1, "she hears that, too")
	await until(func() -> bool: return bee.party_calls.has_member(bee.friends.friends[0].id), "her friend is in it")
	type(bee, "/party join Ada")
	await says(bee, "You are in a party with Ada already")
	type(ada, "/party @bee")
	await says(ada, "Bee is in your party already")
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
	type(ada, "/party kick bee")
	await says(ada, "Only the leader of the party can do that")
	type(bee, "/party kick cat")
	await until(func() -> bool: return cat.party.is_empty(), "one less")
	type(ada, "/party leave")
	await says(ada, "You left the party")
	await until(func() -> bool: return ada.party.is_empty(), "and out")
	type(bee, "/party disband")
	await until(func() -> bool: return bee.party.is_empty(), "it's over")

const PRIVATE := "that's only between us"

# What someone who uses an account leaves behind in the game. What the server has a say in as well is tried for real further down.
func use(session: Session) -> void:
	session.chat.add({ name = "Ada", player = "", look = {} }, "whispers to you", "whisper", PRIVATE)
	session.update({ whisper_to = { id = "a", name = "Ada", friend = "a" }, to_party = true, last_whisper = "a", muted = { a = true }, asking = { about = "block", id = "a", name = "Ada" } })

func is_nobodys(session: Session, after: String) -> void:
	is_true(PRIVATE not in lines_of(session), "nobody reads what was said to her, %s" % after)
	is_equal([session.whisper_to, session.to_party, session.last_whisper, session.muted, session.asking, session.party, session.party_invites, session.friends], [{}, false, "", {}, {}, {}, [], {}], "nor knows her friends, %s" % after)

# Somebody else may sit at the same device by then, so they aren't the account anymore for anyone, but they are still there
func sign_out_at_a_camp() -> void:
	var eve := new_player("eve", "eve")
	var phone := new_player("eve", "eve-phone")
	await until(func() -> bool: return eve.account == "guest" and phone.account == "guest", "plays as a guest")
	for session: Session in [eve, phone]:
		await sign_in(session, IDS.eve)
		await until(func() -> bool: return not session.accounts.is_news(), "signed in, with all of it saved")
	var own_look := eve.look
	eve.update({ my_name = "Evelyn", look = own_look.merged({ species = "fox" if own_look.species != "fox" else "deer" }, true) })
	await until(func() -> bool: return not eve.accounts.is_news(), "has another name in the account")
	ada.join({})
	eve.join({})
	await until(func() -> bool: return eve.phase == "playing" and ada.phase == "playing" and ada.players.has(eve.you), "at everyone's camp")
	is_equal([ada.players[eve.you].name, ada.players[eve.you].look], ["Evelyn", eve.look], "with the account")
	eve.set_light(true)
	ada.friend_calls.ask(eve.you, "Evelyn")
	await until(func() -> bool: return eve.friends.get("asking", []).size() == 1, "somebody asks her")
	await eve.friend_calls.accept(eve.friends.asking[0].id)
	await until(func() -> bool: return ada.friends.friends.any(func(friend: Dictionary) -> bool: return friend.name == "Evelyn"), "friends")
	is_equal(await ada.party_calls.invite(ada.friends.friends.filter(func(one: Dictionary) -> bool: return one.name == "Evelyn")[0].id, "Evelyn"), true, "invites her")
	await until(func() -> bool: return eve.party_invites.size() == 1, "she hears it")
	type(eve, "/party join Ada")
	await until(func() -> bool: return eve.party.get("members", []).size() == 2, "a party")
	# Losing the connection takes nothing away
	type(ada, "/pc before that")
	type(ada, "/w evelyn psst")
	await says(eve, "psst")
	use(eve)
	var first := eve.you
	eve.connection.line.close()
	eve.connection.closed(-1)
	await until(func() -> bool: return eve.you != first and eve.phase == "playing" and ada.players.has(eve.you), "loses the connection and is back")
	is_true([PRIVATE, "before that", "psst", "Back online"].all(func(line: String) -> bool: return line in lines_of(eve)), "with all that was said")
	is_equal([eve.whisper_to.get("id"), eve.last_whisper], ["a", "a"], "and to whom she writes")
	var chats := []
	eve.voice_left.connect(func(chat: StringName) -> void: chats.append(chat))
	var before := eve.you
	var ends := []
	eve.stopped.connect(func() -> void: ends.append(true))
	var phases := []
	eve.changed.connect(func(what: StringName) -> void: if what in [&"phase", &"is_moving"]: phases.append("lost" if eve.phase == "reconnecting" and not eve.is_moving else eve.phase))
	is_equal(await eve.accounts.sign_out(), true, "signs out")
	await until(func() -> bool: return eve.you != before and eve.phase == "playing" and not eve.is_moving and ada.players.has(eve.you), "comes once more")
	is_true(["menu", "joining", "lost"].all(func(phase: String) -> bool: return phase not in phases), "without leaving the camp or losing it: %s" % [phases])
	is_equal([ada.players[eve.you].name, ada.players[eve.you].look], ["Eve", own_look], "as the guest of this device")
	is_equal(ends.size(), 0, "with nothing that they were doing over, nor the view away from them")
	await until(func() -> bool: return eve.light and ada.players[eve.you].light, "the lantern is still on")
	ada.friend_calls.ask(eve.you, "Eve")
	await says(ada, "Eve plays without an account, and needs one to be friends")
	is_true(not ada.players.has(before), "and nobody else")
	is_nobodys(eve, "at a camp")
	is_equal(lines_of(eve), [], "and nothing was lost")
	var friend: Dictionary = ada.friends.friends.filter(func(one: Dictionary) -> bool: return one.name == "Evelyn")[0]
	is_equal(FriendCalls.status_of(friend), "In the menu", "her account is only where her phone is")
	await until(func() -> bool: return eve.party.is_empty() and &"party" in chats, "nor is she in the party, or in its voice chat")
	type(ada, "/pc between us")
	type(ada, "/w evelyn it's a secret")
	await create_timer(0.3).timeout
	is_true(lines_of(eve).all(func(line: String) -> bool: return "secret" not in line and "between us" not in line), "and whoever sits there doesn't hear what her friends say")
	type(ada, "/party disband")
	await until(func() -> bool: return ada.party.is_empty(), "no party anymore")
	is_equal(await ada.friend_calls.drop(friend.id), true, "nor friends")
	await phone.accounts.check()
	is_equal(phone.account, "signed-in", "which is still open on her phone")
	# Where guests may not be
	var own: Dictionary = (await ada.camp_calls.read_own()).camp
	var details := { name = own.name, isPublic = own.isPublic, accountsOnly = true, voice = own.voice, size = own.size, tags = own.tags, island = own.island, seed = own.seed }
	is_equal(await ada.camp_calls.change_own(details, []), true, "a camp for accounts")
	await sign_in(eve, IDS.eve)
	eve.join({ code = own.code, name = "" })
	await until(func() -> bool: return eve.phase == "playing", "goes there")
	is_equal(await eve.accounts.sign_out(), true, "signs out")
	await until(func() -> bool: return eve.phase == "menu", "and is in the menu")
	is_equal(eve.error, Session.ERRORS.guest, "which says why")
	is_equal(await ada.camp_calls.change_own(details.merged({ accountsOnly = false }, true), []), true, "for everyone again")
	for session: Session in [eve, phone]: session.queue_free()

# Whoever has no name as a guest is out of the camp at once
func sign_out_where_only_accounts_are() -> void:
	var eve := new_player("eve", "eve")
	eve.update({ my_name = "" })
	await until(func() -> bool: return eve.account == "guest", "plays as a guest")
	await sign_in(eve, IDS.eve)
	eve.update({ my_name = "Evelyn" })
	await until(func() -> bool: return not eve.accounts.is_news(), "says her name only then")
	var own: Dictionary = (await ada.camp_calls.read_own()).camp
	var details := { name = own.name, isPublic = own.isPublic, accountsOnly = true, voice = own.voice, size = own.size, tags = own.tags, island = own.island, seed = own.seed }
	is_equal(await ada.camp_calls.change_own(details, []), true, "a camp for accounts")
	eve.join({ code = own.code, name = "" })
	await until(func() -> bool: return eve.phase == "playing", "goes there")
	is_equal(await eve.accounts.sign_out(), true, "signs out")
	await until(func() -> bool: return eve.phase == "menu", "and is in the menu")
	is_equal([eve.lobby.called(), eve.error], ["", Session.ERRORS.guest], "which says why, also without a name")
	is_equal(await ada.camp_calls.change_own(details.merged({ accountsOnly = false }, true), []), true, "for everyone again")
	eve.queue_free()

# The account goes on another device, or the server's answer gets lost on the way: the game finds out, and the player can stay as a guest
func end_it_elsewhere() -> void:
	for way: String in ["deleted", "deleted in the menu", "unheard"]:
		var eve := new_player("eve", "eve")
		var phone := new_player("eve", "eve-phone")
		await until(func() -> bool: return eve.account == "guest" and phone.account == "guest", "plays as a guest")
		for session: Session in [eve, phone]:
			await sign_in(session, IDS.eve)
			await until(func() -> bool: return not session.accounts.is_news(), "signed in, with all of it saved")
		eve.update({ my_name = "Evelyn" })
		await until(func() -> bool: return not eve.accounts.is_news(), "has another name in the account")
		if way != "deleted in the menu":
			eve.join({})
			await until(func() -> bool: return eve.phase == "playing", "at everyone's camp")
		use(eve)
		if way == "unheard":
			var api := Faulty.give(eve, { SIGNS_OUT: &"lost" })
			is_equal(await eve.accounts.sign_out(), true, "signs out, though nobody says that it worked")
			api.goes_wrong = {}
		else: is_equal(await phone.accounts.delete_account(), true, "deletes the account on her phone")
		await until(func() -> bool: return eve.account == "guest", "a guest, %s" % way)
		is_nobodys(eve, way)
		is_equal([eve.my_name, eve.accounts.copy], ["Eve" if way == "unheard" else "Evelyn", {}], "with the name that belongs on this device")
		if way != "deleted in the menu":
			await until(func() -> bool: return eve.phase == "playing" and not eve.is_moving and eve.next == null, "still there")
			is_equal(eve.players[eve.you].name, eve.my_name, "by that name")
		var line: Connection = eve.connection if eve.connection else eve.lobby.connection
		var losses := []
		line.sent_back.connect(func() -> void: losses.append(true))
		# The server looks for sessions that are over three times a second
		await create_timer(2.0).timeout
		is_equal([losses, line == (eve.connection if eve.connection else eve.lobby.connection)], [[], true], "and isn't thrown out again")
		if way == "unheard": is_equal(await phone.accounts.delete_account(), true, "deletes the account")
		for session: Session in [eve, phone]: session.queue_free()

const ASKS_WHO := "GET " + Accounts.ADDRESS
const DELETES := "DELETE " + Accounts.ADDRESS
const SAVES := "PUT " + Accounts.ADDRESS
const SIGNS_OUT := "POST " + Accounts.SIGN_OUT

# Someone whose account is new
func new_account(device: String, called := "Evelyn") -> Session:
	var eve := new_player("eve", device)
	await until(func() -> bool: return eve.account == "guest", "plays as a guest")
	await sign_in(eve, IDS.eve)
	eve.update({ my_name = called })
	await until(func() -> bool: return not eve.accounts.is_news(), "signed in, with all of it saved")
	return eve

# The server says who they are, and by the time that arrives it isn't so anymore
func hear_it_late() -> void:
	var eve := await new_account("eve")
	var api := Faulty.give(eve, { ASKS_WHO: 2.5 })
	eve.accounts.check()
	await create_timer(0.3).timeout
	eve.update({ my_name = "Newest" })
	await until(func() -> bool: return not eve.accounts.is_news(), "saves another name")
	var revision: int = eve.accounts.copy.revision
	api.goes_wrong = {}
	await create_timer(3.0).timeout
	is_equal([eve.my_name, eve.accounts.copy.revision], ["Newest", revision], "which stays when the answer from before comes")
	api.goes_wrong = { ASKS_WHO: 1.0 }
	eve.accounts.check()
	await create_timer(0.3).timeout
	is_equal(await eve.accounts.change_privacy({ whispers = "nobody" }), true, "nor does it bring back who may whisper to her")
	await create_timer(1.0).timeout
	is_equal(eve.privacy.whispers, "nobody", "which she has just changed")
	await create_timer(1.5).timeout
	# What's asked because of doubt is asked again then
	api.goes_wrong = { ASKS_WHO: 1.5 }
	eve.accounts.be_sent_back()
	await create_timer(0.1).timeout
	eve.update({ my_name = "Evelyn" })
	await until(func() -> bool: return not eve.accounts.is_news(), "saves the one before")
	is_true(eve.accounts._is_in_doubt, "and doesn't know yet whether she is still signed in")
	await until(func() -> bool: return not eve.accounts._is_in_doubt, "but finds out")
	is_equal(eve.my_name, "Evelyn", "and is called the same")
	eve.accounts.check()
	await create_timer(0.3).timeout
	is_equal(await eve.accounts.sign_out(), true, "signs out")
	await create_timer(2.0).timeout
	is_equal([eve.account, eve.my_name, eve.accounts.copy, eve.storage.read_account(), eve.storage.read_guest().name], ["guest", "Eve", {}, {}, "Eve"], "and isn't signed in again by an answer from before")
	# It comes while she signs out
	api.goes_wrong = {}
	await sign_in(eve, IDS.eve)
	api.goes_wrong = { ASKS_WHO: 0.5, SIGNS_OUT: 1.0 }
	eve.accounts.check()
	is_equal([await eve.accounts.sign_out(), eve.my_name, eve.storage.read_guest().name], [true, "Eve", "Eve"], "nor does the account's character stay behind")
	api.goes_wrong = {}
	await sign_in(eve, IDS.eve)
	# Nor does she believe anyone but the server
	api.goes_wrong = { SIGNS_OUT: &"page", DELETES: &"page" }
	is_equal([await eve.accounts.sign_out(), await eve.accounts.delete_account(), eve.account, eve.my_name], [false, false, "signed-in", "Evelyn"], "still signed in when the network answered")
	api.goes_wrong = {}
	is_equal(await eve.accounts.delete_account(), true, "deletes it")
	eve.queue_free()

# Whatever doesn't get through, nothing is lost, and the game finds out in the end who they are
func sign_out_with_trouble() -> void:
	# What the account didn't get
	var eve := await new_account("eve")
	var api := Faulty.give(eve, { SAVES: &"nowhere" })
	eve.update({ my_name = "Newest" })
	is_equal([await eve.accounts.sign_out(), eve.my_name, eve.storage.read_guest().name], [true, "Newest", "Newest"], "a name that never got to the account stays on the device")
	eve.queue_free()
	# Two windows, as in a browser. The account's name isn't the guest's in the other one either.
	eve = await new_account("eve")
	var other := Session.new(Storage.new(eve.storage.folder))
	root.add_child(other)
	other.start()
	await until(func() -> bool: return other.account == "signed-in" and other.lobby.connection and other.lobby.connection.has_greeted, "in another window")
	is_equal(await eve.accounts.sign_out(), true, "signs out in the first one")
	await until(func() -> bool: return other.account == "guest", "which counts for both")
	is_equal([eve.my_name, other.my_name, Storage.new(eve.storage.folder).read_guest().name], ["Eve", "Eve", "Eve"], "and each is the guest of this device")
	for session: Session in [eve, other]: session.queue_free()
	# Two programs with the same session: Steam's version goes on with the one of the usual program
	eve = await new_account("eve")
	other = new_player("eve", "eve-steam")
	other.api.cookies = eve.api.cookies.duplicate()
	await other.accounts.check()
	other.join({})
	await until(func() -> bool: return other.phase == "playing" and other.account == "signed-in", "at everyone's camp with the other one")
	var phases := []
	other.changed.connect(func(what: StringName) -> void: if what == &"phase": phases.append(other.phase))
	is_equal(await eve.accounts.sign_out(), true, "signs out in the first one")
	await until(func() -> bool: return other.account == "guest" and other.phase == "playing" and not other.is_moving, "is a guest there too")
	is_equal([other.my_name, "menu" in phases, other.error], ["Evelyn", false, ""], "still at the camp, as who she was")
	for session: Session in [eve, other]: session.queue_free()
	# The server can't say who they are for a while
	eve = await new_account("eve")
	eve.join({})
	await until(func() -> bool: return eve.phase == "playing", "at everyone's camp")
	var phone := new_player("eve", "eve-phone")
	await sign_in(phone, IDS.eve)
	api = Faulty.give(eve, { ASKS_WHO: &"nowhere" })
	is_equal(await phone.accounts.delete_account(), true, "deletes the account on her phone")
	await until(func() -> bool: return eve.accounts.ask_at > 0, "asks again later")
	is_equal(eve.account, "signed-in", "and goes on until then")
	api.goes_wrong = {}
	eve.accounts.ask_at = ServerClock.here()
	await until(func() -> bool: return eve.account == "guest" and eve.phase == "playing" and not eve.is_moving, "and hears it then")
	eve.queue_free()
	# Signing out didn't work, and she stayed. That the account goes later is something else: her character stays here.
	eve = await new_account("eve")
	api = Faulty.give(eve, { SIGNS_OUT: &"nowhere" })
	is_equal([await eve.accounts.sign_out(), eve.account], [false, "signed-in"], "can't sign out")
	await sign_in(phone, IDS.eve)
	is_equal(await phone.accounts.delete_account(), true, "deletes the account on her phone")
	await until(func() -> bool: return eve.account == "guest", "a guest")
	is_equal([eve.my_name, eve.storage.read_guest().name], ["Evelyn", "Evelyn"], "as who she was")
	for session: Session in [eve, phone]: session.queue_free()

# "Play now" leads whoever plays without the account to everyone's camp, unless anyone could have gone to the last one
func leave_the_camp_behind() -> void:
	var own: Dictionary = (await ada.camp_calls.read_own()).camp
	var details := { name = own.name, isPublic = own.isPublic, accountsOnly = own.accountsOnly, voice = own.voice, size = own.size, tags = own.tags, island = own.island, seed = own.seed }
	var there := { code = own.code, name = own.name }
	for kind: Array in [["public", true, false], ["invite-only", false, false], ["for accounts only", true, true]]:
		is_equal(await ada.camp_calls.change_own(details.merged({ isPublic = kind[1], accountsOnly = kind[2] }, true), []), true, "a camp that's %s" % kind[0])
		for way: String in ["signs out at it", "signs out in the menu", "deletes the account at it", "deletes the account in the menu"]:
			var what := "%s, %s" % [kind[0], way]
			var eve := await new_account("eve")
			eve.join(there)
			await until(func() -> bool: return eve.phase == "playing", "is there")
			if "menu" in way: eve.leave()
			is_equal(eve.target, there, "the next one, %s" % what)
			is_equal(await eve.accounts.sign_out() if "signs" in way else await eve.accounts.delete_account(), true, "is a guest")
			var next := there if kind[0] == "public" else {}
			await until(func() -> bool: return eve.target == next and not eve.is_moving, "everyone's is the next one, unless anyone may go there: %s" % what)
			await until(func() -> bool: return eve.phase == ("menu" if "menu" in way or kind[2] else "playing"), "where a guest can be: %s" % what)
			if eve.phase == "playing":
				# What it's called now, or losing the connection, changes nothing about that
				eve.connection.line.close()
				eve.connection.closed(-1)
				await until(func() -> bool: return eve.phase == "playing", "loses the connection and is back")
				is_equal(eve.camp.about.code, own.code, "still at the same camp")
				eve.leave()
			is_equal([eve.target, Storage.new(eve.storage.folder).read_part(Storage.CAMP)], [next, next], "nor going to the menu, or starting the game again")
			if kind[0] == "invite-only":
				eve.join(there)
				await until(func() -> bool: return eve.phase == "playing", "comes with an invitation")
				eve.leave()
				is_equal(eve.target, there, "and can come again")
			if "signs" in way:
				await sign_in(eve, IDS.eve)
				await eve.accounts.delete_account()
			eve.queue_free()
	# An invitation leads there, also if it turns out that the session has run out meanwhile
	var gone := await new_account("eve")
	var phone := new_player("eve", "eve-phone")
	await sign_in(phone, IDS.eve)
	var folder := gone.storage.folder
	gone.queue_free()
	await process_frame
	is_equal(await phone.accounts.delete_account(), true, "deletes the account while the game is closed")
	var again := Session.new(Storage.new(folder))
	root.add_child(again)
	again.start()
	again.camp_calls.set_target(there)
	is_equal(again.account, "signed-in", "opens it with an invitation")
	await until(func() -> bool: return again.account == "guest", "isn't signed in anymore")
	await create_timer(0.3).timeout
	is_equal(again.target, there, "but still invited")
	for session: Session in [again, phone]: session.queue_free()
	is_equal(await ada.camp_calls.change_own(details, []), true, "as it was")

# Whoever signed in before saying a name has none as a guest, and nobody gets to a camp like that. "Play now" asks for one.
func be_nobody_yet() -> void:
	for way: String in ["signs out", "signs out on the way there", "signs out in another window", "deletes the account", "deletes the account elsewhere"]:
		var eve := new_player("eve", "eve")
		eve.update({ my_name = "" })
		await until(func() -> bool: return eve.account == "guest", "plays as a guest")
		await sign_in(eve, IDS.eve)
		eve.update({ my_name = "Evelyn" })
		await until(func() -> bool: return not eve.accounts.is_news(), "says her name only then")
		var asked := []
		eve.name_wanted.connect(func() -> void: asked.append(eve.target))
		eve.join({})
		if way != "signs out on the way there": await until(func() -> bool: return eve.phase == "playing", "at everyone's camp")
		var other := Session.new(Storage.new(eve.storage.folder if "window" in way else "user://test-accounts/eve-phone"))
		root.add_child(other)
		if "window" in way:
			other.start()
			await until(func() -> bool: return other.account == "signed-in", "in another window")
		elif "elsewhere" in way: await sign_in(other, IDS.eve)
		# The characters of a deleted account stay, and so would the name
		if "deletes" in way:
			eve.update({ my_name = " " })
			await until(func() -> bool: return not eve.accounts.is_news(), "without a name in the account either")
		var phases := []
		eve.changed.connect(func(what: StringName) -> void: if what == &"phase": phases.append(eve.phase))
		var is_done: bool = await (other if other.account == "signed-in" else eve).accounts.sign_out() if "signs" in way else await (other if other.account == "signed-in" else eve).accounts.delete_account()
		is_equal(is_done, true, way)
		await until(func() -> bool: return eve.phase == "menu", "is in the menu at once when she %s" % way, 2.0)
		is_equal([eve.account, eve.error, eve.is_moving, eve.connection, eve.next, eve.lobby.called()], ["guest", "", false, null, null, ""], "as a guest without a name, and nothing went wrong: %s" % way)
		await create_timer(1.0).timeout
		is_equal([eve.phase, eve.error, phases.count("menu")], ["menu", "", 1], "and stays there: %s" % way)
		eve.join({})
		is_equal([eve.phase, asked], ["menu", [{}]], "is asked for her name: %s" % way)
		eve.update({ my_name = "Eve" })
		eve.join({})
		await until(func() -> bool: return eve.phase == "playing", "and gets in with one")
		if "signs" in way:
			await sign_in(eve, IDS.eve)
			is_equal(await eve.accounts.delete_account(), true, "deletes the account")
		for session: Session in [eve, other]: session.queue_free()
	# Whoever is just finding another name when the connection breaks, or goes on to another camp
	cat.join({})
	await until(func() -> bool: return cat.phase == "playing", "at everyone's camp")
	var called := cat.my_name
	cat.update({ my_name = "" })
	cat.connection.line.close()
	cat.connection.closed(-1)
	is_equal(cat.phase, "reconnecting", "loses the connection")
	await until(func() -> bool: return cat.phase == "playing", "and is back")
	is_equal([cat.players[cat.you].name, cat.my_name], [called, ""], "as who the others know, still without another name")
	var was := cat.you
	cat.move_to_camp({})
	await until(func() -> bool: return cat.you != was and cat.next == null, "goes on")
	is_equal(cat.players[cat.you].name, called, "by the same name")
	# Games from before that come back without a name. The server turns them away at once, and they don't try again.
	for was_there: bool in [false, true]:
		var line := cat.new_line(func(_again: bool) -> Dictionary: return cat.hello(false, {}).merged({ name = "" }, true))
		line.was_welcomed = was_there
		var ends := []
		line.failed.connect(func(reason: String) -> void: ends.append(reason))
		var began := Time.get_ticks_msec()
		while not ends and Time.get_ticks_msec() - began < PATIENCE * 1000:
			line.step()
			await process_frame
		is_equal([ends, line.tries, line.retry_at], [["full"], 0, 0.0], "a join without a name is over at once, %s" % ("coming back" if was_there else "the first time"))
	cat.leave()
	cat.update({ my_name = called })

# What's written while someone was picked never goes to everyone by itself, whatever happened to them
func keep_secrets() -> void:
	var public := []
	ada.heard.connect(func(event: Dictionary, _arrived: float) -> void: if event.type == "chat" and not event.has("to"): public.append(event.text))
	var stays := func(what: String) -> void:
		await may_write()
		is_equal(ChatTalk.send(what), { text = what, closes = false }, "'%s' stays in the field" % what)
	var goes := func(what: String) -> void:
		await may_write()
		is_equal(ChatTalk.send(what), { text = "", closes = true }, "'%s' is sent" % what)
	const GONE := "They aren't there anymore, so they didn't get that"
	const CLOSED := "Bee doesn't take whispers right now, so they didn't get that"
	const NEWS := "Now everyone may know"
	await until(func() -> bool: return ada.players.has(cat.you) and ada.players.has(bee.you), "all at everyone's camp")

	# On its way while they leave
	await goes.call("/w cat psst")
	await says(cat, "psst")
	var was := cat.you
	cat.leave()
	await until(func() -> bool: return not ada.players.has(was), "Cat left")
	game.whisper("crossed", was)
	await says(ada, GONE)
	await stays.call("after Cat left")
	cat.join({})
	await until(func() -> bool: return cat.phase == "playing" and ada.players.has(cat.you), "Cat is back")
	await stays.call("after Cat came back")

	# Those at the camp who take none
	await bee.accounts.change_privacy({ whispers = "nobody" })
	await goes.call("/w bee hello")
	await says(ada, CLOSED)
	await goes.call("hello again")
	await until(func() -> bool: return lines_of(ada).count(CLOSED) == 1 and ada.chat.lines[-1].tone == "error", "nor this one")
	await bee.accounts.change_privacy({ whispers = "everyone" })

	# Another camp
	await goes.call("/w cat over here")
	ada.move_to_camp({ code = (await ada.camp_calls.read_own()).camp.code, name = "" })
	await until(func() -> bool: return not ada.is_moving and not Camps.is_hub(ada.camp.about), "Ada goes home")
	await stays.call("after moving")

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
	await goes.call("before going along")
	await says(bee, "before going along")
	bee.leave()
	await until(func() -> bool: return ada.party.members.any(func(one: Dictionary) -> bool: return one.id != ada.party.you and one.inMenu), "Bee is in the menu, too")
	bee.join({})
	await until(func() -> bool: return ada.phase == "playing", "goes along")
	await goes.call("after going along")
	await says(bee, "after going along")
	type(bee, "/party disband")
	await until(func() -> bool: return ada.party.is_empty(), "over")
	await stays.call("after the party")

	# Someone who isn't a friend anymore, and isn't here
	await until(func() -> bool: return ada.friends.friends[0].player == bee.you, "known to be here")
	await goes.call("/w bee here")
	bee.leave()
	await until(func() -> bool: return FriendCalls.status_of(ada.friends.friends[0]) == "In the menu", "Bee left")
	await goes.call("to the menu")
	await says(bee, "to the menu")
	await ada.friend_calls.drop(ada.friends.friends[0].id)
	await until(func() -> bool: return ada.friends.friends.is_empty(), "no friends")
	ChatTalk.send("after being friends")
	await process_frame
	is_equal([public, UiState.the.whisper_to.name], [[], "Bee"], "nobody else reads any of it")

	ChatTalk.write_to_everyone()
	await goes.call(NEWS)
	await until(func() -> bool: return public == [NEWS], "until Ada wants that")
	bee.join({})
	await until(func() -> bool: return ada.players.has(bee.you), "Bee is here")
	type(ada, "/friend add @bee")
	await until(func() -> bool: return bee.friends.get("asking", []).size() == 1, "asked again")
	type(bee, "/friend accept Ada")
	await until(func() -> bool: return ada.friends.friends.size() == 1, "friends again")

# In the menu, where nothing else changes and nobody comes anew. The line is written as soon as they are there.
func sign_out_while_writing() -> void:
	ada.leave()
	await until(func() -> bool: return game.is_heard(), "in the menu")
	var friend: Dictionary = ada.friends.friends[0]
	UiState.the.write_to({ id = friend.id, name = friend.name, friend = friend.id })
	await may_write()
	is_equal(ChatTalk.send("one last thing"), { text = "", closes = true }, "a last line")
	# On its own, as that's another connection than the one that signs out, and either may be faster
	await says(bee, "one last thing")
	is_equal(await ada.accounts.sign_out(), true, "signs out")
	await until(func() -> bool: return game.is_heard(), "there as a guest")
	is_equal([ada.phase, UiState.the.whisper_to, ada.whisper_to, ChatTalk.needs_reader()], ["menu", {}, {}, true], "nobody is picked anymore")
	is_equal(ChatTalk.send("to whom?"), { text = "to whom?", closes = false }, "so the next one stays in the field")
	is_equal(lines_of(ada).back(), "Pick who that is for first", "and it says why")
	await sign_in(ada, IDS.ada)
	await until(func() -> bool: return ada.friends.get("friends", []).size() == 1, "back in the account")
	is_equal(UiState.the.whisper_to, {}, "still nobody")
	ada.join({})
	await until(func() -> bool: return ada.phase == "playing" and ada.players.has(bee.you), "and at everyone's camp")

# From the moment they are blocked, wherever they go
func block_a_reader() -> void:
	const TEXTS := ["right away", "still here", "after they left", "after they came back"]
	var others := []
	for session: Session in [ada, bee, dev]: session.heard.connect(func(event: Dictionary, _arrived: float) -> void: if event.type in ["chat", "party-chat"] and event.text in TEXTS: others.append(event.text))
	var refused := func(what: String) -> void: is_equal([ChatTalk.send(what), UiState.the.whisper_to.name], [{ text = what, closes = false }, "Cat"], "'%s' stays in the field" % what)
	await until(func() -> bool: return ada.players.has(cat.you), "Cat is here")
	await may_write()
	is_equal(ChatTalk.send("/w cat hi"), { text = "", closes = true }, "picked")
	await says(cat, "hi")
	ada.friend_calls.block_player(cat.you, "Cat")
	refused.call(TEXTS[0])
	is_equal(ChatTalk.who_sees("psst").on, false, "nor do they see that Ada writes")
	await says(ada, "You blocked Cat for a day, as they play without an account")
	refused.call(TEXTS[1])
	await until(func() -> bool: return ada.friends.get("blocked", []).size() == 1, "on the list")
	refused.call(TEXTS[1])
	var was := cat.you
	cat.leave()
	await until(func() -> bool: return not ada.players.has(was), "Cat left")
	refused.call(TEXTS[2])
	cat.join({})
	await until(func() -> bool: return ada.players.has(cat.you), "Cat came back")
	refused.call(TEXTS[3])
	await create_timer(0.3).timeout
	is_equal([others, lines_of(cat).filter(func(line: String) -> bool: return line in TEXTS)], [[], []], "nobody reads any of it")
	ChatTalk.write_to_everyone()
	await ada.friend_calls.unblock(ada.friends.blocked[0].id)
	await until(func() -> bool: return ada.friends.blocked.is_empty(), "not anymore")
	await may_write()
	is_equal(ChatTalk.send("/w cat hello again"), { text = "", closes = true }, "so Ada can write to them")
	await says(cat, "hello again")
	ChatTalk.write_to_everyone()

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

# The leader calls everyone to a camp that doesn't let one of them in. Only that one reads it, wherever they are.
func call_someone_kept_out() -> void:
	const WHY := "You couldn't go along with Ada. " + Session.ERRORS.blocked
	cat.join({ code = ada.camp.about.code, name = "" })
	await until(func() -> bool: return cat.phase == "playing" and ada.players.has(cat.you), "all at her camp")
	type(ada, "/party invite @cat")
	await until(func() -> bool: return cat.party_invites.size() == 1, "invited")
	type(cat, "/party join ada")
	await until(func() -> bool: return cat.party.get("members", []).size() == 2, "joins")
	ada.camp_team.send_out(cat.you, "Cat", true)
	await until(func() -> bool: return cat.phase == "menu" and ada.party.members.any(func(one: Dictionary) -> bool: return one.inMenu), "kept out, and still in the party")
	var lines := lines_of(ada).size()
	type(ada, "/party warp")
	await says(cat, WHY)
	is_equal(cat.phase, "menu", "is still in the menu")
	cat.join({})
	await until(func() -> bool: return cat.phase == "playing", "at everyone's camp")
	is_true(WHY not in lines_of(cat), "with a new chat")
	type(ada, "/party warp")
	await says(cat, WHY)
	is_equal([cat.phase, cat.is_moving], ["playing", false], "is still there")
	is_equal(lines_of(ada).slice(lines).filter(func(line: String) -> bool: return line != "You called your party to this camp"), [], "Ada hears nothing of it")
	type(ada, "/party disband")
	await until(func() -> bool: return ada.party.is_empty() and cat.party.is_empty(), "over")
	var kept: Array = await ada.camp_team.read_kept_out(CampTeamCalls.OWN)
	is_equal(await ada.camp_team.let_in(CampTeamCalls.OWN, kept[0].id), true, "can come again")
	cat.leave()

# Whoever doesn't come along by themselves goes after the leader once they want to, also where nobody comes without an invite
func go_to_the_leader() -> void:
	const ELSEWHERE := "Ada is at another camp. They can bring you there with /party warp"
	var own: Dictionary = (await ada.camp_calls.read_own()).camp
	var details := { name = own.name, isPublic = false, accountsOnly = own.accountsOnly, voice = own.voice, size = own.size, tags = own.tags, island = own.island, seed = own.seed }
	is_equal(await ada.camp_calls.change_own(details, []), true, "a private camp")
	cat.join({ code = own.code, name = "" })
	await until(func() -> bool: return cat.phase == "playing" and ada.players.has(cat.you), "all at her camp")
	type(ada, "/party invite @cat")
	await until(func() -> bool: return cat.party_invites.size() == 1, "invited")
	type(cat, "/party join ada")
	await until(func() -> bool: return cat.party.get("members", []).size() == 2, "joins")
	await cat.party_calls.set_comes_along(false)
	type(cat, "/party go")
	await says(cat, "Ada is here with you already")
	type(ada, "/party go")
	await says(ada, "You lead the party. At a camp, /party warp brings the others to you")
	cat.leave()
	await until(func() -> bool: return cat.party.get("members", []).any(func(one: Dictionary) -> bool: return one.name == "Ada" and one.player == null), "goes to the menu")
	type(cat, "/party go")
	await says(cat, ELSEWHERE)
	is_equal(cat.phase, "menu", "and isn't told where")
	type(ada, "/party warp")
	await says(cat, "Ada wants everyone at %s. Go there with /party go or under Party" % own.name)
	is_equal(cat.phase, "menu", "doesn't come along by themselves")
	type(cat, "/party go")
	await until(func() -> bool: return cat.phase == "playing" and ada.players.has(cat.you), "but goes there")
	await says(cat, "You went along with Ada")
	ada.move_to_camp({})
	await until(func() -> bool: return Camps.is_hub(ada.camp.about) and cat.party.members.any(func(one: Dictionary) -> bool: return one.name == "Ada" and one.camp and one.camp.code == null), "the leader goes to everyone's camp")
	type(cat, "/party go")
	await until(func() -> bool: return Camps.is_hub(cat.camp.about) and ada.players.has(cat.you), "and Cat after her")
	type(ada, "/party disband")
	await until(func() -> bool: return ada.party.is_empty() and cat.party.is_empty(), "over")
	is_equal(await ada.camp_calls.change_own(details.merged({ isPublic = own.isPublic }, true), []), true, "as it was")
	ada.join({ code = own.code, name = "" })
	await until(func() -> bool: return ada.phase == "playing" and not Camps.is_hub(ada.camp.about), "and back there")
	cat.leave()

# Someone in the same party, who is in it until the server has heard of that
func block_a_member() -> void:
	const TEXTS := ["about them", "among us"]
	cat.join({ code = ada.camp.about.code, name = "" })
	await until(func() -> bool: return ada.players.has(cat.you) and ada.players.has(bee.you), "all at her camp")
	ada.party_calls.create()
	await until(func() -> bool: return not ada.party.is_empty(), "a party")
	for session: Session in [bee, cat]:
		type(ada, "/party invite @" + session.my_name)
		await until(func() -> bool: return session.party_invites.size() == 1, "invited")
		type(session, "/party join ada")
		await until(func() -> bool: return not session.party.is_empty(), "joins")
	await until(func() -> bool: return ada.party.members.size() == 3, "three of them")
	ada.friend_calls.block_player(cat.you, "Cat")
	is_equal(ChatTalk.send("/pc " + TEXTS[0]), { text = "/pc " + TEXTS[0], closes = false }, "nothing goes to the party yet")
	is_equal(lines_of(ada).back(), ChatTalk.BLOCKING, "and it says why")
	await until(func() -> bool: return not ada.friend_calls.is_blocking(), "until the server knows")
	await may_write()
	is_equal(ChatTalk.send("/pc " + TEXTS[1]), { text = "", closes = true }, "then it's only for the others")
	await says(bee, TEXTS[1])
	await until(func() -> bool: return cat.party.is_empty(), "Cat isn't in it anymore")
	is_true("You left the party" not in lines_of(ada).slice(-4), "and Ada still leads it")
	is_equal([TEXTS[0] in lines_of(bee), lines_of(cat).filter(func(line: String) -> bool: return line in TEXTS)], [false, []], "Cat reads none of it")
	ChatTalk.write_to_everyone()
	type(ada, "/party disband")
	await until(func() -> bool: return ada.party.is_empty() and bee.party.is_empty(), "over")
	await until(func() -> bool: return ada.friends.blocked.size() == 1, "on the list")
	await ada.friend_calls.unblock(ada.friends.blocked[0].id)
	await until(func() -> bool: return ada.friends.blocked.is_empty(), "not anymore")

# Whoever doesn't lead the party is the one who leaves it, and reads that
func block_the_leader() -> void:
	cat.join({ code = ada.camp.about.code, name = "" })
	await until(func() -> bool: return ada.players.has(cat.you), "back at her camp")
	cat.party_calls.create()
	await until(func() -> bool: return not cat.party.is_empty(), "a party")
	type(cat, "/party invite @Ada")
	await until(func() -> bool: return ada.party_invites.size() == 1, "invited")
	type(ada, "/party join @Cat")
	await until(func() -> bool: return ada.party.get("members", []).size() == 2, "joins")
	ada.friend_calls.block_player(cat.you, "Cat")
	await says(ada, "You left the party")
	is_equal(lines_of(ada).slice(-2), ["You blocked Cat for a day, as they play without an account", "You left the party"], "why, and what came of it")
	await until(func() -> bool: return ada.party.is_empty() and ada.friends.blocked.size() == 1, "which is so")
	cat.party_calls.leave()
	await until(func() -> bool: return cat.party.is_empty(), "over")
	await ada.friend_calls.unblock(ada.friends.blocked[0].id)
	await until(func() -> bool: return ada.friends.blocked.is_empty(), "not anymore")

# Also by the friendship, which is what they go by when they are somewhere else
func block_a_friend() -> void:
	var friend: String = ada.friends.friends[0].id
	UiState.the.write_to({ id = friend, name = "Bee", friend = friend })
	type(ada, "/block @bee")
	is_equal(ChatTalk.send("for a friend").closes, false, "nothing goes to a friend who is blocked")
	ChatTalk.write_to_everyone()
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
	await until(func() -> bool: return [dev, cat, ada].all(func(one: Session) -> bool: return one.players.size() == 4) and ada.phase == "playing" and bee.phase == "playing", "at everyone's camp")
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
	await says(bee, Command.ONLY_OWNER)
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
	await until(func() -> bool: return lines_of(bee)[-1] == Command.ONLY_TEAM, "and is told so")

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

# Nobody has a say in the game without their account, and everyone sees them again
func stop_looking_after_the_game() -> void:
	ada.join({})
	await until(func() -> bool: return ada.phase == "playing" and dev.phase == "playing" and dev.ghost.flying, "flies")
	dev.set_hidden(true)
	await until(func() -> bool: return dev.ghost.hidden and not ada.players.has(dev.you), "unseen")
	dev.update({ reports = 2 })
	var wants := []
	dev.flying_wanted.connect(func(on: bool) -> void: wants.append(on))
	is_equal(await dev.accounts.sign_out(), true, "signs out")
	is_equal([dev.ghost, dev.reports, wants], [{ hidden = false, flying = false }, 0, [false]], "neither unseen nor flying")
	await until(func() -> bool: return dev.phase == "playing" and not dev.is_moving and ada.players.has(dev.you), "which is true for everyone")
	is_equal([dev.my_role(), dev.ghost], ["", { hidden = false, flying = false }], "a guest like others")
	await sign_in(dev, IDS.dev)
	dev.come_again()
	await until(func() -> bool: return not dev.is_moving and dev.my_role() == "developer", "and back to work")

func end_accounts() -> void:
	var folder := "user://test-accounts/downloads"
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	is_equal([await ada.accounts.download_data(folder), await ada.accounts.download_data(folder)], [folder.path_join("pawfire-data.json"), folder.path_join("pawfire-data-2.json")], "saves what's stored about her, twice")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("pawfire-data-2.json")))
	is_true(data is Dictionary and data.account.id, "with who she is")
	is_equal(await cat.accounts.download_data(folder), "", "but nothing for guests")
	var look: Dictionary = ada.look
	ada.join({})
	dev.join({})
	await until(func() -> bool: return ada.phase == "playing" and dev.players.has(ada.you), "at everyone's camp")
	var before := ada.you
	use(ada)
	is_equal(await ada.accounts.delete_account(), true, "deletes the account")
	is_nobodys(ada, "deleted")
	await until(func() -> bool: return ada.you != before and ada.phase == "playing" and dev.players.has(ada.you) and not dev.players.has(before), "still there, as a guest")
	is_true("Back online" not in lines_of(ada), "and nothing was lost")
	is_equal([ada.account, ada.look, ada.catches.size(), ada.api.cookies], ["guest", look, 1, {}], "with everything still on this device")
