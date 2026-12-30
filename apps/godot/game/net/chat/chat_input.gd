class_name ChatInput
extends RefCounted
# What happens with what's typed into the chat, from ui/chat-field.tsx. The field itself only draws it: it keeps `text` and
# `cursor` here, shows `suggestions`, and hears from `written` when there's something else in it.

# There's something else in the field now, and where its cursor is
signal written(text: String, cursor: int)
# The player is done writing, so the keys belong to the game again
signal closed

const NOW := {
	clear = "It's clear",
	cloudy = "It's cloudy",
	rain = "It's raining",
	storm = "There's a thunderstorm",
	fog = "It's foggy",
	snow = "It's snowing",
	blizzard = "There's a blizzard",
}
const STAYS := ", and stays that way"
const NO_PARTY := "You aren't in a party. /party create starts one"
const ONLY_OWNERS := "Only owners can, at camps of their own"
const ONLY_OWNER := "Only the camp's owner can change that"
const ONLY_TEAM := "Only the camp's owner and its camp moderators can change that"
# The commands that are about someone at the camp
const WITH_NAME: Array[String] = ["whisper", "mute", "unmute", "block", "report", "camp-moderator", "goto", "bring", "moderate", "pat", "hug"]

var session: Session
var text := ""
var cursor := 0

func _init(its_session: Session) -> void: session = its_session

# Those the player has something to do with, see Commands
func circle() -> Dictionary:
	var elsewhere := []
	for friend: Dictionary in session.friends.get("friends", []): if friend.isOnline and not friend.player: elsewhere.append({ id = friend.id, name = friend.name, friend = friend.id })
	var wrote := (others() + elsewhere).filter(is_last)
	return {
		last = wrote[0] if wrote else {},
		friends = session.friends.get("friends", []),
		asking = session.friends.get("asking", []),
		blocked = session.friends.get("blocked", []),
		elsewhere = elsewhere,
		invites = session.party_invites,
		party = session.party_calls.others(),
		role = ("leader" if session.party_calls.is_leader() else "member") if session.party else "",
		isPublic = session.party.get("isPublic", false),
		staff = session.my_role(),
		owns = session.camp_rank() == CampTeam.OWNER,
		inMenu = session.is_in_menu(),
	}

func is_last(one: Dictionary) -> bool: return session.last_whisper != "" and session.last_whisper in [one.id, one.get("friend", "")]

# Everyone else at the camp. Whoever whispered last comes first, so an answer is quick.
func others() -> Array:
	var all := []
	for id: String in session.players: if id != session.you: all.append(session.friend_calls.whispered(id, session.players[id].name))
	return all.filter(is_last) + all.filter(func(one: Dictionary) -> bool: return not is_last(one))

# There's nobody around in the menu to talk to, so it has to be clear first who it's for
func needs_reader() -> bool: return session.is_in_menu() and not session.whisper_to and not session.to_party

# The player typed something, or only moved the cursor
func type(next: String, at := next.length()) -> void:
	text = next
	cursor = at

# Ways to finish what's in front of the cursor, see Commands.suggest
func suggestions() -> Array[Dictionary]:
	var typed := text.left(cursor)
	if needs_reader() and not typed.begins_with("/"): return Commands.suggest_readers(typed, circle())
	return Commands.suggest(typed, others(), circle())

# Whether Enter sends the line, rather than picking a suggestion. `is_first` is whether nothing else was picked by now.
func sends(suggestion: Dictionary, is_first: bool) -> bool:
	# A name that's already there is ready to be sent
	if suggestion.kind in ["mention", "person"] and suggestion.whole: return true
	# Nothing was picked yet, so it only asks
	if is_first and Commands.is_question(text): return true
	# Nor is there more to say
	return suggestion.kind == "command" and Commands.is_whole(suggestion.command, text)

# The field was opened: whoever wrote last is who an answer is for
func pick_reader() -> void:
	if not needs_reader(): return
	var wrote := ""
	for line in session.chat.lines: if line.tone in ["party", "whisper"]: wrote = line.tone
	var friend := {}
	var around := circle()
	for one: Dictionary in around.elsewhere: if not friend and is_last(one): friend = one
	var is_for_party: bool = around.party.size() > 0 and not (wrote == "whisper" and friend)
	session.update({ to_party = is_for_party, whisper_to = {} if is_for_party else friend })

func write(next: String, at := next.length()) -> void:
	type(next, at)
	written.emit(text, cursor)

func done() -> void:
	write("")
	closed.emit()

func tell(line: String) -> void: session.chat.add_line("", line)

# Whether the player can change the camp, or only its sky, which camp moderators can as well. Tells them if they can't.
func may_change(is_sky := false) -> bool:
	if session.camp.get("mayChange", false) or is_sky and session.camp_rank(): return true
	session.chat.fail((ONLY_TEAM if is_sky else ONLY_OWNER) if session.camp and session.camp.about.code else ONLY_OWNERS)
	return false

# Sends what was typed, or keeps it there if something is wrong with it
func submit() -> void:
	var asked := Commands.read(text, others(), circle())
	if asked.has("error"):
		session.chat.fail(asked.error)
		return
	match asked.get("name", ""):
		"":
			if session.to_party: write_to_party(text)
			else: say({}, text)
		"whisper": say(asked.to, asked.text)
		"partychat": write_to_party(asked.text)
		"help":
			show_help()
			write("")
		"time", "weather", "season": change(asked.name, asked.change)
		"rule": set_rule(asked.rule, asked.change)
		"seed": set_seed(asked.seed)
		"respawn":
			done()
			session.respawn()
		"mute", "unmute":
			done()
			session.voices.set_muted(asked.to.id, asked.to.name, asked.name == "mute")
		"party": set_party(asked)
		"friend", "block", "unblock": set_friend(asked)
		_: moderate(asked)

# To someone, whoever was picked, or everyone
func say(someone: Dictionary, message: String) -> void:
	var to := someone if someone else session.whisper_to
	if to and session.friend_calls.relation_to(to.id) == "blocked":
		session.chat.add_about(session.chat.who_is(to.id, to.name), "You blocked {name}. Unblock them first", "error")
		return
	if someone: session.update({ whisper_to = to, to_party = false })
	var is_here: bool = to and session.players.has(to.id)
	if to and not is_here and not to.get("friend"):
		session.chat.add_about(session.chat.who_is(to.id, to.name), "{name} isn't here anymore", "error")
		return
	if not to and session.is_in_menu():
		session.chat.fail("Pick who that is for first")
		return
	var cleaned := Texts.clean_text(message, Protocol.MAX_CHAT_LENGTH)
	write("")
	# Only a name so far, so the message comes next
	if someone and not cleaned: return
	if cleaned and not session.moderation.is_barred("chat"):
		if to and not is_here: session.say_to_friend(cleaned, to.friend)
		elif to: session.say(cleaned, to.id)
		elif not session.ghost.hidden: session.say(cleaned)
		else: session.chat.fail("Nobody sees you right now, so you can't write to everyone")
	closed.emit()

# Writes to the party, or has everything go there from now on if there's nothing to write yet
func write_to_party(message: String) -> void:
	if not session.party:
		session.chat.fail(NO_PARTY)
		return
	var cleaned := Texts.clean_text(message, Protocol.MAX_CHAT_LENGTH)
	write("")
	if not cleaned:
		session.update({ to_party = true, whisper_to = {} })
		return
	if not session.moderation.is_barred("chat"): session.say_to_party(cleaned)
	closed.emit()

func show_help() -> void:
	for command in Commands.commands_for(session.my_role(), session.is_in_menu(), session.camp_rank() == CampTeam.OWNER):
		var is_shorter: bool = command.short and command.short.length() < command.name.length()
		session.chat.add_line(Commands.usage_of(command), "%s. Short: /%s" % [command.about, command.short] if is_shorter else command.about)

# Tells the player what time, weather or season it is, or changes it for everyone
func change(what: String, to: Variant) -> void:
	if to:
		if may_change(true):
			match what:
				"time": session.change_time(to)
				"weather": session.change_weather(to)
				"season": session.change_season(to)
		done()
		return
	write("")
	if not session.camp: return
	var time: Dictionary = session.camp.time
	match what:
		"time": tell("It's %s%s" % [CampTime.clock_time(session.hour()), ", as in " + CampTime.place_of(time.zone) if time.zone else ("" if time.moves else STAYS)])
		"weather": tell(NOW[session.weather()] + ("" if session.camp.weather.picked == null else STAYS))
		"season": tell(SeasonWords.WORDS[session.season()].now + ("" if session.camp.season.moves else STAYS))

# Tells the player what the rules are, or changes one for everyone
func set_rule(rule: String, to: Dictionary) -> void:
	if to:
		if may_change(true): session.change_rule(to)
		done()
		return
	write("")
	if not session.camp: return
	var rules := session.rules()
	for one: String in ([rule] if rule else GameRules.RULE_NAMES): session.chat.add_line("%s %s" % [one, Commands.rule_text(rules[one])], Commands.RULES[one].about)

# Tells the player which island this is, or takes everyone to another one
func set_seed(wanted: Variant) -> void:
	write("")
	if not session.camp: return
	var about: Dictionary = session.camp.about
	if wanted == null:
		tell("The seed of this island is %s, and its size is %s" % [Texts.of_number(about.seed), about.island])
		return
	# Everyone's stays where it is, also on a server without accounts, where anyone can change the rest
	if not about.code: session.chat.fail(ONLY_OWNERS)
	elif may_change(): session.change_details(Camps.with_change(about, { seed = wanted }))
	closed.emit()

# Friends, and those who shouldn't be
func set_friend(asked: Dictionary) -> void:
	if not asked.has("to"):
		write("")
		show_friends()
		return
	done()
	var to: Dictionary = asked.to
	var calls := session.friend_calls
	var who := session.chat.who_is(to.id, to.name)
	if asked.name == "block": calls.block_player(to.id, to.name)
	elif asked.name == "unblock": calls.tell_after(calls.unblock.bind(to.id), who, "You unblocked {name}")
	else:
		match asked.action:
			"add": calls.ask(to.id, to.name)
			"accept": calls.tell_after(calls.accept.bind(to.id), who, "You and {name} are friends now")
			"decline": calls.tell_after(calls.drop.bind(to.id), who, "You said no to {name}")
			"remove": calls.tell_after(calls.drop.bind(to.id), who, "You removed {name}")

func show_friends() -> void:
	if not session.friend_calls.has_account(): return
	var made: Array = session.friends.get("friends", [])
	var asking: Array = session.friends.get("asking", [])
	if not made and not asking: tell("No friends here yet. /friend add @name asks someone")
	for one: Dictionary in asking: session.chat.add_about(session.chat.who_is(one.id, one.name), "{name} wants to be friends: /friend accept " + one.name)
	for one: Dictionary in made: session.chat.add_about(session.chat.who_is(one.id, one.name), "{name}: " + FriendCalls.status_of(one))

func show_party() -> void:
	if not session.party_calls.has_parties(): return
	for one: Dictionary in session.party_invites: session.chat.add_about(session.chat.who_is(one.id, one.name), "{name} invites you to their party: /party join " + one.name)
	if not session.party and not session.party_invites: tell(NO_PARTY)
	for one: Dictionary in session.party.get("members", []):
		var where := "You" if one.id == session.party.you else PartyCalls.where_is(one)
		session.chat.add_about(session.chat.who_is(one.id, one.name), "{name}: %s%s" % [where, ", leads the party" if one.id == session.party.leader else ""])

func set_party(asked: Dictionary) -> void:
	if asked.action == "list":
		write("")
		show_party()
		return
	done()
	var calls := session.party_calls
	if not calls.has_parties(): return
	var is_alone: bool = not asked.has("to")
	if is_alone and asked.action != "create" and not session.party:
		session.chat.fail(NO_PARTY)
		return
	if is_alone and not asked.action in ["create", "leave", "go"] and not calls.is_leader():
		session.chat.fail("Only the leader of the party can do that")
		return
	match asked.action:
		"create": calls.create()
		"leave": calls.leave()
		"public": calls.set_public(true)
		"private": calls.set_public(false)
		"go": calls.go_to_leader()
		"warp": calls.call_all()
		"disband": calls.end()
		"invite": calls.invite(asked.to.id, asked.to.name)
		"join": calls.join_party_of(asked.to.id, asked.to.name)
		"decline": calls.decline(asked.to.id)
		"promote": calls.promote(asked.to.id)
		"kick": calls.remove(asked.to.id)

# What only those who look after the game do, and reporting someone to them
func moderate(asked: Dictionary) -> void:
	done()
	match asked.name:
		"fly": session.flying_wanted.emit(not session.ghost.flying)
		"vanish": session.set_hidden(not session.ghost.hidden)
		"announce": session.announce(asked.text)
		"goto": session.go_to(asked.to.id)
		"bring": session.bring(asked.to.id)
		"report": session.update({ asking = { about = "report", id = asked.to.id, name = asked.to.name } })
		"camp-moderator":
			var is_helping := session.camp_rank(asked.to.id) == CampTeam.CAMP_MODERATOR
			session.update({ asking = { about = "drop-camp-moderator" if is_helping else "camp-moderator", id = asked.to.id, name = asked.to.name } })
		"moderate": session.update({ asking = { about = "measure", target = { player = asked.to.id }, name = asked.to.name, measure = "warn" } })

# Takes one of the suggestions
func complete(picked: Dictionary) -> void:
	var rest := text.substr(cursor)
	match picked.kind:
		"whisper":
			session.update({ whisper_to = picked.someone, to_party = false })
			write(rest.strip_edges(true, false), 0)
		"to-party":
			session.update({ whisper_to = {}, to_party = true })
			write("")
		"mention":
			var before := "%s@%s " % [text.left(picked.from), picked.someone.name]
			write(before + rest.strip_edges(true, false), before.length())
		"friend":
			if picked.word == "list": set_friend({ name = "friend", action = "list" })
			else: write("/friend %s @" % picked.word)
		"party":
			var asked := Commands.read("/party " + picked.word, [], circle())
			if asked.has("action"): set_party(asked)
			else: write("/party %s @" % picked.word)
		# Only written, as it's worth another look
		"person": write("%s@%s" % [picked.command, picked.someone.name])
		"time": change("time", Commands.times[picked.word].change)
		"zone": change("time", { zone = picked.zone })
		"weather", "season": change(picked.kind, picked.word)
		"rule": write("/gamerules %s " % picked.rule)
		"value": set_rule(picked.rule, Commands.read("/gamerules %s %s" % [picked.rule, picked.value], []).change)
		"command":
			if picked.command.name == "help":
				show_help()
				write("")
			else: write("/%s %s" % [picked.command.name, "@" if picked.command.name in WITH_NAME else ""])
