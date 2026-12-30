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
# A message, or someone who comes and goes: "sent", "message", "whisper", "party_message", "joined", "left", "asked", "friendly",
# "wrong", or "won" for a new year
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
# What someone did who changed the weather, or the season
const CALLED := {
	clear = "cleared up the sky",
	cloudy = "brought the clouds",
	rain = "made it rain",
	storm = "called a thunderstorm",
	fog = "let the fog in",
	snow = "made it snow",
	blizzard = "called a blizzard",
	aurora = "called an aurora",
	stop = "stopped the weather from changing",
	go = "let the weather change by itself",
}
const TURNED := { stop = "stopped the seasons from changing", go = "let the seasons change by themselves" }
const FRIEND_SOUNDS := { asked = &"asked", invited = &"asked", accepted = &"friendly", online = &"friendly" }
const PARTY_SOUNDS := { invited = &"asked", called = &"asked", joined = &"friendly", promoted = &"friendly", left = &"left", declined = &"left", removed = &"left", ended = &"left" }
# Someone who came this long ago, in ms, just did: who of them is a friend is only known a moment later
const JUST_CAME := 5000.0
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
# Makes another island, `make_island(size: String, seed: int)`, and may take its time, while what the server says waits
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
# "game-moderator" or "report", id, name }, or { about: "measure", target: { player } or { report }, measure, name, reason? }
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
	if new_year.begins(now) and camp:
		chat.add_line("", "Happy New Year!", "news")
		sound_wanted.emit(&"won", 1.0)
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
	if &"friends" in news or &"party" in news: _greet()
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
	var line: Connection = stand_in if stand_in else new_line(hello.bind(to, stays))
	# By its number, as a line that knows itself would never be freed
	var id := line.get_instance_id()
	line.heard.connect(take.bind(id))
	line.lost.connect(func() -> void: if is_line(connection, id): update({ phase = "reconnecting" }))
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
	if not again and not stays: return event
	if pose_now.is_valid(): event.at = pose_now.call().to_message()
	elif last_pose: event.at = last_pose
	if you: event.was = you
	return event

func fail(reason: String, line: int) -> void:
	# It's the player themselves who got in at the next camp
	if reason == "elsewhere" and is_line(connection, line) and next: return
	var text: String = last_measure if reason in ["banned", "kicked", Connection.SENT_OUT] and last_measure else ERRORS[reason.replace("-", "_")]
	last_measure = ""
	if is_line(next, line):
		next = null
		update({ is_moving = false, error = text })
		tell_followed(text)
		return
	if not is_line(connection, line): return
	if reason in ["gone", "blocked"]: camp_calls.set_target({})
	leave(text)
	# With a page open in the menu, nobody sees what went wrong there
	tell_followed(text)

func take(event: Dictionary, arrived: float, line: int) -> void:
	if waiting.size() >= MANY and event.type == "moves" and _joins_last(event, arrived, line): return
	waiting.append([event, arrived, line])
	if is_busy: return
	is_busy = true
	while waiting:
		var first: Array = waiting.pop_front()
		if is_ours(first[2]) and first[0].has("about") and make_island.is_valid():
			var about: Dictionary = first[0].about
			if get_ready.is_valid(): await _be_ready()
			@warning_ignore("redundant_await")
			if is_ours(first[2]) and not is_here(about): await make_island.call(about.island, int(about.seed))
		# Not from a camp that the player has left in the meantime
		if is_ours(first[2]): handle(first[0], first[1], first[2])
	is_busy = false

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
	play_sound_of(event)
	match event.type:
		"measure":
			# Before they are even there, if they don't get in
			var text := ModerationCalls.describe_event(event)
			if not event.lifted and event.measure in ["game", "kick"]: last_measure = text
			else: chat.add_line("", text, "news" if event.lifted else "error")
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
			chat.add_missed(event)
			return
		"follow":
			follow(event)
			return
		"go":
			camp_calls.go(event)
			return
	var me: Dictionary = players.get(you, {})
	apply(event, arrived)
	match event.type:
		"party": hear_from_party(event)
		"welcome", "about":
			if event.type == "welcome":
				if goes_on: go_on(me)
				tell_followed()
			camp_calls.be_at(event.about)
			if not event.about.voice: voice_left.emit(&"near")
	heard.emit(event, arrived)

# The camp has to hear once more what the player is still doing
func go_on(before: Dictionary) -> void:
	if before.get("floatie"): set_floatie(true)
	if light: set_light(true)
	if before.get("afk"): set_afk(true)
	if before.get("emote") and Looks.is_lasting(before.emote): emote(before.emote, before.dance.seed if before.get("dance") else -1)

func hear_from_party(event: Dictionary) -> void:
	if not event.party: voice_left.emit(&"party")
	# It says who of them is in it
	friend_calls.read()
	party_calls.keep_track(event)
	if event.news: party_calls.hear(event.news)

# Keeps everything here up to date with what the server said
func apply(event: Dictionary, arrived := ServerClock.here()) -> void:
	var one: Dictionary = players.get(event.id, {}) if event.get("id") is String else {}
	match event.type:
		"welcome": be_welcomed(event, arrived)
		"about":
			_tell_island(event.about)
			update({ camp = camp.merged({ about = event.about }, true) })
			settle(event.about)
		"pings": update({ pings = event.pings })
		"joined":
			add_player(event.player)
			arrivals[event.player.id] = arrived
			_greet()
			changed.emit(&"players")
			if not is_at_hub(): chat.add_about(chat.who_is(event.player.id, event.player.name, event.player.look), "{name} joined", "joined")
		"left":
			if not one: return
			if not is_at_hub(): chat.add_about(chat.who_is(event.id, one.name), "{name} left", "left")
			players.erase(event.id)
			motions.erase(event.id)
			arrivals.erase(event.id)
			close_here.erase(event.id)
			if numbered.get(int(one.number)) == event.id: numbered.erase(int(one.number))
			changed.emit(&"players")
		"moves":
			clock.sync(event.time, arrived)
			for move: Array in event.moves:
				var motion: RemoteMotion = motions.get(numbered.get(move[0], ""))
				if motion: motion.add(event.time, move[1])
		"emote":
			if not one: return
			one.emote = event.emote if Looks.is_lasting(event.emote) else null
			one.dance = event.dance if event.emote == "dance" else null
		"look": change_player(one, { look = event.look })
		"floatie", "light", "snowball", "afk": change_player(one, { event.type: event.on })
		"fishing": change_player(one, { fishing = event.at })
		"catch":
			change_player(one, { fishing = null, carries = event.catch })
			if event.id == you: caught.emit(event.catch if event.catch else {}, wardrobe.count_catch(event.catch) if event.catch else "")
		"release": change_player(one, { carries = null })
		"snack":
			change_player(one, { snack = event.snack })
			# What hung on the rod is on the stick now
			if one and event.how == "cook" and event.snack and event.snack.food is Dictionary: one.carries = null
		"throw": change_player(one, { snowball = false })
		"fire":
			if event.lit: lit[int(event.fire)] = true
			else: lit.erase(int(event.fire))
			changed.emit(&"lit")
		"table":
			set_table(int(event.table), event.state)
			changed.emit(&"tables")
		"played":
			var table: Dictionary = tables[int(event.table)] if event.table < tables.size() else {}
			if not table or not table.match or not table.match.play(event.move): return
			table.state = table.state.merged({ moves = table.match.moves, until = event.until }, true)
			changed.emit(&"tables")
		"time":
			update({ camp = camp.merged({ time = event.campTime }, true) })
			if event.id == null: return
			var time := CampTime.clock_time(event.campTime.hour)
			var place := ", as in " + CampTime.place_of(event.campTime.zone) if event.campTime.zone else ""
			if event.set: chat.add_done(event.id, "set the time to %s%s" % [time, place])
			else: chat.add_done(event.id, "let time go on" if event.campTime.moves else "stopped the time at " + time)
		"weather":
			update({ camp = camp.merged({ time = event.campTime, weather = event.campWeather }, true) })
			chat.add_done(event.id, CALLED[event.change])
		"season":
			var news := SeasonWords.news(season(), event.campSeason.season)
			update({ camp = camp.merged({ season = event.campSeason }, true) })
			if event.id == null:
				if news: chat.add_line("", news)
			else: chat.add_done(event.id, TURNED[event.change] if TURNED.has(event.change) else SeasonWords.WORDS[event.change].turned)
		"camp", "rule":
			update({ camp = camp.merged({ time = event.campTime, weather = event.campWeather, season = event.campSeason }, true) })
			if event.type == "rule": chat.add_done(event.id, RuleWords.rule_done(event.rule, event.value))
		"role":
			if event.get("isNew"):
				var news := "You are a game moderator now, and look after the whole game, at every camp. Look under Menu > Game moderation, or interact with someone"
				chat.add_line("", news if event.role else "You aren't a game moderator anymore", "news")
			change_player(one, { role = event.role })
			if event.id == you: update({ account_role = event.role if event.role else "" })
			if camp and event.has("mayChange"): update({ camp = camp.merged({ mayChange = event.mayChange }, true) })
		"camp-moderator":
			if event.id != null: change_player(players.get(event.id, {}), { isCampModerator = event.on })
			# Only who it is about hears what the camp is called
			if event.has("camp"): chat.add_line("", ("You are a camp moderator of %s now, and only there. Look under Menu > Camp, or interact with someone" if event.on else "You aren't a camp moderator of %s anymore") % event.camp, "news")
		"game-moderator":
			var news := "{name} is a game moderator now, picked by %s" if event.on else "{name} isn't a game moderator anymore, removed by %s"
			if event.on and my_role() == "developer": news += ". Not right? Remove them under Menu > Game moderation > Tools"
			chat.add_about(chat.who_is("", event.name, event.look), news % event.by, "news")
		"ghost": update({ ghost = { hidden = event.hidden, flying = event.flying } })
		"bars": update({ bars = event.bars })
		"reports":
			update({ reports = int(event.open) })
			if event.news: chat.add_about(chat.who_is("", event.news.by, event.news.look), "{name} reported %s. Look under Menu > Game moderation" % event.news.name, "news")
		"announcement": chat.add_line("Pawfire", event.text, "news")
		"correct":
			last_pose = Pose.from(event.pose).to_message()
			if event.get("by"): chat.add_about(chat.who_is("", event.by, event.get("look")), "{name} brought you here")
		"party":
			update({ party = event.party if event.party else {}, party_invites = event.invites })
			if not event.party: update({ to_party = false })
		"party-chat": chat.add(chat.who_is(event.id, event.name), "to the party", "party", event.text)
		"friend-chat":
			if event.sent: chat.add(chat.yourself(), "whispers to " + event.name, "whisper", event.text)
			else:
				chat.add(chat.who_is(event.friend, event.name), "whispers to you", "whisper", event.text)
				update({ last_whisper = event.friend })
		"friend-missed":
			var called := "Your friend"
			for friend: Dictionary in friends.get("friends", []): if friend.id == event.friend: called = friend.name
			var why := "isn't playing right now" if event.why == "away" else "doesn't take whispers right now"
			chat.add_about(chat.who_is(event.friend, called), "{name} %s, so they didn't get that" % why, "error")
		"roll": chat.add_about(chat.who_is(event.id, event.name), "{name} rolled a %d" % event.side if event.of == "dice" else "{name} flipped a coin: " + side_of(event), event.of)
		"chat":
			if event.get("action"): chat.add_action(chat.who_is(event.id, event.name), event.text)
			elif not event.has("to"): chat.add(chat.who_is(event.id, event.name), "", "", event.text)
			elif event.id == you: chat.add(chat.yourself(), "whispers to " + players.get(event.to, { name = "someone" }).name, "whisper", event.text)
			else:
				chat.add(chat.who_is(event.id, event.name), "whispers to you", "whisper", event.text)
				update({ last_whisper = event.id })

func be_welcomed(event: Dictionary, arrived: float) -> void:
	if phase == "reconnecting": chat.add_line("", "Back online")
	was_you = you
	players = {}
	motions = {}
	numbered = {}
	arrivals = {}
	close_here = {}
	lit = {}
	tables = []
	clock = ServerClock.new()
	clock.sync(event.time, arrived)
	you = event.you
	for player: Dictionary in event.players: add_player(player)
	for fire: float in event.lit: lit[int(fire)] = true
	for at: int in event.tables.size(): set_table(at, event.tables[at])
	last_pose = Pose.from(players[you].pose).to_message() if players.has(you) else {}
	settle(event.about)
	# Before the phase, for whoever looks at all of it then
	for part: StringName in [&"you", &"players", &"lit", &"tables"]: changed.emit(part)
	update({
		camp = { about = event.about, mayChange = event.mayChange, time = event.campTime, weather = event.campWeather, season = event.campSeason },
		pings = {},
		bars = {},
		error = "",
	})
	update({ phase = "playing" })

func settle(about: Dictionary) -> void:
	if is_here(about): return
	storage.write_island(about.island, int(about.seed))
	update({ island = { size = about.island, seed = int(about.seed) } })

# Everyone stands by the fire of another one all at once. Only the owner can pick it, also from somewhere else.
func _tell_island(about: Dictionary) -> void:
	var before: Dictionary = camp.get("about", {})
	if not before or before.island == about.island and before.seed == about.seed: return
	for one: Dictionary in players.values(): if one.get("isOwner"):
		chat.add_done(one.id, "picked another island")
		return
	chat.add_line("", "The camp is on another island now")

func add_player(player: Dictionary) -> void:
	players[player.id] = player
	numbered[int(player.number)] = player.id
	if player.id != you: motions[player.id] = RemoteMotion.new(Pose.from(player.pose), player.id, player.look.species)

func change_player(one: Dictionary, change: Dictionary) -> void:
	if not one: return
	one.merge(change, true)
	changed.emit(&"players")

func set_table(at: int, state: Dictionary) -> void:
	while tables.size() <= at: tables.append({ state = {}, match = null })
	var table: Dictionary = tables[at]
	var before: Dictionary = table.state
	table.state = state
	if state.moves == null:
		table.match = null
		return
	# The same game goes on, unless something was missed
	var is_same_game: bool = table.match != null and before.game == state.game and before.first == state.first and table.match.moves.size() == state.moves.size()
	if not is_same_game: table.match = BoardMatch.new(state.game, state.moves)

# Everyone's notes are a little higher or lower than those of others, and always the same
static func voice_of(called: String) -> float:
	var sum := 7
	for i in called.length(): sum = (sum * 31 + called.unicode_at(i)) % 997
	return pow(2, (sum / 997.0 - 0.5) * 0.6)

# Whoever sits across the table from the player and wants to play something next, which they didn't before, or ""
func _asks_to_play(table: int, state: Dictionary) -> String:
	var seat: int = state.seats.find(you)
	if seat < 0 or table >= tables.size(): return ""
	var other := TableRules.other_seat(seat)
	var game: Variant = state.wants[other]
	return state.seats[other] if game != null and game != tables[table].state.wants[other] else ""

# What someone wrote, who came and went, and what friends and the party want, before that has changed anything
func play_sound_of(event: Dictionary) -> void:
	var sound: Variant = null
	var pitch := 1.0
	match event.type:
		"chat", "roll", "party-chat", "friend-chat":
			var is_mine: bool = event.sent if event.type == "friend-chat" else event.id == (party.get("you", "") if event.type == "party-chat" else you)
			if is_mine: sound = &"sent"
			else:
				sound = &"party_message" if event.type == "party-chat" else (&"message" if event.type in ["chat", "roll"] and not event.has("to") else &"whisper")
				pitch = voice_of(event.name)
		"joined", "left":
			# There it's only about friends and the party, and nobody else is told apart
			if not is_at_hub() or (event.type == "left" and close_here.has(event.id)): sound = StringName(event.type)
		# As when they ask for a hug
		"offer": if event.to == you:
			sound = &"whisper"
			pitch = voice_of(players.get(event.id, {}).get("name", ""))
		"table":
			var asks := _asks_to_play(int(event.table), event.state)
			if asks:
				sound = &"whisper"
				pitch = voice_of(players.get(asks, {}).get("name", ""))
		"friends": if event.news: sound = FRIEND_SOUNDS.get(event.news.kind)
		"party": if event.news: sound = PARTY_SOUNDS.get(event.news.kind)
	if sound != null: sound_wanted.emit(sound, pitch)

# Finds out who at the camp is a friend or in the party, and those who just came are heard at everyone's camp as well
func _greet() -> void:
	for id: String in friend_calls.close_ones():
		if id == you or not players.has(id) or close_here.has(id): continue
		close_here[id] = true
		if is_at_hub() and arrivals.has(id) and ServerClock.here() - arrivals[id] < JUST_CAME: sound_wanted.emit(&"joined", 1.0)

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
	change_player(myself(), { look = look })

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
		change_player(me, { emote = null, dance = null, fishing = null })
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
	if to: event.to = to
	send(event)
	change_player(myself(), {
		emote = emote_name if Looks.is_lasting(emote_name) else null,
		dance = { seed = seed_number, since = now() } if emote_name == "dance" else null,
	})

func stop_emote() -> void:
	send({ type = "emote", emote = null })
	change_player(myself(), { emote = null, dance = null })

# Pats or hugs someone within Protocol.TOUCH_REACH. A hug only happens if they have their arms open for the player.
func touch(kind: String, to: String, seed_number := 0) -> void: send({ type = "touch", touch = kind, to = to, seed = seed_number })

func set_floatie(on: bool) -> void:
	send({ type = "floatie", on = on })
	change_player(myself(), { floatie = on })

func set_light(on: bool) -> void:
	send({ type = "light", on = on })
	change_player(myself(), { light = on })
	update({ light = on })

# Away for a while, or back
func set_afk(on: bool) -> void:
	send({ type = "afk", on = on })
	change_player(myself(), { afk = on })

func cast(x: float, z: float) -> void:
	send({ type = "cast", at = { x = x, z = z } })
	change_player(myself(), { fishing = { x = x, z = z } })
func reel() -> void: send({ type = "reel" })
# Gives the sea back what hangs on the rod
func release(x: float, z: float) -> void:
	send({ type = "release", at = { x = x, z = z } })
	change_player(myself(), { carries = null })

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
	change_player(myself(), { snowball = true })
func throw_snowball(from: Vector3, velocity: Vector3) -> void:
	send({ type = "throw", from = place_of(from), velocity = place_of(velocity) })
	change_player(myself(), { snowball = false })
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
func say_action(text: String) -> void: send({ type = "chat", text = text, action = true })
# "dice" or "coin". What comes up is the server's to say.
func roll(of: String) -> void: send({ type = "roll", of = of })
# What came up, in a word
static func side_of(event: Dictionary) -> String: return str(int(event.side)) if event.of == "dice" else "heads" if event.side == 1 else "tails"
func say(text: String, to := "") -> void: send({ type = "chat", text = text, to = to } if to else { type = "chat", text = text })
# What goes to friends and the party goes through this, as the menu has a connection of its own
func line_anywhere() -> Connection: return lobby.connection if is_in_menu() else connection
# To a friend, wherever they are, by the id of the friendship
func say_to_friend(text: String, friend: String) -> void: if line_anywhere(): line_anywhere().send({ type = "friend-chat", to = friend, text = text })
func say_to_party(text: String) -> void: if line_anywhere(): line_anywhere().send({ type = "party-chat", text = text })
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
func bring(who: String) -> void: send({ type = "bring", who = who })
# Goes to whom a report is about, without anyone seeing that
func look_into(report: String) -> void: send({ type = "look-into", report = report })
# Tells something to everyone who plays
func announce(text: String) -> void: send({ type = "announce", text = text })
