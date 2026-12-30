class_name CampUpdates
extends RefCounted
# Keeps what the session knows about the camp up to date with what the server says, and tells about it in the chat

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

var session: Session

func _init(its_session: Session) -> void: session = its_session

func apply(event: Dictionary, arrived := ServerClock.here()) -> void:
	var one: Dictionary = session.players.get(event.id, {}) if event.get("id") is String else {}
	match event.type:
		"welcome": be_welcomed(event, arrived)
		"about":
			_tell_island(event.about)
			session.update({ camp = session.camp.merged({ about = event.about }, true) })
			if session.is_here(event.about): return
			session.settle(event.about)
			# Other fires and tables stand there. The server says next what's at each of the tables.
			session.lit = {}
			session.tables = []
			for part: StringName in [&"lit", &"tables"]: session.changed.emit(part)
		"pings": session.update({ pings = event.pings })
		"joined":
			add_player(event.player)
			session.arrivals[event.player.id] = arrived
			session.sounds.greet()
			session.changed.emit(&"players")
			if not session.is_at_hub(): session.chat.add_about(session.chat.who_is(event.player.id, event.player.name, event.player.look), "{name} joined", "joined")
		"left":
			if not one: return
			if not session.is_at_hub(): session.chat.add_about(session.chat.who_is(event.id, one.name), "{name} left", "left")
			session.players.erase(event.id)
			session.motions.erase(event.id)
			session.arrivals.erase(event.id)
			session.close_here.erase(event.id)
			if session.numbered.get(int(one.number)) == event.id: session.numbered.erase(int(one.number))
			session.changed.emit(&"players")
		"moves":
			session.clock.sync(event.time, arrived)
			for move: Array in event.moves:
				var motion: RemoteMotion = session.motions.get(session.numbered.get(move[0], ""))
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
			if event.id == session.you: session.caught.emit(event.catch if event.catch else {}, session.wardrobe.count_catch(event.catch) if event.catch else "")
		"release": change_player(one, { carries = null })
		"snack":
			change_player(one, { snack = event.snack })
			# What hung on the rod is on the stick now
			if one and event.how == "cook" and event.snack and event.snack.food is Dictionary: one.carries = null
		"throw": change_player(one, { snowball = false })
		"fire":
			if event.lit: session.lit[int(event.fire)] = true
			else: session.lit.erase(int(event.fire))
			session.changed.emit(&"lit")
		"table":
			set_table(int(event.table), event.state)
			session.changed.emit(&"tables")
		"played":
			var table: Dictionary = session.tables[int(event.table)] if event.table < session.tables.size() else {}
			if not table or not table.match or not table.match.play(event.move): return
			table.state = table.state.merged({ moves = table.match.moves, until = event.until }, true)
			session.changed.emit(&"tables")
		"ghost":
			session.update({ ghost = { hidden = event.hidden, flying = event.flying } })
			if session.camp: session.camp_calls.be_at(session.camp.about)
		"bars": session.update({ bars = event.bars })
		"reports":
			session.update({ reports = int(event.open) })
			if event.news: session.chat.add_about(session.chat.who_is("", event.news.by, event.news.look), "{name} reported %s. Look under Menu > Game moderation" % event.news.name, "news")
		"announcement": session.chat.add_line("Pawfire", event.text, "news")
		"correct":
			session.last_pose = Pose.from(event.pose).to_message()
			if event.get("by"): session.chat.add_about(session.chat.who_is("", event.by, event.get("look")), "{name} brought you here")
		"party":
			session.update({ party = event.party if event.party else {}, party_invites = event.invites })
			if not event.party: session.update({ to_party = false })
		"time", "weather", "season", "camp", "rule": _change_sky(event)
		"role", "camp-moderator", "game-moderator": _change_ranks(event, one)
		"party-chat", "friend-chat", "friend-missed", "roll", "chat": _hear_words(event)

# Everyone stands by the fire of another one all at once. Only the owner can pick it, also from somewhere else.
func _tell_island(about: Dictionary) -> void:
	var before: Dictionary = session.camp.get("about", {})
	if not before or before.island == about.island and before.seed == about.seed: return
	for one: Dictionary in session.players.values(): if one.get("isOwner"):
		session.chat.add_done(one.id, "picked another island")
		return
	session.chat.add_line("", "The camp is on another island now")

# The time, the weather and the season at the camp, and its rules
func _change_sky(event: Dictionary) -> void:
	match event.type:
		"time":
			session.update({ camp = session.camp.merged({ time = event.campTime }, true) })
			if event.id == null: return
			var time := CampTime.clock_time(event.campTime.hour)
			var place := ", as in " + CampTime.place_of(event.campTime.zone) if event.campTime.zone else ""
			if event.set: session.chat.add_done(event.id, "set the time to %s%s" % [time, place])
			else: session.chat.add_done(event.id, "let time go on" if event.campTime.moves else "stopped the time at " + time)
		"weather":
			session.update({ camp = session.camp.merged({ time = event.campTime, weather = event.campWeather }, true) })
			session.chat.add_done(event.id, CALLED[event.change])
		"season":
			var news := SeasonWords.news(session.season(), event.campSeason.season)
			session.update({ camp = session.camp.merged({ season = event.campSeason }, true) })
			if event.id == null:
				if news: session.chat.add_line("", news)
			else: session.chat.add_done(event.id, TURNED[event.change] if TURNED.has(event.change) else SeasonWords.WORDS[event.change].turned)
		"camp", "rule":
			session.update({ camp = session.camp.merged({ time = event.campTime, weather = event.campWeather, season = event.campSeason }, true) })
			if event.type == "rule": session.chat.add_done(event.id, Commands.rule_done(event.rule, event.value))

# Who looks after the camp or the game
func _change_ranks(event: Dictionary, one: Dictionary) -> void:
	match event.type:
		"role":
			if event.get("isNew"):
				var news := "You are a game moderator now, and look after the whole game, at every camp. Look under Menu > Game moderation, or interact with someone"
				session.chat.add_line("", news if event.role else "You aren't a game moderator anymore", "news")
			change_player(one, { role = event.role })
			if event.id == session.you: session.update({ account_role = event.role if event.role else "" })
			if session.camp and event.has("mayChange"): session.update({ camp = session.camp.merged({ mayChange = event.mayChange }, true) })
		"camp-moderator":
			if event.id != null: change_player(session.players.get(event.id, {}), { isCampModerator = event.on })
			# Only who it is about hears what the camp is called
			if event.has("camp"): session.chat.add_line("", ("You are a camp moderator of %s now, and only there. Look under Menu > Camp, or interact with someone" if event.on else "You aren't a camp moderator of %s anymore") % event.camp, "news")
		"game-moderator":
			var news := "{name} is a game moderator now, picked by %s" if event.on else "{name} isn't a game moderator anymore, removed by %s"
			if event.on and session.my_role() == "developer": news += ". Not right? Remove them under Menu > Game moderation > Tools"
			session.chat.add_about(session.chat.who_is("", event.name, event.look), news % event.by, "news")

# What someone wrote, or rolled
func _hear_words(event: Dictionary) -> void:
	match event.type:
		"party-chat": session.chat.add(session.chat.who_is(event.id, event.name), "to the party", "party", event.text)
		"friend-chat":
			if event.sent: session.chat.add(session.chat.yourself(), "whispers to " + event.name, "whisper", event.text)
			else:
				session.chat.add(session.chat.who_is(event.friend, event.name), "whispers to you", "whisper", event.text)
				session.update({ last_whisper = event.friend })
		"friend-missed":
			var called := "Your friend"
			for friend: Dictionary in session.friends.get("friends", []): if friend.id == event.friend: called = friend.name
			var why := "isn't playing right now" if event.why == "away" else "doesn't take whispers right now"
			session.chat.add_about(session.chat.who_is(event.friend, called), "{name} %s, so they didn't get that" % why, "error")
		"roll": session.chat.add_about(session.chat.who_is(event.id, event.name), "{name} rolled a %d" % event.side if event.of == "dice" else "{name} flipped a coin: " + session.side_of(event), event.of)
		"chat":
			if event.get("action"): session.chat.add_action(session.chat.who_is(event.id, event.name), event.text)
			elif not event.has("to"): session.chat.add(session.chat.who_is(event.id, event.name), "", "", event.text)
			elif event.id == session.you: session.chat.add(session.chat.yourself(), "whispers to " + session.players.get(event.to, { name = "someone" }).name, "whisper", event.text)
			else:
				session.chat.add(session.chat.who_is(event.id, event.name), "whispers to you", "whisper", event.text)
				session.update({ last_whisper = event.id })

# The player is there now, maybe again
func be_welcomed(event: Dictionary, arrived: float) -> void:
	if session.phase == "reconnecting": session.chat.add_line("", "Back online")
	session.was_you = session.you
	session.players = {}
	session.motions = {}
	session.numbered = {}
	session.arrivals = {}
	session.close_here = {}
	session.lit = {}
	session.tables = []
	session.clock = ServerClock.new()
	session.clock.sync(event.time, arrived)
	session.you = event.you
	for player: Dictionary in event.players: add_player(player)
	for fire: float in event.lit: session.lit[int(fire)] = true
	for at: int in event.tables.size(): set_table(at, event.tables[at])
	session.last_pose = Pose.from(session.players[session.you].pose).to_message() if session.players.has(session.you) else {}
	# Whoever doesn't look after the game anymore came like everyone else
	if session.ghost.hidden and not session.players.get(session.you, {}).get("role"): session.update({ ghost = { hidden = false, flying = false } })
	session.settle(event.about)
	# Before the phase, for whoever looks at all of it then
	for part: StringName in [&"you", &"players", &"lit", &"tables"]: session.changed.emit(part)
	session.update({
		camp = { about = event.about, mayChange = event.mayChange, time = event.campTime, weather = event.campWeather, season = event.campSeason },
		pings = {},
		bars = {},
		error = "",
	})
	session.update({ phase = "playing" })

func add_player(player: Dictionary) -> void:
	session.players[player.id] = player
	session.numbered[int(player.number)] = player.id
	if player.id != session.you: session.motions[player.id] = RemoteMotion.new(Pose.from(player.pose), player.id, player.look.species)

# Changes something about someone, for all who look at that
func change_player(one: Dictionary, change: Dictionary) -> void:
	if not one: return
	one.merge(change, true)
	session.changed.emit(&"players")

func set_table(at: int, state: Dictionary) -> void:
	while session.tables.size() <= at: session.tables.append({ state = {}, match = null })
	var table: Dictionary = session.tables[at]
	var before: Dictionary = table.state
	table.state = state
	if state.moves == null:
		table.match = null
		return
	# The same game goes on, unless something was missed
	var is_same_game: bool = table.match != null and before.game == state.game and before.first == state.first and table.match.moves.size() == state.moves.size()
	if not is_same_game: table.match = BoardMatch.new(state.game, state.moves)
