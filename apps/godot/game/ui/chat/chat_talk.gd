class_name ChatTalk
# What happens with what is typed into the chat: messages, whispers and commands, see Commands. Nothing of it is about how the
# chat looks.

const BLOCKED := "You blocked {name}. Unblock them first"
const BLOCKING := "You're blocking someone right now. Send it again in a moment"
const OTHER_PARTY := "You're in another party now. Send it again if they should read this"
const SIGNED_OUT := "You're signed out now. Send it again if everyone should read this"
const UNSEEN := "Nobody sees you right now, so you can't write to everyone"
# Several lines that the player asked for, to read in the open chat: its `tone`
const LIST := "list"
const FAILED := "That didn't work. Try again in a moment."
const UNHEARD := "You aren't connected right now. Send it again in a moment"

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
		return is_message and _said_to.is_party == UiState.the.to_party and (_said_to.to == UiState.the.whisper_to or Circle.same_person(_said_to.to, UiState.the.whisper_to))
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
	if is_message or not _is_answer(line): answers = null
	elif answers == null: answers = circle().last

# Whether a line answers whoever whispered last, whoever that will be once it's sent
static func _is_answer(line: String) -> bool:
	var command := Commands.in_line(line, Circle.NOBODY)
	return command != null and command.options and command.options[0] is LastOption

# What a line asks for, see Commands.read
static func read(line: String) -> Dictionary: return {} if is_message else Commands.read(line, circle())

static func is_command(line: String) -> bool: return line.begins_with("/") and not is_message

# Whether they were asked just now, so nothing is sent yet
static func is_asking() -> bool: return Time.get_ticks_msec() - _asked_at < READING

static func tell(text: String, tone := "") -> void: Ui.game.add_line("", text, tone)

# --- Who there is to write to

# Those the player has something to do with, wherever they are, see Circle
static func circle() -> Dictionary:
	var state := UiState.the
	var friends := state.friends
	var elsewhere := []
	for one: Dictionary in friends.get("friends", []): if not one.player and one.isOnline: elsewhere.append({ id = one.id, name = one.name, friend = one.id })
	var wrote := (others() + elsewhere).filter(_is_last)
	return Circle.NOBODY.merged({
		here = others(),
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

static func _is_last(one: Dictionary) -> bool: return Circle.same_person(one, wrote)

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

static func show_help(_asked: Dictionary) -> void:
	for command in Commands.usable(circle()): Ui.game.add_line(command.usage(), _help_of(command), LIST)

# What it does, and what else it's called if that's quicker to type
static func _help_of(command: Command) -> String:
	var short := command.also.filter(func(other: String) -> bool: return other.length() < command.name.length()).slice(0, 2)
	return "%s. Short: /%s" % [command.about, " or /".join(PackedStringArray(short))] if short else command.about

# Does something about someone, and says how it went
static func about(one: Dictionary, does: Callable, done: String) -> void:
	var game := Ui.game
	if await does.call(one.id): game.add_about(one.id, one.name, done)
	else: game.add_line("", FAILED, "error")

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
	if not asked: return {} if needs_reader() else kept
	if asked.has("to"): kept.meant = asked.to
	var command: Command = asked.get("command")
	if command and command.writes:
		if answers != null: kept.answers = asked.to
		return kept.merged({ to = asked.get("to", {}), is_party = command.writes == Command.PARTY, said = asked.text }, true)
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
	var from := Commands.message_from(line, at, circle())
	if from < 0: return {}
	var asked := Commands.read(line, circle())
	var is_party: bool = asked.command.writes == Command.PARTY
	if not (UiState.the.party if is_party else is_there(asked.to)): return {}
	# Before the text is another one, so that it's for nobody else at any time
	UiState.the.change({ &"whisper_to": {} if is_party else asked.to, &"to_party": is_party })
	is_message = true
	if is_party: begun_in = UiState.the.party.id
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
	var command: Command = asked.get("command")
	# Without a message, it's only about whom the next one is for
	if not command or command.writes: return asked.get("text", line).strip_edges() != ""
	return command.needs_line and not asked.is_question

# What comes of a typed line: { text: what stays in the field, closes: whether the chat is done }
static func send(line: String) -> Dictionary:
	var next := _send(line)
	if next.closes: is_message = false
	return next

static func _send(line: String) -> Dictionary:
	var stays := { text = line, closes = false }
	if is_asking(): return stays
	var asked := read(line)
	if asked.has("error"):
		tell(asked.error, "error")
		return stays
	if _is_lost(asked, line):
		tell(UNHEARD, "error")
		return stays
	if not asked: return _to_party(line, line) if UiState.the.to_party else _write(line, line, UiState.the.whisper_to, false)
	asked.line = line
	var command: Command = asked.command
	if asked.is_question:
		command.ask.call(asked)
		return { text = "", closes = false }
	if command.writes: return command.run.call(asked)
	if not command.check.is_valid() or command.check.call():
		if command.refusal(): tell(command.refusal(), "error")
		# Some of them wait for an answer, which the chat doesn't
		else: command.run.call(asked)
	return { text = "", closes = not command.tells }

# What /w and /r do, and what /pc does
static func whisper(asked: Dictionary) -> Dictionary: return _write(asked.text, asked.line, asked.to, true)
static func to_party(asked: Dictionary) -> Dictionary: return _to_party(asked.text, asked.line)

# Others would read the line than those it was begun for, so it stays until the player sends it once more
static func _ask_first(question: String, line: String) -> Dictionary:
	_asked_at = Time.get_ticks_msec()
	tell(question, "error")
	return { text = line, closes = false }

# Writes to the party, or has everything go there from now on if there's nothing to write yet
static func _to_party(typed: String, line: String) -> Dictionary:
	if not UiState.the.party:
		tell(Command.NO_PARTY, "error")
		return { text = line, closes = false }
	var message := Texts.clean_text(typed, Protocol.MAX_CHAT_LENGTH)
	if not message:
		UiState.the.change({ &"to_party": true, &"whisper_to": {} })
		is_message = is_message or line != typed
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
	if is_message: return Commands.mentions(typed, circle())
	return Commands.suggest_readers(typed, circle()) if needs_reader() and not typed.begins_with("/") else Commands.suggest(typed, circle())

# Finishes the text with one of them: what's `typed` up to the cursor, and the `rest` after it. Returns { text, at: where the cursor goes,
# closes, sent: the whole line, if it was sent }.
static func complete(way: Dictionary, typed: String, rest: String) -> Dictionary:
	if way.has("writes"):
		var is_party: bool = way.writes == Command.PARTY
		UiState.the.change({ &"whisper_to": {} if is_party else way.someone, &"to_party": is_party })
		if not is_party: is_message = typed.begins_with("/")
		return { text = "" if is_party else rest.lstrip(" "), at = 0, closes = false }
	# The rest of the word that the cursor is in is what it's finished with
	var after := rest if way.get("is_mention") else _after_word(rest)
	if way.runs and not after.strip_edges():
		var next := send(way.line)
		if next.text != way.line: return next.merged({ at = next.text.length(), sent = way.line })
		return { text = typed + rest, at = typed.length(), closes = false }
	return { text = way.line.strip_edges(false) + " " + after.strip_edges(true, false) if after else way.line, at = way.line.length(), closes = false }

static func _after_word(rest: String) -> String:
	var gap := rest.find(" ")
	return rest.substr(gap) if gap >= 0 else ""
