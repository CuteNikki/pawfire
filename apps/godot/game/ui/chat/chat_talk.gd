class_name ChatTalk
# What happens with what is typed into the chat: messages, whispers and commands, see Commands. Nothing of it is about how the
# chat looks.

const NOW := {
	clear = "It's clear", cloudy = "It's cloudy", rain = "It's raining", storm = "There's a thunderstorm", fog = "It's foggy",
	snow = "It's snowing", blizzard = "There's a blizzard",
}
const STAYS := ", and stays that way"
const NO_PARTY := "You aren't in a party. /party create starts one"
const ONLY_LEADER := "Only the leader of the party can do that"
const BLOCKED := "You blocked {name}. Unblock them first"
const BLOCKING := "You're blocking someone right now. Send it again in a moment"
const OTHER_PARTY := "You're in another party now. Send it again if they should read this"
const SIGNED_OUT := "You're signed out now. Send it again if everyone should read this"
const UNSEEN := "Nobody sees you right now, so you can't write to everyone"
# Several lines that the player asked for, to read in the open chat: its `tone`
const LIST := "list"
const FAILED := "That didn't work. Try again in a moment."
const UNHEARD := "You aren't connected right now. Send it again in a moment"
# The commands that do nothing without a connection. All others work anyway, are told once it's back, or say themselves if they failed.
const CONNECTED: Array[String] = ["me", "roll", "flip", "announce", "respawn", "snowball", "cook", "pat", "hug", "fly", "vanish", "goto", "bring"]

# Whether whoever is picked changes only in what they go by, and stays the same one
static var is_keeping_up := false

# Whom the player picked for the line they write, see Commands
static var meant := {}
# And everyone who was there to pick from meanwhile
static var seen := []

# Whom the line answers: whoever whispered last when it was begun, or nobody if it's empty. Null for all other lines.
static var answers: Variant = null

# Who whispered to the player last, wherever the two of them have gone since
static var wrote := {}

# The party they were in when the line was begun, or "". Null while there is none.
static var begun_in: Variant = null

# How long nobody can send a line again after a question whether it should really go there, in ms. Whoever pressed Enter twice hasn't
# read that yet.
const READING := 1000
static var _asked_at := -READING

# Whether the line is only something to say, also if it begins with a slash. That's so after a command such as /w has said whom it's for,
# until it's sent or for someone else: everyone would hear of "/me loves you" otherwise.
static var is_message := false:
	set(on):
		is_message = on
		_said_to = { to = UiState.the.whisper_to, is_party = UiState.the.to_party }
		_taken = ""
	get:
		return is_message and _said_to.is_party == UiState.the.to_party and (_said_to.to == UiState.the.whisper_to or Commands.same_person(_said_to.to, UiState.the.whisper_to))
# Whom it was for then
static var _said_to := {}
# What was in front of it then. The page of a phone can still have that when it tells about the next letter.
static var _taken := ""

# Whether the account ended while the player wrote, or had someone picked. They may still be writing on, for whoever that was.
static var is_cut_off := false

# The player has written that much. Whoever whispers from then on isn't meant, nor is a party that they join.
static func follow(line: String) -> void:
	if not line:
		# After /pc, it's still for the party that they were in then
		if not is_message: begun_in = null
		_asked_at = -READING
	elif begun_in == null: begun_in = UiState.the.party.get("id", "")
	if is_message or not Commands.is_reply(line): answers = null
	elif answers == null: answers = circle().last

# What a line asks for, see Commands.read
static func read(line: String) -> Dictionary: return {} if is_message else Commands.read(line, others(), circle())

static func is_command(line: String) -> bool: return line.begins_with("/") and not is_message

# Whether they were asked just now, so nothing is sent yet
static func is_asking() -> bool: return Time.get_ticks_msec() - _asked_at < READING

static func tell(text: String, tone := "") -> void: Ui.game.add_line("", text, tone)

# --- Who there is to write to

# Those the player has something to do with, wherever they are, see Commands
static func circle() -> Dictionary:
	var state := UiState.the
	var friends := state.friends
	var elsewhere := []
	for one: Dictionary in friends.get("friends", []): if not one.player and one.isOnline: elsewhere.append({ id = one.id, name = one.name, friend = one.id })
	var wrote := (others() + elsewhere).filter(_is_last)
	return Commands.NOBODY.merged({
		meant = meant, seen = seen,
		last = answers if answers != null else wrote[0] if wrote else {},
		friends = friends.get("friends", []), asking = friends.get("asking", []), blocked = friends.get("blocked", []), elsewhere = elsewhere,
		invites = state.party_invites, party = state.party_others(), isPublic = state.party.get("isPublic", false), staff = state.my_role(), owns = state.camp_rank() == CampTeam.OWNER, inMenu = state.is_in_menu(),
		role = "" if not state.party else "leader" if state.party.leader == state.party.you else "member",
	}, true)

# Someone at the camp to whisper to, who gets it anywhere if they are a friend. Everyone has another id at the next camp, but not as
# a friend, nor as a member of the party.
static func whispered(id: String, name: String) -> Dictionary:
	var found := { id = id, name = name }
	for one: Dictionary in UiState.the.friends.get("friends", []): if one.player == id: found.friend = one.id
	for one: Dictionary in UiState.the.party_others(): if one.get("player") == id: found.member = one.id
	return found

# The same one as they are known by now, if that's certain. Their name says nothing, as others may have it too.
static func found_again(one: Dictionary) -> Dictionary:
	var state := UiState.the
	if not one: return one
	if state.players.has(one.id): return whispered(one.id, state.players[one.id].name)
	for known: Dictionary in state.friends.get("friends", []) + state.party_others():
		if known.id in [one.get("friend"), one.get("member")] and state.players.has(known.get("player")): return whispered(known.player, state.players[known.player].name)
	return one

# Something is known about others that wasn't before, so whoever the player writes to stays that, also after going to another camp
static func keep_up(what: StringName) -> void:
	var state := UiState.the
	match what:
		# Those the account had to do with aren't known to whoever plays next
		&"account": wrote = {}
		&"last_whisper": if state.last_whisper: wrote = found_again({ id = state.last_whisper, name = "", friend = state.last_whisper })
		&"players", &"friends", &"party":
			wrote = found_again(wrote)
			if answers: answers = found_again(answers)
			is_keeping_up = true
			state.change({ &"whisper_to": found_again(state.whisper_to) })
			is_keeping_up = false

static func _is_last(one: Dictionary) -> bool: return Commands.same_person(one, wrote)

# Whoever whispered last comes first, so an answer is quick
static func others() -> Array:
	var state := UiState.the
	var first := []
	var rest := []
	for id: String in state.players:
		if id == state.you: continue
		var one := whispered(id, state.players[id].name)
		(first if _is_last(one) else rest).append(one)
	return first + rest

# The same in the order that fits what's typed: a hug is for someone close by, and nobody has to be blocked twice
static func others_for(typed: String) -> Array:
	var all := others()
	match Commands.action_in(typed):
		"pat", "hug":
			var there := Ui.game.whereabouts()
			if not there: return all
			var far := {}
			for one: Dictionary in all: far[one.id] = Exact.hypot(there.others[one.id].x - there.you.x, there.others[one.id].z - there.you.z) if there.others.has(one.id) else INF
			all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return far[a.id] < far[b.id])
		"block":
			var is_blocked := func(one: Dictionary) -> bool: return Ui.game.relation_to(one.id) == "blocked"
			return all.filter(func(one: Dictionary) -> bool: return not is_blocked.call(one)) + all.filter(is_blocked)
	return all

# There's nobody around in the menu to talk to, so it has to be clear first who it's for
static func needs_reader() -> bool: return UiState.the.is_in_menu() and not UiState.the.whisper_to and not UiState.the.to_party

# Whether whoever is picked reads it wherever they and the player are
static func is_for_anywhere() -> bool: return UiState.the.whisper_to.get("friend") != null or UiState.the.to_party and not UiState.the.party.is_empty()

# Whoever wrote last is who an answer is for, unless there's a message already, which is only for whom it was written to
static func pick_reader(has_message := false) -> void:
	var state := UiState.the
	# Nobody from the camp that the player left is there to write to, nor is a party that ended
	var is_gone: bool = state.is_in_menu() and (not state.whisper_to.get("friend") if state.whisper_to else state.to_party and not state.party)
	if is_gone and not has_message: write_to_everyone()
	if not needs_reader(): return
	var known := circle()
	var tone := ""
	for line: Dictionary in state.chat: if line.tone in ["party", "whisper"]: tone = line.tone
	var friend := {}
	for one: Dictionary in known.elsewhere: if not friend and _is_last(one): friend = one
	var is_for_party: bool = known.party and not (tone == "whisper" and friend)
	state.change({ &"to_party": is_for_party, &"whisper_to": {} if is_for_party else friend })

static func write_to_everyone() -> void: UiState.the.change({ &"whisper_to": {}, &"to_party": false })

# --- Commands

static func show_help() -> void:
	for command in Commands.commands_for(UiState.the.my_role(), UiState.the.is_in_menu(), UiState.the.camp_rank() == CampTeam.OWNER):
		Ui.game.add_line(Commands.usage_of(command), Commands.help_of(command), LIST)

static func _show_friends() -> void:
	if not Ui.game.has_account(): return
	var known := UiState.the.friends
	if not known.get("friends") and not known.get("asking"): tell("No friends here yet. /friend add @name asks someone")
	for one: Dictionary in known.get("asking", []): Ui.game.add_about(one.id, one.name, "{name} wants to be friends: /friend accept " + one.name, LIST)
	for one: Dictionary in known.get("friends", []): Ui.game.add_about(one.id, one.name, "{name}: " + Status.of_friend(one), LIST)

static func _show_party() -> void:
	if not Ui.game.has_parties(): return
	var state := UiState.the
	for one: Dictionary in state.party_invites: Ui.game.add_about(one.id, one.name, "{name} invites you to their party: /party join " + one.name, LIST)
	if not state.party and not state.party_invites: tell(NO_PARTY)
	for one: Dictionary in state.party.get("members", []):
		Ui.game.add_about(one.id, one.name, "{name}: %s%s" % ["You" if one.id == state.party.you else Status.of_member(one), ", leads the party" if one.id == state.party.leader else ""], LIST)

# Whether the player can change the camp, or only its sky, which camp moderators can as well. Tells them if they can't.
static func _may_change(is_sky := false) -> bool:
	if UiState.the.camp.get("mayChange", false) or is_sky and UiState.the.camp_rank(): return true
	tell((ChatInput.ONLY_TEAM if is_sky else ChatInput.ONLY_OWNER) if UiState.the.about().get("code") else "Only owners can, at camps of their own", "error")
	return false

static func _ask_sky(change: Dictionary) -> void: if _may_change(true): Ui.game.change_sky(change)

# What time it is, or another one for everyone. Weather, seasons and rules are the same.
static func set_time(change: Dictionary) -> void:
	if change:
		_ask_sky({ type = "time" }.merged(change))
		return
	var time: Dictionary = UiState.the.camp.get("sky", {}).get("time", {})
	if time: tell("It's " + CampTime.clock_time(CampTime.hour_at(time, Ui.game.now())) + (", as in " + CampTime.place_of(time.zone) if time.zone else "" if time.moves else STAYS))

static func set_weather(change: String) -> void:
	if change:
		_ask_sky({ type = "weather", change = change })
		return
	var sky: Dictionary = UiState.the.camp.get("sky", {})
	if sky: tell(NOW[Weather.weather_at(sky.weather, sky.season.season, Ui.game.now())] + (STAYS if sky.weather.picked else ""))

static func set_season(change: String) -> void:
	if change:
		_ask_sky({ type = "season", change = change })
		return
	var season: Dictionary = UiState.the.camp.get("sky", {}).get("season", {})
	if season: tell(SeasonWords.WORDS[season.season].now + ("" if season.moves else STAYS))

static func set_rule(rule: String, change: Dictionary) -> void:
	if change:
		_ask_sky({ type = "rule" }.merged(change))
		return
	var sky: Dictionary = UiState.the.camp.get("sky", {})
	if not sky: return
	var rules := GameRules.rules_of(sky.time, sky.weather, sky.season)
	for one: String in [rule] if rule else GameRules.RULE_NAMES: Ui.game.add_line("%s %s" % [one, Commands.rule_text(rules[one])], Commands.RULES[one].about, LIST)

static func _set_seed(wanted: Variant) -> void:
	var about := UiState.the.about()
	if not about: return
	if wanted == null: tell("The seed of this island is %d, and its size is %s" % [about.seed, about.island])
	# Everyone's stays where it is, also on a server without accounts, where anyone can change the rest
	elif not about.code: tell("Only owners can, at camps of their own", "error")
	elif _may_change(): Ui.game.change_details(Camps.with_change(about, { seed = wanted }))

# Says which camp this is, or goes to the one with that code
static func _set_camp(code: String) -> void:
	var state := UiState.the
	var about := state.about()
	if not code: tell("This is %s, and its code is %s" % [about.name, about.code] if about.code else "This is %s, which has no code" % about.name)
	elif code == about.get("code"): tell("You're at this camp already")
	else:
		Ui.root.menu.join({ code = code, name = "" })
		# The menu says itself what went wrong
		if state.is_in_menu(): return
		while state.is_moving: await state.changed
		# What went wrong comes right after
		await (Engine.get_main_loop() as SceneTree).process_frame
		if state.error: tell(state.error, "error")

static func _copy_invite() -> void:
	var code: Variant = UiState.the.about().get("code")
	if not code:
		tell("This camp has no code, so there's nothing to invite with", "error")
		return
	DisplayServer.clipboard_set(Ui.game.invite_to(code))
	tell("Copied the link to this camp. Its code is " + code)

static func _set_volume(to: Dictionary, percent: Variant) -> void:
	if percent != null: Ui.game.set_volume(to.id, percent)
	Ui.game.add_about(to.id, to.name, "You hear {name} at %d%%" % Ui.game.volume_of(to.id))

# Does something about someone, and says how it went
static func _about(one: Dictionary, does: Callable, done: String) -> void:
	if await does.call(one.id): Ui.game.add_about(one.id, one.name, done)
	else: tell(FAILED, "error")

static func set_friend(action: String, to := {}) -> void:
	match action:
		"list": _show_friends()
		"add": Ui.game.ask_player(to.id, to.name)
		"accept": _about(to, Ui.game.accept_friend, "You and {name} are friends now")
		"decline": _about(to, Ui.game.drop_friend, "You said no to {name}")
		"remove": _about(to, Ui.game.drop_friend, "You removed {name}")

static func set_party(action: String, to := {}) -> void:
	if action == "list":
		_show_party()
		return
	if not Ui.game.has_parties(): return
	var party := UiState.the.party
	if action in ["promote", "kick"] and party.leader != party.you:
		tell(ONLY_LEADER, "error")
		return
	match action:
		"invite": Ui.game.invite_to_party(to.id, to.name)
		"join": Ui.game.join_party_of(to.id, to.name)
		"decline": Ui.game.decline_party(to.id)
		"promote": Ui.game.promote_member(to.id)
		"kick": Ui.game.remove_member(to.id)
		"create": Ui.game.create_party()
		_:
			if not party: tell(NO_PARTY, "error")
			elif action == "leave": Ui.game.leave_party()
			elif action == "go": Ui.game.go_to_leader()
			elif party.leader != party.you: tell(ONLY_LEADER, "error")
			else:
				match action:
					"public": Ui.game.set_party_public(true)
					"private": Ui.game.set_party_public(false)
					"warp": Ui.game.call_party()
					"disband": Ui.game.end_party()

# --- Lines from before, see SentLines

# A line with whom it's for: who or what is picked, and what counted for it since it was begun
static func with_readers(line: String) -> Dictionary:
	return { text = line, to = UiState.the.whisper_to, is_party = UiState.the.to_party, begun_in = begun_in, answers = answers, meant = meant, seen = seen, is_message = is_message }

# The same for one that's sent now, to send it again later. Whoever a command such as /w writes to is picked then as well, and `said` is
# the message without the command. Other commands have no `to`: they aren't for whoever is picked. Nothing for a message of which nobody
# has said yet whom it's for.
static func sent(line: String) -> Dictionary:
	var kept := with_readers(line)
	var asked := read(line)
	if asked.has("to"): kept.meant = asked.to
	match asked.get("name", "" if asked.is_empty() else "error"):
		"": return {} if needs_reader() else kept
		"whisper": return kept.merged({ to = asked.to, is_party = false, said = asked.text }, true)
		"partychat": return kept.merged({ to = {}, is_party = true, said = asked.text }, true)
	kept.erase("to")
	return kept

# Whether a line from before can still go to whom it was for
static func can_go_again(line: Dictionary) -> bool:
	var state := UiState.the
	if not line.has("to"): return true
	if line.is_party: return state.party and line.begun_in == state.party.id
	return is_there(line.to) if line.to else not state.is_in_menu()

# Whether someone can be written to right now
static func is_there(one: Dictionary) -> bool:
	if "blocked" in [Ui.game.relation_to(one.id), Ui.game.relation_to(one.get("friend", ""))]: return false
	return UiState.the.players.has(one.id) or UiState.the.friends.get("friends", []).any(func(known: Dictionary) -> bool: return known.id == one.get("friend") and known.isOnline)

# How few read what's written to whoever is picked: everyone, the party, or only one
static func secrecy_of(to: Dictionary, is_party: bool) -> int: return 2 if to else 1 if is_party else 0

# --- Sending

# Whoever a line such as "/w @name hello" is for is picked as soon as that's clear, and only the message stays: { text, at: where the
# cursor goes }, or nothing. Nobody is picked who can't be written to, as the line says why once it's sent.
static func take_reader(line: String, at: int) -> Dictionary:
	if _taken and line.begins_with(_taken): return { text = line.substr(_taken.length()), at = maxi(at - _taken.length(), 0) }
	if not is_command(line): return {}
	var from := Commands.message_from(line, at, others(), circle())
	if from < 0: return {}
	var asked := Commands.read(line, others(), circle())
	var is_party: bool = asked.name == "partychat"
	if not (UiState.the.party if is_party else is_there(asked.to)): return {}
	# Before the text is another one, so that it's for nobody else at any time
	UiState.the.change({ &"whisper_to": {} if is_party else asked.to, &"to_party": is_party })
	is_message = true
	if is_party: begun_in = UiState.the.party.get("id", "")
	_taken = line.left(from)
	return { text = line.substr(from), at = maxi(at - from, 0) }

# Whether others see that the player writes `text`: { on, to: the id of the only one who does, or "" }. Not for commands, nor for
# friends elsewhere and the party, whom it isn't above their heads for.
static func who_sees(text: String) -> Dictionary:
	var state := UiState.the
	var to: String = state.whisper_to.get("id", "")
	var is_on: bool = text.strip_edges() and not is_command(text) and not state.is_in_menu() and not state.to_party and not state.bars.get("chat") and (not to or state.players.has(to) and Ui.game.relation_to(to) != "blocked")
	return { on = is_on, to = to if is_on else "" }

# Whether nobody would hear of what was typed, see Commands.read
static func _is_lost(asked: Dictionary, line: String) -> bool:
	if Ui.game.is_heard(): return false
	var command: String = asked.get("name", "")
	# Without a message, it's only about whom the next one is for
	if command in ["", "whisper", "partychat"]: return asked.get("text", line).strip_edges() != ""
	return command in CONNECTED or asked.get("change") or asked.get("seed") != null

# What comes of a typed line: { text: what stays in the field, closes: whether the chat is done }
static func send(line: String) -> Dictionary:
	var next := _send(line)
	if next.closes: is_message = false
	return next

static func _send(line: String) -> Dictionary:
	if is_asking(): return { text = line, closes = false }
	var asked := read(line)
	if asked.has("error"):
		tell(asked.error, "error")
		return { text = line, closes = false }
	if _is_lost(asked, line):
		tell(UNHEARD, "error")
		return { text = line, closes = false }
	var stays := { text = "", closes = false }
	var done := { text = "", closes = true }
	match asked.get("name", ""):
		"help": show_help()
		"time":
			set_time(asked.change)
			return done if asked.change else stays
		"weather":
			set_weather(asked.change)
			return done if asked.change else stays
		"season":
			set_season(asked.change)
			return done if asked.change else stays
		"rule":
			set_rule(asked.rule, asked.change)
			return done if asked.change else stays
		"seed":
			_set_seed(asked.seed)
			return stays if asked.seed == null else done
		"friend":
			set_friend(asked.action, asked.get("to", {}))
			return stays if asked.action == "list" else done
		"party":
			set_party(asked.action, asked.get("to", {}))
			return stays if asked.action == "list" else done
		"camp":
			_set_camp(asked.code)
			return done if asked.code else stays
		"volume":
			_set_volume(asked.to, asked.percent)
			return stays if asked.percent == null else done
		"partychat": return _to_party(asked.text, line)
		"": return _to_party(line, line) if UiState.the.to_party else _write(line, line, UiState.the.whisper_to, false)
		"whisper": return _write(asked.text, line, asked.to, true)
		_:
			_do(asked)
			return done
	return stays

# Those that are done right away
static func _do(asked: Dictionary) -> void:
	var state := UiState.the
	match asked.name:
		"respawn": Ui.game.respawn()
		"mute", "unmute": Ui.game.set_muted(asked.to.id, asked.to.name, asked.name == "mute")
		"block": Ui.game.block_player(asked.to.id, asked.to.name)
		"unblock": _about(asked.to, Ui.game.unblock, "You unblocked {name}")
		"fly": Ui.game.set_flying(not state.ghost.flying)
		"vanish": Ui.game.set_hidden(not state.ghost.hidden)
		"announce": Ui.game.announce(asked.text)
		"goto": Ui.game.go_to(asked.to.id)
		"emote": Ui.game.emote(asked.emote, asked.move)
		"light": Ui.game.set_light(not state.light)
		"floatie": Ui.game.toggle_floatie()
		"snowball": Ui.game.snowball()
		"cook": Ui.game.cook(asked.food)
		"invite": _copy_invite()
		"afk": Ui.game.set_away(not state.players.get(state.you, {}).get("afk", false))
		"me":
			if Ui.game.is_barred("chat"): return
			if state.ghost.hidden: tell(UNSEEN, "error")
			else: Ui.game.say_action(Texts.clean_text(asked.text, Protocol.MAX_CHAT_LENGTH))
		"roll", "flip":
			if state.ghost.hidden: tell(UNSEEN, "error")
			else: Ui.game.roll("dice" if asked.name == "roll" else "coin")
		# These need the chat out of their way first
		"map": Ui.root.menu.open_map.call_deferred()
		"players": Ui.root.hud.show_players.call_deferred()
		"photo": state.change.call_deferred({ &"is_photo": true })
		"pat", "hug":
			if Ui.game.relation_to(asked.to.id) == "blocked": Ui.game.add_about(asked.to.id, asked.to.name, BLOCKED, "error")
			else: Ui.game.touch_someone(asked.name, asked.to.id)
		"bring": Ui.game.bring(asked.to.id)
		"report": state.change({ &"asking": { about = "report", id = asked.to.id, name = asked.to.name } })
		"camp-moderator":
			var is_helping := state.camp_rank(asked.to.id) == CampTeam.CAMP_MODERATOR
			state.change({ &"asking": { about = "drop-camp-moderator" if is_helping else "camp-moderator", id = asked.to.id, name = asked.to.name } })
		"moderate": state.change({ &"asking": { about = "measure", target = { player = asked.to.id }, measure = "warn", name = asked.to.name } })

# Others would read the line than those it was begun for, so it stays until the player sends it once more
static func _ask_first(question: String, line: String) -> Dictionary:
	_asked_at = Time.get_ticks_msec()
	tell(question, "error")
	return { text = line, closes = false }

# Writes to the party, or has everything go there from now on if there's nothing to write yet
static func _to_party(typed: String, line: String) -> Dictionary:
	if not UiState.the.party:
		tell(NO_PARTY, "error")
		return { text = line, closes = false }
	var message := Texts.clean_text(typed, Protocol.MAX_CHAT_LENGTH)
	if not message:
		UiState.the.change({ &"to_party": true, &"whisper_to": {} })
		is_message = is_message or line != typed
		if is_message: begun_in = UiState.the.party.get("id", "")
		return { text = "", closes = false }
	if Ui.game.is_blocking():
		tell(BLOCKING, "error")
		return { text = line, closes = false }
	if begun_in != null and begun_in != UiState.the.party.id:
		begun_in = UiState.the.party.id
		return _ask_first(OTHER_PARTY, line)
	if not Ui.game.is_barred("chat"): Ui.game.say_to_party(message)
	return { text = "", closes = true }

static func _write(typed: String, line: String, to: Dictionary, is_asked: bool) -> Dictionary:
	var state := UiState.the
	var keep := { text = line, closes = false }
	if to and "blocked" in [Ui.game.relation_to(to.id), Ui.game.relation_to(to.get("friend", ""))]:
		Ui.game.add_about(to.id, to.name, BLOCKED, "error")
		return keep
	if is_asked: state.change({ &"whisper_to": to, &"to_party": false })
	if to and not state.players.has(to.id) and not to.get("friend"):
		Ui.game.add_about(to.id, to.name, "{name} isn't here anymore", "error")
		return keep
	if not to and state.is_in_menu():
		tell("Pick who that is for first", "error")
		return keep
	var message := Texts.clean_text(typed, Protocol.MAX_CHAT_LENGTH)
	# Only a name so far, so the message comes next
	if is_asked and not message:
		is_message = true
		return { text = "", closes = false }
	if message and is_cut_off:
		is_cut_off = false
		if not to: return _ask_first(SIGNED_OUT, line)
	if message and not Ui.game.is_barred("chat"):
		if to and to.get("friend") and not state.players.has(to.id): Ui.game.say_to_friend(message, to.friend)
		elif to: Ui.game.whisper(message, to.id)
		elif not state.ghost.hidden: Ui.game.say(message)
		else: tell(UNSEEN, "error")
	return { text = "", closes = true }

# --- Suggestions

# What a line up to the cursor could become, see Commands.suggest
static func suggest(typed: String) -> Array[Dictionary]:
	if is_message: return Commands.mentions(typed, others())
	return Commands.suggest_readers(typed, circle()) if needs_reader() and not typed.begins_with("/") else Commands.suggest(typed, others_for(typed), circle())

# The whole line that one of them stands for if picking it does what it says, or "". Those that only write something don't count.
static func line_of(picked: Dictionary) -> String:
	match picked.kind:
		"time", "weather", "season", "friend", "party", "dance": return "/%s %s" % [picked.kind, picked.word]
		"emote": return "/" + picked.word
		"food": return "/cook " + picked.word
		"zone": return "/time " + picked.place
		"value": return "/gamerules %s %s" % [picked.rule, picked.value]
		"command": return "/" + picked.command.name
	return ""

# Finishes the typed text with one of them: { text, at: where the cursor goes, closes }
static func complete(picked: Dictionary, typed: String, rest: String) -> Dictionary:
	var write := func(text: String, at := -1, closes := false) -> Dictionary: return { text = text, at = text.length() if at < 0 else at, closes = closes }
	if picked.kind in ["time", "zone", "weather", "season", "value", "food"] and not Ui.game.is_heard():
		tell(UNHEARD, "error")
		return write.call(typed + rest, typed.length())
	match picked.kind:
		"whisper":
			UiState.the.change({ &"whisper_to": picked.someone, &"to_party": false })
			is_message = typed.begins_with("/")
			return write.call(rest.lstrip(" "), 0)
		"to-party":
			UiState.the.change({ &"whisper_to": {}, &"to_party": true })
			return write.call("")
		"mention":
			var before := "%s@%s " % [typed.left(picked.from), picked.someone.name]
			return write.call(before + rest.lstrip(" "), before.length())
		"friend":
			if picked.word != "list": return write.call("/friend %s @" % picked.word)
			_show_friends()
			return write.call("")
		"party":
			var asked := Commands.read("/party " + picked.word, [], circle())
			if asked.has("error"): return write.call("/party %s @" % picked.word)
			set_party(asked.action, asked.get("to", {}))
			return write.call("", 0, asked.action != "list")
		# Only written, as it's worth another look
		"person": return write.call("%s@%s%s" % [picked.command, picked.someone.name, " " if picked.command.to_lower().begins_with("/volume") else ""])
		"time": set_time(Commands.times[picked.word].change)
		"zone": set_time({ zone = picked.zone })
		"emote": Ui.game.emote(picked.word)
		"dance": Ui.game.emote("dance", picked.word)
		"food": Ui.game.cook(picked.word)
		"weather": set_weather(picked.word)
		"season": set_season(picked.word)
		"rule": return write.call("/gamerules %s " % picked.rule)
		"value":
			var asked := Commands.read("/gamerules %s %s" % [picked.rule, picked.value], [], circle())
			if asked.has("change"): set_rule(asked.rule, asked.change)
		"command":
			if picked.command.name != "help": return write.call("/%s %s" % [picked.command.name, "@" if Commands.begins_with_name(picked.command) else ""])
			show_help()
			return write.call("")
	return write.call("", 0, true)
