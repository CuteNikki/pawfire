class_name Accounts
extends RefCounted
# Finds out who plays, and keeps what they make theirs, on the server for those with an
# account, and on this device for everyone else.

const ADDRESS := "/api/account"
const DATA := "/api/account/data"
const PRIVACY := "/api/privacy"
const SIGN_OUT := "/api/sign-out"
const SIGN_IN := "/api/auth/discord"
const PLACES := { "discord": "/api/account/discord", "steam": "/api/account/steam" }
# What everything about the player is saved as
const DATA_FILE := "pawfire-data.json"
# How long nothing has to change before it's sent, in ms, as finding a look takes a few clicks
const SETTLED := 1000.0
# When to try again after the server couldn't be reached, in ms
const RETRY := 15000.0

var session: Session
# How the program does it
var program: ProgramSignIn
# The account's save on this device, see Storage.read_account, while someone is signed in
var copy: Dictionary
# When to send it, or 0
var due_at := 0.0
# When to ask again who plays, or 0
var ask_at := 0.0
var is_sending := false
signal was_sent
# Changes of the privacy that aren't answered yet
var asked_privacy := 0
var answered_privacy := 0
signal privacy_answered
# Whether the server was asked for something after which it ends the connection, and hasn't answered yet
var _is_leaving := false
# Whether they may not be signed in anymore, until the server has said so
var _is_in_doubt := false
# How often it became known who they are, or what the server has. What was asked before that and is answered after it is old by then.
var _news := 0
# What the player wants to do with the account, &"leave" or &"delete" it, also if nobody knows yet whether that worked
var _wants := &""
# Whether nobody saw them at the camp when they were signed out
var _was_hidden := false

func _init(its_session: Session) -> void:
	session = its_session
	program = ProgramSignIn.new(session)
	copy = session.storage.read_account()

# What the player has made theirs before the server has said anything
func first_state() -> Dictionary:
	var save: Dictionary = copy.mine if copy else session.storage.read_guest()
	return { my_name = save.name, look = save.look, kept = save.kept, catches = save.catches, account = "signed-in" if copy else "" }

func current() -> Dictionary:
	return { name = Texts.clean_text(session.my_name, Protocol.MAX_NAME_LENGTH), look = session.look, kept = session.kept, catches = session.catches }

# Shows a save, leaving alone what's the same
func show(save: Dictionary) -> void:
	if not Saves.is_same_save(save, current()): session.update({ my_name = save.name, look = save.look, kept = save.kept, catches = save.catches })

func start() -> void:
	if session.browser.take_parameter("sign-in") == "failed": session.update({ has_sign_in_failed = true })
	# What was caught in another window, or the next change here would write over it
	session.browser.listen("storage", func(event: Variant) -> void: if event and event.key in [Storage.GUEST, Storage.ACCOUNT]: join_other_window())
	# Whoever closes the page right after a change. The answer won't be heard, so it's compared the next time.
	session.browser.listen("pagehide", func(_event: Variant) -> void: if copy and is_news(): session.browser.send_last(ADDRESS, JSON.stringify({ revision = copy.revision, save = copy.mine, looks = Looks.VERSION })))
	session.browser.listen("online", func(_event: Variant) -> void: check())
	check()

func join_other_window() -> void:
	var other := session.storage.read_account()
	if copy and copy.id != other.get("id") or not copy and other: return
	var there: Dictionary = other.mine.catches if copy else session.storage.read_guest().catches
	var all := Collection.join_collections(session.catches, there)
	if not Collection.is_same_collection(all, session.catches): session.update({ catches = all })

# Whatever the player changes about their character ends up here
func keep() -> void:
	if not copy: session.storage.write_guest({ name = session.my_name, look = session.look, kept = session.kept, catches = session.catches })
	elif not Saves.is_same_save(copy.mine, current()): change(copy.merged({ mine = current() }, true))

# Whether there's something the server doesn't have yet
func is_news() -> bool: return copy.base == null or not Saves.is_same_save(copy.base, copy.mine)

static func bring(base: Variant, mine: Dictionary, theirs: Dictionary, newer: String) -> Dictionary:
	if base: return Saves.merge_saves(base, mine, theirs, newer)
	return theirs.merged({ kept = Saves.join_kept(theirs.kept, mine.kept).kept, catches = Collection.join_collections(theirs.catches, mine.catches) }, true)

func change(next: Dictionary) -> void:
	copy = next
	session.storage.write_account(copy)
	if is_news(): schedule(SETTLED)

func schedule(wait: float) -> void: due_at = ServerClock.here() + wait

func step(now: float) -> void:
	program.step(now)
	if ask_at > 0 and now >= ask_at: check()
	if due_at == 0 or now < due_at: return
	due_at = 0
	send()

# Brings the server what's new
func send() -> void:
	if is_sending:
		await was_sent
		return
	is_sending = true
	if copy and is_news(): await send_now()
	is_sending = false
	was_sent.emit()
	# Something else may have changed meanwhile
	if copy and is_news() and due_at == 0: schedule(SETTLED)

func send_now() -> void:
	var id: String = copy.id
	var mine: Dictionary = copy.mine
	var answer := await session.api.ask("PUT", ADDRESS, { revision = copy.revision, save = mine, looks = Looks.VERSION })
	# Signed out, or as someone else, while it was on its way
	if copy.get("id") != id: return
	if answer.status == HTTPClient.RESPONSE_UNAUTHORIZED:
		become_guest()
		return
	var body: Dictionary = answer.body if answer.body is Dictionary else {}
	var theirs := Saves.parse_save(body.get("save"))
	if body.get("revision"): _news += 1
	if Api.is_fine(answer) and body.get("revision"): change(copy.merged({ revision = body.revision, base = mine }, true))
	elif answer.status == HTTPClient.RESPONSE_CONFLICT and body.get("revision") and theirs:
		# Another device was faster. What was just changed here is newer.
		var merged := bring(copy.base, copy.mine, theirs, "mine")
		change({ id = id, revision = body.revision, base = theirs, mine = merged })
		show(merged)
	else: schedule(RETRY)

# Puts what the account had onto this device, so nothing is lost with it
func become_guest() -> void:
	if copy:
		var guest := session.storage.read_guest()
		session.storage.write_guest(copy.mine.merged({
			kept = Saves.join_kept(copy.mine.kept, guest.kept).kept,
			catches = Collection.join_collections(copy.mine.catches, guest.catches),
		}, true))
	_be_guest()

# The server doesn't take whoever is at a camp for the account anymore, so they come there once more as the guest that they are by now.
# Where only accounts may be, that says so. A guest who never said a name can't come, and is asked for one before the next camp.
func _be_guest() -> void:
	leave_account()
	if session.lobby.called(): _come_again()
	elif session.phase != "menu": session.leave(Session.ERRORS.guest if session.camp.get("about", {}).get("accountsOnly", false) else "")

# The server says that they aren't signed in anymore. Whoever wanted that, here or in another window, leaves the account's characters to it.
# What it didn't get stays here rather than nowhere.
func _be_out() -> void:
	var leaves_it := _wants == &"leave" or not _wants and not session.storage.read_account()
	# Whoever plays here without it doesn't go on where it was
	if _wants or leaves_it: session.camp_calls.leave_behind()
	if leaves_it and not is_news(): _be_guest()
	else: become_guest()

# Whoever was there without anyone knowing goes back to where they were before that
func _come_again() -> void:
	if session.phase == "menu": return
	if _was_hidden: session.move_to_camp(session.target)
	else: session.come_again()
	_was_hidden = false

# Asks for something after which the server ends the connection to the camp. That isn't one that got lost, so until they come again it
# counts as being on the way there. What the server said, or null when it didn't work.
func _ask_and_leave(method: String, address: String) -> Variant:
	_is_leaving = true
	if session.phase != "menu": session.update({ is_moving = true })
	var answer := await session.api.ask(method, address)
	_is_leaving = false
	# Where someone has to sign in to a network first, that answers anything with a page of its own
	if Api.is_fine(answer) and answer.body is Dictionary: return answer.body
	# Perhaps only the answer got lost
	_is_in_doubt = true
	await check()
	_stay()
	return null

# The server ended the connection because of the account: that was deleted, or this device signed out. It takes them for a guest by now,
# and only they don't know.
func be_sent_back() -> void:
	if not copy: return
	_is_in_doubt = true
	if not _is_leaving: check()

func _stay() -> void: session.update({ is_moving = session.next != null })

# Goes back to what's on this device
func leave_account() -> void:
	due_at = 0
	_news += 1
	_is_in_doubt = false
	copy = {}
	session.storage.write_account({})
	session.storage.renew_counter()
	if session.steam: session.steam.sign_in.cancel()
	# Somebody else may sit here by now
	session.chat.clear()
	session.voice_left.emit(&"party")
	session.party_calls.run = ""
	session.camp_calls.own_code = ""
	_was_hidden = session.ghost.hidden
	# Whoever looks after the game doesn't anymore. The server shows them to everyone again, and in the air they come down.
	if session.ghost.flying: session.flying_wanted.emit(false)
	session.update({
		account = "guest", person = {}, connected = {}, account_role = "", privacy = {}, bars = {}, asking = {},
		party = {}, party_invites = [], muted = {}, whisper_to = {}, to_party = false, last_whisper = "",
		ghost = { hidden = false, flying = false }, reports = 0,
	})
	show(session.storage.read_guest())

func signed_in(answer: Dictionary) -> void:
	# Someone else's, whose session ended
	if copy and copy.id != answer.id: leave_account()
	_news += 1
	# The line to the camp is from before that
	var was_guest := session.account == "guest"
	var theirs := Saves.parse_save(answer.get("save"))
	if copy:
		# It goes on here. What reached the server is newer than what stayed behind on this device.
		if theirs: change({ id = answer.id, revision = answer.revision, base = theirs, mine = bring(copy.base, copy.mine, theirs, "theirs") })
		else: change(copy.merged({ revision = answer.revision }, true))
	else:
		# For the first time on this device: what was caught here moves into the account, and so do the characters saved here, as
		# far as there's room
		session.camp_calls.left_behind = ""
		var guest := session.storage.read_guest()
		var joined := Saves.join_kept(theirs.get("kept", []), guest.kept)
		var mine := (theirs if theirs else guest).merged({ kept = joined.kept, catches = Collection.join_collections(theirs.get("catches", {}), guest.catches) }, true)
		change({ id = answer.id, revision = answer.revision, base = theirs if theirs else null, mine = mine })
		session.storage.write_guest(guest.merged({ kept = joined.left, catches = {} }, true))
		session.storage.renew_counter()
	session.update({
		account = "signed-in",
		person = answer.person if answer.get("person") else {},
		connected = answer.connected if answer.get("connected") is Dictionary else {},
		account_role = answer.role if answer.get("role") else "",
		privacy = Privacy.parse_privacy(answer.get("privacy")),
		signing_in = {},
	})
	show(copy.mine)
	if was_guest: _come_again()

func check() -> void:
	ask_at = 0
	var who: String = copy.get("id", "")
	var before := _news
	var answer := await session.api.ask("GET", ADDRESS)
	if _news != before:
		# Unless they have signed in or out meanwhile, there may still be something to know
		if copy.get("id", "") == who: await check()
		return
	var status: Variant = answer.body.get("status") if Api.is_fine(answer) and answer.body is Dictionary else null
	if status:
		_is_in_doubt = false
		session.update({ takes_steam = answer.body.get("steam") == true })
	match status:
		"signed-in":
			# They still are until that's done
			if not _is_leaving: _wants = &""
			signed_in(answer.body)
		"guest":
			if copy: _be_out()
			else: session.update({ account = "guest" })
		null:
			# Servers without accounts do answer
			var is_unreached: bool = answer.status < HTTPClient.RESPONSE_BAD_REQUEST or answer.status >= HTTPClient.RESPONSE_INTERNAL_SERVER_ERROR
			if is_unreached or _is_in_doubt: ask_at = ServerClock.here() + RETRY
			# It goes on with what's on this device, but who they are there and what others see of them is only known once there's an answer
			if not copy: return
			session.update({ account = "signed-in" })
			schedule(RETRY)

# Goes to Discord, which leads back here. The program stays, and has a browser do that.
func sign_in() -> void:
	if OS.has_feature("web"): session.browser.go_to(SIGN_IN)
	else: program.start()

# Leaves the account's characters to the account, and goes back to the ones on this device. False when it didn't work.
func sign_out() -> bool:
	# Twice, as something may have changed while it was on its way
	await send()
	await send()
	_wants = &"leave"
	var said: Variant = await _ask_and_leave("POST", SIGN_OUT)
	if said != null and copy: _be_out()
	return not copy

# Deletes the account everywhere. The characters stay on this device. False when it didn't work.
func delete_account() -> bool:
	_wants = &"delete"
	var said: Variant = await _ask_and_leave("DELETE", ADDRESS)
	if said != null and copy: _be_out()
	return not copy

# Nobody signs in to this account from Discord or Steam anymore, and those who are signed in stay so. Says how it went: "done", "last" if
# there's no other way into it by now, "banned" while a ban is on, or "" when it didn't work.
func disconnect_from(place: String) -> String:
	var said: Variant = await _ask_and_leave("DELETE", PLACES[place])
	var result: Variant = said.get("result") if said != null else null
	if said == null and session.connected.get(place) == false: result = "done"
	if result == "done": _come_again()
	else: _stay()
	if not result is String: return ""
	await check()
	return result

# Saves what's stored about the player as a file, see SavedFile
func download_data(folder := "") -> String:
	var answer := await session.api.ask("GET", DATA)
	return await SavedFile.save(answer.bytes, DATA_FILE, "application/json", folder) if Api.is_fine(answer) else ""

# Shows a change of the privacy right away, see Privacy. False when it didn't work, and it's back to what it was.
func change_privacy(changes: Dictionary) -> bool:
	var before := session.privacy
	if not before: return false
	session.update({ privacy = before.merged(changes, true) })
	# One after the other, so that the last change is the one that stays
	asked_privacy += 1
	var number := asked_privacy
	while number > answered_privacy + 1: await privacy_answered
	var saved: Variant = (await session.api.send("PUT", PRIVACY, changes)).get("privacy")
	answered_privacy = number
	privacy_answered.emit()
	if not session.privacy: return saved != null
	# Unless something newer is still on its way
	if saved: _news += 1
	if saved and number == asked_privacy: session.update({ privacy = Privacy.parse_privacy(saved) })
	if not saved:
		var back := {}
		for part: String in changes: back[part] = before[part]
		session.update({ privacy = session.privacy.merged(back, true) })
	return saved != null
