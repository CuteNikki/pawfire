class_name Session
extends Node
# What the game knows about the player, everyone else
# and the camp, and everything it can tell the server. It draws nothing. Whoever shows something reads it from here, and hears
# from `changed` when it's something else now.
#
# What comes from the server stays as it is in there, with the same names in camelCase: see Protocol, Looks, CampTime, Weather,
# Camps, Friends, Parties and TableRules for what's in it. Where Pawfire has null, the properties below are empty.
#
# To play: add it to the tree, set `make_island` and `pose_now`, call `start`, and then `join`.

# One of the properties below has another value. They are never changed in place, other than `players`, `motions`, `tables`,
# `lit` and what's in `chat`.
signal changed(what: StringName)
# Something the server said while at a camp, after everything here is up to date with it. `arrived` is this device's clock then,
# see ServerClock.here. Others are seen a moment late: RemoteMotion.delay says how long to wait with what they do.
signal heard(event: Dictionary, arrived: float)
# The player isn't at that camp anymore: they are in the menu, or about to be somewhere else, where a `welcome` follows
signal stopped
# The player's line came in: what was on it, which may be nothing, and what's special about it, such as "Your first!"
signal caught(what: Dictionary, news: String)
# A message, or someone who comes and goes: "sent", "message", "whisper", "party_message", "joined", "left", "asked", "friendly" or
# "wrong"
signal sound_wanted(sound: StringName, pitch: float)
# What lets the player into a voice chat, { url, token, listensOnly, unseen }. The chat is &"near" for the camp's, or &"party".
signal voice_entered(chat: StringName, pass_to_it: Dictionary)
# The same is over, also if there was none
signal voice_left(chat: StringName)
# Whoever changes the sky for everyone wants to see that, instead of one of their own: { time, weather, aurora }, each "camp"
signal settings_wanted(change: Dictionary)
# /fly was typed. Taking off is only asking the server with `set_flying`, but coming down is up to whoever moves the player.
signal flying_wanted(on: bool)
# They are about to go to `target`, but have to say who they are first
signal name_wanted
# A new year began where the player is, and they are at a camp: what the server's clock says, and what it said then, in ms
signal year_began(now: float, at: float)

const ERRORS := {
	full = "The camp is full right now. Try again in a bit.",
	gone = CampCalls.NO_SUCH_CAMP,
	blocked = "Those who look after this camp don't let you in.",
	guest = "This camp is only for players with an account. Sign in to join.",
	banned = "You can't play right now.",
	kicked = "The owner or a camp moderator sent you out of the camp. You can come back, if you leave the others in peace.",
	sent_out = "A game moderator sent you out. You can come back, if you leave the others in peace.",
	elsewhere = "You're playing in another tab or on another device. Press Play to go on here.",
	unreachable = "Can't reach the camp. Check your connection and try again.",
}
# How long `get_ready` may take, in ms, before the player gets in without
const READY_WITHIN := 25_000.0
# How often to say that the game goes on, in ms
const AWAKE_EVERY := 20_000.0
# From so many messages on, those about where everyone is are put together while they wait, as there are that many of them
const MANY := 200
# Hears from the server before everyone else looks at what's here
const FIRST := -100

# What everything waits for, but not longer than until then
class Wait:
	extends RefCounted
	signal over
	var until := ServerClock.here() + READY_WITHIN
	var is_over := false

	func end() -> void:
		if is_over: return
		is_over = true
		over.emit()

# What the world has to do, both may stay empty:
# Makes another island, `make_island(size: String, seed: int, is_wanted: Callable)`, and may take its time, while what the server says
# waits. Once `is_wanted` says no, such as when the player has left, the one before has to stay.
var make_island := Callable()
# Gets everything ready that the menu begins without, and may take its time too
var get_ready := Callable()
# Where the player is, `pose_now() -> Pose`, for coming back to the same place after losing the connection
var pose_now := Callable()
# What the next camp is instead of the server, such as the benchmark's
var stand_in: Connection

# Whether the player writes something that others at the camp will get
var typing := Typing.new(_tell_typing)

# "menu", "joining", "playing" or "reconnecting"
var phase := "menu"
# What went wrong, in words, or ""
var error := ""
# They are at a camp, and on their way to another one
var is_moving := false

# Who the player is. Wardrobe changes these.
var my_name := ""
# The last name for them or a camp that the server said no to, see NameCalls
var bad_name := ""
var look := {}
# The characters they saved, to go back to
var kept := []
# What they have caught, see Collection
var catches := {}
# "guest" or "signed-in". Empty until the server has said so, or when it has no accounts.
var account := ""
# Who they are at Discord, while they are signed in and the server knows
var person := {}
# Where they can sign in to their account from, while they are: { discord, steam }, each whether they can
var connected := {}
# Whether the server lets people in from Steam, once it has said so
var takes_steam := false
# How far connecting the other one is, in Steam's version: game/net/steam/steam_sign_in.gd
var connecting := {}
# "moderator", "developer" or "", as the account says. It's all there is to go by without a camp.
var account_role := ""
# What others see of them, while they are signed in and the server has said so
var privacy := {}
# Who their friends are, once the server has said so
var friends := {}
# They came back from Discord without an account
var has_sign_in_failed := false
# How far signing in with the program is, see ProgramSignIn
var signing_in := {}

# Everyone at the camp by id, oneself included, as in Protocol. `pose` is only where they were when they came, or when the player
# did: see `motions`. One's own has what was last told to the server.
var players := {}
# One's own id, and the one before losing the connection
var you := ""
var was_you := ""
# Where the others are, as RemoteMotion by id
var motions := {}
# Another number at each camp that they come to, whose code and name may change while they are there
var place := 0
# When those at everyone's camp came who did after the player, and who there is a friend or in the player's party, by their ids
var arrivals := {}
var close_here := {}
# The ids by the short number that's sent with `moves`
var numbered := {}
var clock := ServerClock.new()
# How long it takes to each of them and back, in ms, once that's known
var pings := {}
# What it's like at the camp, for everyone there: { about, mayChange: whether the player can change any of it, time, weather,
# season }
var camp := {}
# The island that's there now, { size, seed }, also in the menu
var island := {}
# Which of the island's smaller fires burn, by their number. The one in the middle, 0, always does.
var lit := {}
# What goes on at the tables: { state, match: a BoardMatch or null }
var tables := []
# The camp to join next, { code, name }, or empty for everyone's
var target := {}
# Whether the player holds their lantern or torch
var light := false

# What the player can't do for now, and why: { chat, voice }, each { reason, note, until }
var bars := {}
# For those who look after the game: whether nobody sees them, whether they fly, and how many reports are open
var ghost := { hidden = false, flying = false }
var reports := 0
# What the player is asked once more before it's done about someone: { about: "block", "send-out", "keep-out", "camp-moderator",
# "game-moderator", "new-code" or "report", id, name }, or { about: "measure", target: { player } or { report }, measure, name, reason? }
var asking := {}
# Their party, and those who want them in theirs
var party := {}
var party_invites := []
# Those whose voice the player doesn't want to hear, by their ids at the camp and in the party
var muted := {}
# How loud someone's voice is for them, by the ids they go by: see VoiceCalls.volume_of_player
var volumes := {}
# Who gets what is typed into the chat, unless it's everyone: { id, name, friend? }. Or whether that's their party.
var whisper_to := {}
var to_party := false
# How often something else than the chat has opened it to write to someone
var chat_opened := 0
# Who whispered to the player last
var last_whisper := ""

# What only Steam's version has, or null: game/net/steam/steam_program.gd
var steam: Node
var storage: Storage
var browser := BrowserPage.new()
var api: Api
var chat: ChatLines
# What can be done about all kinds of things. These ask the server over HTTP, and most of them can be awaited.
var accounts: Accounts
var wardrobe: Wardrobe
var friend_calls: FriendCalls
var party_calls: PartyCalls
var moderation: ModerationCalls
var benchmarks: BenchmarkCalls
var camp_calls: CampCalls
var names: NameCalls
var camp_team: CampTeamCalls
var voices: VoiceCalls
# What comes of what the server says
var updates: CampUpdates
# Those to the camp, to friends elsewhere and to the party are counted apart
var paces: Dictionary[StringName, ChatPace] = { &"camp": ChatPace.new(), &"friend": ChatPace.new(), &"party": ChatPace.new() }
var sounds: SessionSounds
var comings: Comings

var connection: Connection
# To the camp the player is on their way to, while they are still at another one
var next: Connection
# Whether that's the same camp once more, where they keep their seat
var _stays := false
# Whom they follow there
var following := {}
# While the player is in the menu
var lobby: Lobby
# What was done about the player last, right before the connection ends
var last_measure := ""
# What the server said, one after the other. Another island takes a moment to make, and the rest waits for it.
var waiting: Array[Array] = []
var is_busy := false
var _wait: Wait
var new_year := NewYear.new()
# When everyone sees a new look, or 0
var look_due_at := 0.0
# The player asks someone for a hug
var _wants_hug := HugRequest.new()
var last_pose := {}
var pose_told_at := 0.0
var awake_told_at := -INF

# Another folder and server are for tests
func _init(its_storage := Storage.new(), origin := ServerAddress.origin) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = FIRST
	storage = its_storage
	api = Api.new(storage, origin)
	add_child(api)
	chat = ChatLines.new(self)
	accounts = Accounts.new(self)
	wardrobe = Wardrobe.new(self)
	friend_calls = FriendCalls.new(self)
	party_calls = PartyCalls.new(self)
	moderation = ModerationCalls.new(self)
	benchmarks = BenchmarkCalls.new(self)
	camp_calls = CampCalls.new(self)
	names = NameCalls.new(self)
	camp_team = CampTeamCalls.new(self)
	voices = VoiceCalls.new(self)
	updates = CampUpdates.new(self)
	sounds = SessionSounds.new(self)
	comings = Comings.new(self)
	lobby = Lobby.new(self)
	var first := accounts.first_state()
	for part: String in first: set(part, first[part])
	volumes = voices.read_volumes()
	var last_island := storage.read_island()
	island = last_island if last_island else { size = Camps.EVERYONES_CAMP.island, seed = Camps.EVERYONES_CAMP.seed }

# Finds out who plays, and which camp is next
func start() -> void:
	browser.run_in_background(step)
	accounts.start()
	camp_calls.start()
	friend_calls.check()
	lobby.update()

func _process(_delta: float) -> void: step()

func step() -> void:
	var now := ServerClock.here()
	if connection: connection.step()
	if connection and connection.was_welcomed and now - awake_told_at >= AWAKE_EVERY: tell_awake()
	if next: next.step()
	lobby.step(now)
	names.step(now)
	accounts.step(now)
	typing.step(now)
	comings.step(now)
	if new_year.begins(now) and camp:
		chat.add_line("", "Happy New Year!", "news")
		year_began.emit(clock.time(), clock.time() - NewYear.since_midnight())
	if look_due_at > 0 and now >= look_due_at: show_look()
	# While nobody looks at the game, no frame comes that would get anything ready, and nobody sees that it isn't
	if _wait and (now >= _wait.until or browser.is_hidden()): _wait.end()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and accounts: accounts.program.ask_now()

func _exit_tree() -> void:
	disconnect_all()
	lobby.close()
	Line.wait_for_closed()

# Changes any of the properties above, all of them before anyone hears about it
func update(changes: Dictionary) -> void:
	var news: Array[StringName] = []
	for part: String in changes:
		if is_same_part(get(part), changes[part]): continue
		set(part, changes[part])
		news.append(StringName(part))
	if &"phase" in news or &"account" in news:
		if &"account" in news: lobby.close()
		lobby.update()
	elif &"my_name" in news or &"look" in news: lobby.update_in(Lobby.SETTLED)
	if &"my_name" in news: names.change()
	if &"account" in news: friend_calls.check()
	if &"look" in news: look_due_at = ServerClock.here() + Lobby.SETTLED
	if &"my_name" in news or &"look" in news or &"kept" in news or &"catches" in news: accounts.keep()
	if &"friends" in news or &"party" in news: sounds.greet()
	for part in news: changed.emit(part)

static func is_same_part(before: Variant, after: Variant) -> bool:
	if before is Dictionary or before is Array: return is_same(before, after)
	return Checked.is_same_value(before, after)

# --- Coming and going

func new_line(hello: Callable) -> Connection: return Connection.new(hello, ServerAddress.socket_of(api.origin), api.headers())

# Goes to a camp, { code, name }, or to everyone's with an empty one
func join(to := target) -> void:
	# The server lets nobody in without a name. What stands in for it does.
	if not lobby.called() and not stand_in:
		camp_calls.set_target(to)
		# While the game still loads, nobody hears that, and it asks once it's there
		camp_calls.is_invited = true
		name_wanted.emit()
		return
	disconnect_all()
	following = {}
	camp_calls.set_target(to)
	chat.go_along()
	# At a camp, everyone is there to talk to
	update({ phase = "joining", error = "", whisper_to = {}, to_party = false })
	connection = connect_to(to)

# Goes from this camp to another one. The player stays here until they are let in there.
func move_to_camp(to: Dictionary, stays := false) -> void:
	if next: next.close()
	following = {}
	_stays = stays
	update({ is_moving = true, error = "" })
	next = connect_to(to, stays)

# Comes to the same camp once more, as who they are by now, and stays where they are
func come_again() -> void:
	if phase == "joining": join()
	else: move_to_camp({} if is_at_hub() or not camp else { code = camp.about.code, name = camp.about.name }, true)

# Goes where the leader of the party went
func follow(event: Dictionary, from_menu := false) -> void:
	var to := {} if event.camp.code == null else { code = event.camp.code, name = event.camp.name }
	if from_menu: join(to)
	else: move_to_camp(to)
	following = chat.who_is("", event.name, event.look)

# Back to the menu, with what went wrong if something did
func leave(why := "") -> void:
	disconnect_all()
	stopped.emit()
	chat.go_along()
	clear_camp()
	update({ phase = "menu", error = why, whisper_to = anywhere(whisper_to), camp = {}, light = false, ghost = { hidden = false, flying = false }, reports = 0 })

func clear_camp() -> void:
	comings.forget()
	players = {}
	motions = {}
	numbered = {}
	tables = []
	lit = {}
	for part: StringName in [&"players", &"tables", &"lit"]: changed.emit(part)

func disconnect_all() -> void:
	_leave_table()
	voice_left.emit(&"near")
	voice_left.emit(&"party")
	if connection: connection.close()
	if next: next.close()
	connection = null
	next = null
	waiting.clear()
	if _wait: _wait.end()
	if is_moving: update({ is_moving = false })

# Whoever leaves on purpose says so to those they play with, who would wait for 20 seconds otherwise, as for someone who lost the connection
func _leave_table() -> void: if connection and tables.any(func(table: Dictionary) -> bool: return you in table.state.seats): get_up()

func is_in_menu() -> bool: return phase == "menu" or phase == "joining"

# Whether they are where so many come and go that nobody wants to read about each of them
func is_at_hub() -> bool: return not camp.is_empty() and Camps.is_hub(camp.about)

# Whom they still can whisper to from somewhere else
static func anywhere(to: Dictionary) -> Dictionary: return { id = to.friend, name = to.name, friend = to.friend } if to.get("friend") else {}

func connect_to(to: Dictionary, stays := false) -> Connection:
	# Its own one, as the camp may have another code by the time it comes back
	to = to.duplicate()
	var line: Connection = stand_in if stand_in else new_line(hello.bind(to, stays))
	# By its number, as a line that knows itself would never be freed
	var id := line.get_instance_id()
	line.to = to
	line.heard.connect(take.bind(id))
	line.lost.connect(lose.bind(id))
	line.failed.connect(fail.bind(id))
	line.sent_back.connect(accounts.be_sent_back)
	return line

static func is_line(line: Connection, id: int) -> bool: return line != null and line.get_instance_id() == id
func is_ours(id: int) -> bool: return is_line(connection, id) or is_line(next, id)

func hello(again: bool, to: Dictionary, stays := false) -> Dictionary:
	# Whoever is just finding another name is still called what the others at the camp know them by
	var called: String = lobby.called() if lobby.called() else players.get(you, {}).get("name", "")
	var event := { type = "join", name = called, look = look, camp = to.get("code"), browser = storage.read_browser(), program = not OS.has_feature("web") }
	if ghost.hidden: event.hidden = true
	# It may have let them in before, but they were still on the way when the line broke
	var is_back: bool = again and not is_in_menu() and camp.get("about", {}).get("code") == to.get("code")
	if not is_back and not stays: return event
	if pose_now.is_valid(): event.at = pose_now.call().to_message()
	elif last_pose: event.at = last_pose
	if you: event.was = you
	return event

# What a line said before it broke doesn't count anymore, as they are welcomed anew. Whoever wasn't there yet still is on the way.
func lose(line: int) -> void:
	waiting = waiting.filter(func(one: Array) -> bool: return one[2] != line)
	if is_line(connection, line) and not is_in_menu(): update({ phase = "reconnecting" })

func fail(reason: String, line: int) -> void:
	# It's the player themselves who got in at the next camp, or they are about to be there anyway
	if is_line(connection, line) and next and (reason == "elsewhere" or next.was_welcomed):
		last_measure = ""
		return
	var text: String = last_measure if reason in ["banned", "kicked", Connection.SENT_OUT] and last_measure else ERRORS[reason.replace("-", "_")]
	last_measure = ""
	if is_line(next, line):
		next = null
		# There may be nowhere to stay, as the camp they were at only lets go of them once the next one has let them in
		if connection.is_over: leave(text)
		else: update({ is_moving = false, error = text })
		tell_followed(text)
		return
	if not is_line(connection, line): return
	if reason in ["gone", "blocked"] and not ghost.hidden: camp_calls.set_target({})
	leave(text)
	# With a page open in the menu, nobody sees what went wrong there
	tell_followed(text)

func take(event: Dictionary, arrived: float, line: int) -> void:
	# The line ends right after it, and nobody would hear why
	if event.type == "measure":
		if is_ours(line): handle(event, arrived, line)
		return
	if waiting.size() >= MANY and event.type == "moves" and _joins_last(event, arrived, line): return
	waiting.append([event, arrived, line])
	if not is_busy: _hear_all()

func _hear_all() -> void:
	is_busy = true
	while waiting:
		var first := waiting[0]
		if first[0].has("about") and make_island.is_valid(): await _go_to_island(first)
		# Not if the player has left meanwhile, or the line broke
		if not _is_next(first): continue
		waiting.pop_front()
		if is_ours(first[2]): handle(first[0], first[1], first[2])
	is_busy = false

func _is_next(one: Array) -> bool: return not waiting.is_empty() and is_same(waiting[0], one)

func _go_to_island(event: Array) -> void:
	var about: Dictionary = event[0].about
	var is_wanted := func() -> bool: return _is_next(event) and is_ours(event[2])
	if is_wanted.call() and get_ready.is_valid(): await _be_ready()
	@warning_ignore("redundant_await")
	if is_wanted.call() and not is_here(about): await make_island.call(about.island, int(about.seed), is_wanted)

# The one that's there from the start, for the menu to show. What the server says waits for it, such as the welcome at the camp of an
# invitation.
func make_first_island() -> void:
	is_busy = true
	@warning_ignore("redundant_await")
	await make_island.call(island.size, int(island.seed), Callable())
	_hear_all()

# Puts a message about where some are now into the one before, if that's all there was in between
func _joins_last(event: Dictionary, arrived: float, line: int) -> bool:
	var last: Array = waiting[-1]
	if last[2] != line or last[0].type != "moves": return false
	var latest := {}
	for move: Array in last[0].moves + event.moves: latest[move[0]] = move
	waiting[-1] = [event.merged({ moves = latest.values() }, true), arrived, line]
	return true

# Until `get_ready` is done, or it has taken too long
func _be_ready() -> void:
	var wait := Wait.new()
	_wait = wait
	_get_ready(wait)
	if not wait.is_over: await wait.over
	_wait = null

func _get_ready(wait: Wait) -> void:
	@warning_ignore("redundant_await")
	await get_ready.call()
	wait.end()

func is_here(about: Dictionary) -> bool: return island.size == about.island and island.seed == int(about.seed)

# The other camp has let the player in, so they leave this one
func arrive() -> void:
	voice_left.emit(&"near")
	if not _stays: _leave_table()
	if connection: connection.close()
	connection = next
	next = null
	if not _stays: stopped.emit()
	chat.go_along()
	update({ phase = "playing", is_moving = false, whisper_to = anywhere(whisper_to), last_whisper = "", light = light and _stays })
	tell_followed()

# Tells the player whom they went along with, or why they couldn't
func tell_followed(why := "") -> void:
	if not following: return
	if why: chat.add_about(following, "You couldn't go along with {name}. " + why, "error")
	else: chat.add_about(following, "You joined {name}, and nobody sees you" if ghost.hidden else "You went along with {name}")
	following = {}

# --- What the server says

func handle(event: Dictionary, arrived: float, line: int) -> void:
	# Whoever is blocked talks to everyone else. That they stopped writing still counts, as they may have begun before.
	if (event.type in ["chat", "roll"] or event.type == "typing" and event.on) and friend_calls.relation_to(event.id) == "blocked": return
	sounds.play_for(event)
	match event.type:
		"measure":
			# Before they are even there, if they don't get in
			var text := ModerationCalls.describe_event(event)
			if not event.lifted and event.measure in ["game", "kick"]: last_measure = text
			else: chat.add_measure(event)
			return
		"friends":
			friend_calls.hear(event.news)
			return
	# Whoever comes to the same camp once more goes on with what they were doing, as after losing the connection
	var goes_on := phase == "reconnecting"
	if is_line(next, line):
		goes_on = _stays
		arrive()
	match event.type:
		"voice":
			voice_entered.emit(&"near", event)
			return
		"party-voice":
			voice_entered.emit(&"party", event)
			return
		# It stays whom the player writes to, or the next line would go to everyone
		"whisper-closed", "whisper-gone":
			# Only the "Hug?" didn't get there, but they see the open arms and can say yes
			if event.type == "whisper-closed" and _wants_hug.has_words(event.to): return
			chat.add_missed(event)
			return
		"follow":
			follow(event)
			return
		"go":
			camp_calls.go(event)
			return
	var me: Dictionary = players.get(you, {})
	updates.apply(event, arrived)
	match event.type:
		"party": hear_from_party(event)
		"welcome", "about":
			if event.type == "welcome":
				if goes_on: go_on(me)
				tell_followed()
			camp_calls.be_at(event.about)
			if event.about.code != null: connection.to.code = event.about.code
			if not event.about.voice: voice_left.emit(&"near")
	heard.emit(event, arrived)

# The camp has to hear once more what the player is still doing
func go_on(before: Dictionary) -> void:
	if before.get("floatie"): set_floatie(true)
	if light: set_light(true)
	if before.get("afk"): set_afk(true)
	# Whoever the arms were open for may have come back as someone else, and then they are lowered
	var to: String = before.get("opens_for", "")
	if before.get("emote") and Looks.is_lasting(before.emote) and (not to or players.has(to)): emote(before.emote, before.dance.seed if before.get("dance") else -1, to)

func hear_from_party(event: Dictionary) -> void:
	if not event.party: voice_left.emit(&"party")
	# It says who of them is in it
	friend_calls.read()
	party_calls.keep_track(event)
	if event.news: party_calls.hear(event.news)

func settle(about: Dictionary) -> void:
	if is_here(about): return
	storage.write_island(about.island, int(about.seed))
	update({ island = { size = about.island, seed = int(about.seed) } })

# --- What it's like at the camp right now

# The camp's clock, in ms
func now() -> float: return clock.time()

# One's own entry in `players`, or an empty one
func myself() -> Dictionary: return players.get(you, {})

# "moderator", "developer" or ""
func my_role() -> String:
	var role: Variant = myself().get("role", account_role)
	return role if role else ""

# What someone is at this camp, see CampTeam. The player themselves, if nobody else is meant.
func camp_rank(id := you) -> String: return CampTeam.rank_of(players.get(id, {}))

# The time of day in hours, what the weather is and which season it is, for everyone there. Only while at a camp.
func hour() -> float: return CampTime.hour_at(camp.time, now())
func weather() -> String: return Weather.weather_at(camp.weather, camp.season.season, now())
func season() -> String: return camp.season.season if camp else Season.season_now()
func rules() -> Dictionary: return GameRules.rules_of(camp.time, camp.weather, camp.season)

func burns(fire: int) -> bool: return fire == 0 or lit.has(fire)

# Where someone sits: { table, seat }, or empty
func seat_of(id: String) -> Dictionary:
	for at in tables.size():
		var seat: int = tables[at].state.seats.find(id)
		if seat >= 0: return { table = at, seat = seat }
	return {}

# What there is to say about the game of someone who sits at a table. Empty if they don't.
#   table, seat, game, other: the id of the other one, or null
#   turn: "mine", "theirs", or "" before and after a game
#   outcome: { result: "won", "lost" or "draw", how }, or empty before that and while it goes on
#   check: whether the king of whoever's turn it is, is in danger
#   wants: { mine, theirs }, what both want to play next, or null
#   until: until when whoever's turn it is has to move, on the server's clock
func play_of(id := you) -> Dictionary:
	var found := seat_of(id)
	if not found: return {}
	var state: Dictionary = tables[found.table].state
	var game: BoardMatch = tables[found.table].match
	var seat: int = found.seat
	var other := TableRules.other_seat(seat)
	var is_on := game != null and not game.is_over() and state.ended == null
	var is_mine: bool = is_on and (game.position.turn == 0) == (seat == int(state.first))
	var outcome := {}
	if state.ended: outcome = { result = "draw" if state.ended.winner == null else ("won" if int(state.ended.winner) == seat else "lost"), how = state.ended.how }
	return {
		table = found.table,
		seat = seat,
		game = state.game,
		other = state.seats[other],
		turn = ("mine" if is_mine else "theirs") if is_on else "",
		outcome = outcome,
		check = is_on and state.game == "chess" and not game.rules.marked(game.position).is_empty(),
		wants = { mine = state.wants[seat], theirs = state.wants[other] },
		until = state.until,
	}

# --- What the player tells the server

func send(event: Dictionary) -> void: if connection: connection.send(event)

# To everyone at the camp
func show_look() -> void:
	look_due_at = 0
	if not connection or not players.has(you): return
	send({ type = "look", look = look })
	updates.change_player(myself(), { look = look })

# Where the player is. Call it as often as you like, such as every frame: it only goes out if it's something else, and not more
# often than the server wants. With `at_once` it doesn't wait for that, for before something that has to be done standing still.
func tell_pose(pose: Pose, at_once := false) -> void:
	var time := ServerClock.here()
	if not at_once and time - pose_told_at < RemoteMotion.INTERVAL: return
	var message := pose.to_message()
	if message == last_pose: return
	# Whoever goes on does nothing else anymore
	var me := myself()
	if me and (me.emote or me.fishing) and (message.x != last_pose.get("x") or message.z != last_pose.get("z") or not pose.grounded):
		updates.change_player(me, { emote = null, dance = null, fishing = null })
	last_pose = message
	pose_told_at = time
	send({ type = "move", pose = message })

# That the game goes on, however little happens in it: a browser stops it in the background, and then the server lets the player doze
func tell_awake() -> void:
	awake_told_at = ServerClock.here()
	send({ type = "awake" })

# `seed_number` is that of a dance, or which way an emote is done, and `to` is whom they open their arms for
func emote(emote_name: String, seed_number := -1, to := "") -> void:
	var event := { type = "emote", emote = emote_name }
	if seed_number >= 0: event.seed = seed_number
	if to:
		event.to = to
		if emote_name == "openArms": _wants_hug.opened(to)
	send(event)
	updates.change_player(myself(), {
		emote = emote_name if Looks.is_lasting(emote_name) else null,
		dance = { seed = seed_number, since = now() } if emote_name == "dance" else null,
		opens_for = to if emote_name == "openArms" else "",
	})

func stop_emote() -> void:
	send({ type = "emote", emote = null })
	updates.change_player(myself(), { emote = null, dance = null })

# Pats or hugs someone within Protocol.TOUCH_REACH. A hug only happens if they have their arms open for the player, or want to hug them at the same moment.
func touch(kind: String, to: String, seed_number := 0) -> void: send({ type = "touch", touch = kind, to = to, seed = seed_number })

func set_floatie(on: bool) -> void:
	send({ type = "floatie", on = on })
	updates.change_player(myself(), { floatie = on })

func set_light(on: bool) -> void:
	send({ type = "light", on = on })
	updates.change_player(myself(), { light = on })
	update({ light = on })

# Away for a while, or back
func set_afk(on: bool) -> void:
	send({ type = "afk", on = on })
	updates.change_player(myself(), { afk = on })

func cast(x: float, z: float) -> void:
	send({ type = "cast", at = { x = x, z = z } })
	updates.change_player(myself(), { fishing = { x = x, z = z } })
func reel() -> void: send({ type = "reel" })
# They are somewhere else now, which the server knows
func stop_fishing() -> void: updates.change_player(myself(), { fishing = null })
# Gives the sea back what hangs on the rod
func release(x: float, z: float) -> void:
	send({ type = "release", at = { x = x, z = z } })
	updates.change_player(myself(), { carries = null })

# One of Cooking.FOODS, or "catch" for what hangs on the rod
func cook(food: String) -> void: send({ type = "cook", food = food })
# Lights the campfire they stand at
func kindle() -> void: send({ type = "kindle" })
# Takes it off the fire. Walking off does that too.
func take_off() -> void: send({ type = "take" })
func eat() -> void: send({ type = "eat" })
func offer(to: String) -> void: send({ type = "offer", to = to })
func accept(from: String) -> void: send({ type = "accept", from = from })

func make_snowball() -> void:
	send({ type = "snowball" })
	updates.change_player(myself(), { snowball = true })
func throw_snowball(from: Vector3, velocity: Vector3) -> void:
	send({ type = "throw", from = place_of(from), velocity = place_of(velocity) })
	updates.change_player(myself(), { snowball = false })
# The player's snowball hit someone
func hit(to: String) -> void: send({ type = "splat", to = to })

static func place_of(at: Vector3) -> Dictionary: return { x = at.x, y = at.y, z = at.z }

# Sits down at a table to play. Whoever is there first picks the game, and the other one has to want the same.
func sit_down(table: int, seat: int, game: String) -> void: send({ type = "sit-down", table = table, seat = seat, game = game })
func get_up() -> void: send({ type = "get-up" })
# One of the options of the match at the player's table
func play(move: Dictionary) -> void:
	var found := seat_of(you)
	if found and tables[found.table].match: send({ type = "play", move = move, at = tables[found.table].match.moves.size() })
# Loses the game, but stays at the table
func give_up() -> void: send({ type = "give-up" })
# While they wait for someone, or for after this one
func want_game(game: String) -> void: send({ type = "next-game", game = game })

# Goes back to the fire in the middle
func respawn() -> void: send({ type = "respawn" })

# Asks how long an answer takes, which is `delay` in ms then. That's -1 until it's known.
func measure_delay() -> void: if connection: connection.ping()
func delay() -> float: return connection.delay() if connection else -1.0

# What the camp is called, who can come, and how many: see Camps
func change_details(details: Dictionary) -> void:
	var wanted := details.duplicate()
	wanted.erase("code")
	send({ type = "details", details = wanted })
	if "name" in details.get("changed", []): names.check(details.name)

# Changes the time, the weather, the season or how they go on, for everyone. One of the four events for that, see CampSky.
func change_sky(event: Dictionary) -> void:
	send(event)
	match event.type:
		"time": settings_wanted.emit({ time = "camp" })
		"weather": settings_wanted.emit({ weather = "camp", time = "camp", aurora = "camp" } if event.change == "aurora" else { weather = "camp" })
		"rule": if event.rule == "auroras": settings_wanted.emit({ aurora = "camp" })
# { hour }, { moves } or { zone }
func change_time(change: Dictionary) -> void: change_sky({ type = "time" }.merged(change))
# One of Weather.WEATHERS, "stop", "go" or "aurora"
func change_weather(change: String) -> void: change_sky({ type = "weather", change = change })
# One of Season.SEASONS, "stop" or "go"
func change_season(change: String) -> void: change_sky({ type = "season", change = change })
# { rule, value }, see GameRules
func change_rule(change: Dictionary) -> void: change_sky({ type = "rule" }.merged(change))

# For everyone to see that the player writes something, or only for the player with the id `to`
func write(on: bool, to := "") -> void: typing.write(on, to, ServerClock.here())
func _tell_typing(on: bool, to: String) -> void: send({ type = "typing", on = on, to = to } if to else { type = "typing", on = on })
# To everyone, or only to the player with the id `to`
# What the player does, such as "looks at the stars", for everyone at the camp
func say_action(text: String) -> void: _say({ type = "chat", text = text, action = true })
# "dice" or "coin". What comes up is the server's to say.
func roll(of: String) -> void: _say({ type = "roll", of = of })
# What came up, in a word
static func side_of(event: Dictionary) -> String: return str(int(event.side)) if event.of == "dice" else "heads" if event.side == 1 else "tails"
func say(text: String, to := "") -> void: _say({ type = "chat", text = text, to = to } if to else { type = "chat", text = text })
func _say(event: Dictionary) -> void:
	paces.camp.count(ServerClock.here())
	send(event)
# What goes to friends and the party goes through this, as the menu has a connection of its own
func line_anywhere() -> Connection: return lobby.connection if is_in_menu() else connection
# To a friend, wherever they are, by the id of the friendship
func say_to_friend(text: String, friend: String) -> void: _say_anywhere({ type = "friend-chat", to = friend, text = text }, &"friend")
func say_to_party(text: String) -> void: _say_anywhere({ type = "party-chat", text = text }, &"party")
func _say_anywhere(event: Dictionary, whom: StringName) -> void:
	if not line_anywhere(): return
	paces[whom].count(ServerClock.here())
	line_anywhere().send(event)
# Opens the chat to write to someone, or to the party
func write_to(someone: Dictionary) -> void: update({ whisper_to = someone, to_party = false, chat_opened = chat_opened + 1 })
func write_to_party() -> void: update({ whisper_to = {}, to_party = true, chat_opened = chat_opened + 1 })

# Everything from here on is only for those who look after the game. Has nobody see the player, or everyone again.
func set_hidden(on: bool) -> void: send({ type = "ghost", hidden = on })
# The server says yes with `ghost`. To come down, only tell it once they are on the ground.
func set_flying(on: bool) -> void: send({ type = "ghost", flying = on })
# Goes to someone, wherever they are
func go_to(to: String) -> void: send({ type = "go-to", to = to })
# Has someone at the same camp come
func bring(who: String) -> void:
	if ghost.hidden: chat.fail("You can't bring anyone while nobody can see you")
	else: send({ type = "bring", who = who })
# Goes to whom a report is about, without anyone seeing that
func look_into(report: String) -> void: send({ type = "look-into", report = report })
# Tells something to everyone who plays
func announce(text: String) -> void: send({ type = "announce", text = text })
