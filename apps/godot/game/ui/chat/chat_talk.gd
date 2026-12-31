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

# Whom the player picked for the line they write, see Commands
static var meant := {}
# And everyone who was there to pick from meanwhile
static var seen := []

# Whom the line answers: whoever whispered last when it was begun, or nobody if it's empty. Null for all other lines.
static var answers: Variant = null

# Who whispered to the player last, wherever the two of them have gone since
static var wrote := {}

# Whom the player picked last, { to, is_party }. The chat shows somebody else only while a line from before is in the field, which is for
# whomever that was for.
static var picked := { to = {}, is_party = false }

# The party that a line is for: the one they were in when it was begun, or when they picked it, or "". Null while there's neither.
static var begun_in: Variant = null

# How long nobody can send a line again after a question whether it should really go there, in ms. Whoever pressed Enter twice hasn't
# read that yet.
const READING := 1000
static var _asked_at := -READING

# Whether the account ended while the player wrote, or had someone picked. They may still be writing on, for whoever that was.
static var is_cut_off := false

# The player has written that much. Whoever whispers from then on isn't meant, nor is a party that they join.
static func follow(line: String) -> void:
	if not line: _asked_at = -READING
	elif begun_in == null: begun_in = UiState.the.party.get("id", "")
	if not _is_answer(line): answers = null
	elif answers == null: answers = circle().last

# Whether a line answers whoever whispered last, whoever that will be once it's sent
static func _is_answer(line: String) -> bool:
	var command := Commands.in_line(line, Circle.NOBODY)
	return command != null and command.options and command.options[0] is LastOption

# What a line asks for, see Commands.read
static func _read(line: String) -> Dictionary: return Commands.read(line, circle())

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
		invites = state.party_invites, party = state.party_others(), isPublic = state.party.get("isPublic", false), staff = state.my_role(), owns = state.camp_rank() == CampTeam.OWNER, inMenu = state.is_in_menu(), isPrivate = is_private(),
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
			picked.to = found_again(picked.to)
			state.change({ &"whisper_to": found_again(state.whisper_to) })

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
	pick({} if is_for_party else friend, is_for_party)

# Whoever the player picks goes through here, or through UiState.write_to, which opens the chat as well. Everything else that changes whom
# the chat shows, such as another camp where a friend goes by another id, is no pick.
static func pick(to: Dictionary, is_party := false) -> void:
	show_reader(to, is_party)
	has_picked()

# What's written is for whomever the chat shows now
static func has_picked() -> void:
	var state := UiState.the
	picked = { to = state.whisper_to, is_party = state.to_party }
	begun_in = state.party.get("id", "") if state.to_party else null

static func show_reader(to: Dictionary, is_party: bool) -> void: UiState.the.change({ &"whisper_to": to, &"to_party": is_party })

static func write_to_everyone() -> void: pick({})

# Whether what's written now is only for someone, or for the party
static func is_private() -> bool: return not UiState.the.whisper_to.is_empty() or UiState.the.to_party

# --- Commands

# Does something about someone, and says how it went
static func about(one: Dictionary, does: Callable, done: String) -> void:
	var game := Ui.game
	if await does.call(one.id): game.add_about(one.id, one.name, done)
	else: game.add_line("", FAILED, "error")

# --- Lines from before, see SentLines

# A line with whom it's for: who or what is picked, and what counted for it since it was begun
static func with_readers(line: String) -> Dictionary:
	return { text = line, to = UiState.the.whisper_to, is_party = UiState.the.to_party, begun_in = begun_in, answers = answers, meant = meant, seen = seen }

# The same for one that's sent now, to send it again later. Of a command such as /w, only the message is left, as whoever it writes to is
# picked then. Other commands have no `to`: they aren't for whoever is picked. Nothing if there's no message, or if nobody has said yet whom
# it's for.
static func sent(line: String) -> Dictionary:
	var kept := with_readers(line)
	var asked := _read(line)
	if not asked: return {} if needs_reader() else kept
	if asked.has("to"): kept.meant = asked.to
	var command: Command = asked.get("command")
	if command and command.writes:
		if not asked.text: return {}
		if Commands.is_command(asked.text): return sent(asked.text)
		if answers != null: kept.answers = asked.to
		return kept.merged({ text = asked.text, to = asked.get("to", {}), is_party = command.writes == Command.PARTY }, true)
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
	var from := Commands.message_from(line, at, circle())
	if from < 0: return {}
	var asked := Commands.read(line, circle())
	var is_party: bool = asked.command.writes == Command.PARTY
	if not (UiState.the.party if is_party else is_there(asked.to)): return {}
	# Before the text is another one, so that it's for nobody else at any time
	pick({} if is_party else asked.to, is_party)
	return { text = line.substr(from), at = maxi(at - from, 0) }

# Whom a line names is certain once the whole name is there. Whoever else has it by the time it's sent isn't meant. If several have it, that
# stays unclear until the player picks one, also once only one of them is left.
static func mean(line: String) -> void:
	var asked := Commands.read(line, circle()) if line.begins_with(Commands.SLASH) else {}
	var to: Dictionary = { name = asked.unclear } if asked.has("unclear") else asked.get("to", {})
	if Mentions.is_in(line, to): meant = to

# Whether others see that the player writes `text`: { on, to: the id of the only one who does, or "" }. Not for commands, nor for
# friends elsewhere and the party, whom it isn't above their heads for.
static func who_sees(text: String) -> Dictionary:
	var state := UiState.the
	var to: String = state.whisper_to.get("id", "")
	var is_on: bool = text.strip_edges() and not Commands.is_command(text) and not state.is_in_menu() and not state.to_party and not state.bars.get("chat") and (not to or state.players.has(to) and Ui.game.relation_to(to) != "blocked")
	return { on = is_on, to = to if is_on else "" }

# Whether nobody would hear of what was typed, see Commands.read
static func _is_lost(asked: Dictionary, line: String) -> bool:
	if Ui.game.is_heard(): return false
	var command: Command = asked.get("command")
	# Without a message, it's only about whom the next one is for
	if not command or command.writes: return asked.get("text", line).strip_edges() != ""
	return command.needs_line and not asked.is_question

# What comes of a typed line: { text: what stays in the field, closes: whether the chat is done, is_shown: whether it's only there to be
# looked at while it's typed }
static func send(line: String) -> Dictionary:
	var stays := { text = line, closes = false }
	if is_asking(): return stays
	var asked := _read(line)
	if asked.has("error"):
		tell(asked.error, "error")
		return stays
	if asked and asked.command.is_shown: return { text = line if " " in line else line + " ", closes = false, is_shown = true }
	# Whatever happened to the line since it was begun, nothing that's typed while the chat shows only someone, or the party, gets to everyone
	if asked and asked.command.is_public and is_private():
		tell(Commands.EVERYONE_READS, "error")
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
		elif command.is_paced and not UiState.the.ghost.hidden and Ui.game.is_too_quick(&"camp"): return stays
		# Some of them wait for an answer, which the chat doesn't
		else: command.run.call(asked)
	return _is_done(not command.tells)

# The next line is a new one
static func _is_done(closes := true) -> Dictionary:
	begun_in = null
	return { text = "", closes = closes }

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
	if Commands.is_command(typed):
		pick({}, true)
		return send(typed)
	var message := Texts.clean_text(typed, Protocol.MAX_CHAT_LENGTH)
	if not message:
		pick({}, true)
		return { text = "", closes = false }
	if Ui.game.is_blocking():
		tell(BLOCKING, "error")
		return { text = line, closes = false }
	if begun_in != null and begun_in != UiState.the.party.id:
		begun_in = UiState.the.party.id
		return _ask_first(OTHER_PARTY, line)
	if Ui.game.is_barred("chat"): return _is_done()
	if Ui.game.is_too_quick(&"party"): return { text = line, closes = false }
	Ui.game.say_to_party(message)
	return _is_done()

static func _write(typed: String, line: String, to: Dictionary, is_asked: bool) -> Dictionary:
	var state := UiState.the
	var keep := { text = line, closes = false }
	if to and "blocked" in [Ui.game.relation_to(to.id), Ui.game.relation_to(to.get("friend", ""))]:
		Ui.game.add_about(to.id, to.name, BLOCKED, "error")
		return keep
	if is_asked: pick(to)
	if to and not state.players.has(to.id) and not to.get("friend"):
		Ui.game.add_about(to.id, to.name, "{name} isn't here anymore", "error")
		return keep
	# A command after someone's name is one all the same, as it is if whoever types waits until they are picked
	if is_asked and Commands.is_command(typed): return send(typed)
	if not to and state.is_in_menu():
		tell("Pick who that is for first", "error")
		return keep
	var message := Texts.clean_text(typed, Protocol.MAX_CHAT_LENGTH)
	# Only a name so far, so the message comes next
	if is_asked and not message: return { text = "", closes = false }
	if message and is_cut_off:
		is_cut_off = false
		if not to: return _ask_first(SIGNED_OUT, line)
	if message and not Ui.game.is_barred("chat"):
		var is_elsewhere: bool = to and to.get("friend") and not state.players.has(to.id)
		var goes_out: bool = to or not state.ghost.hidden
		if goes_out and Ui.game.is_too_quick(&"friend" if is_elsewhere else &"camp"): return keep
		if is_elsewhere: Ui.game.say_to_friend(message, to.friend)
		elif to: Ui.game.whisper(message, to.id)
		elif not state.ghost.hidden: Ui.game.say(message)
		else: tell(UNSEEN, "error")
	return _is_done()

# --- Suggestions

# How many commands from before come first after a slash alone
const RECENT := 3

# What a line up to the cursor could become, see Commands.suggest. `sent` gets how many commands from before there should be, and which of
# them still work, see SentLines.commands.
static func suggest(typed: String, sent := Callable()) -> Array[Dictionary]:
	var who := circle()
	if needs_reader() and not typed.begins_with(Commands.SLASH): return Commands.suggest_readers(typed, who)
	var ways := Commands.suggest(typed, who)
	if typed != Commands.SLASH or not sent.is_valid(): return ways
	var recent: Array[Dictionary] = []
	for line: Dictionary in sent.call(RECENT, func(line: Dictionary) -> bool: return Commands.works(line.text, who.merged({ meant = line.meant }, true))):
		recent.append({ line = line.text.strip_edges(), runs = false, title = line.text.strip_edges(), example = "", about = Commands.in_line(line.text, who).about, meant = line.meant, is_recent = true })
	return recent + ways

# What comes next where there's nothing to pick from, see Commands.hint
static func hint(typed: String) -> Dictionary: return Commands.hint(typed, circle())

# What's above the suggestions, see CommandOption.heading
static func heading(typed: String) -> Dictionary: return Commands.heading(typed, circle())

# Finishes the text with one of them: what's `typed` up to the cursor, and the `rest` after it. Returns { text, at: where the cursor goes,
# closes, sent: the whole line, if it was sent }.
static func complete(way: Dictionary, typed: String, rest: String) -> Dictionary:
	if way.has("writes"):
		var is_party: bool = way.writes == Command.PARTY
		pick({} if is_party else way.someone, is_party)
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
