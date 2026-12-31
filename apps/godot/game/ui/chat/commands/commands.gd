class_name Commands
# Everything that can be typed into the chat after a slash: reads such a line, and says what it could go on with. What there is comes
# from the files of its groups, one entry for each command, and nothing in here is about any single one of them.
#
# `who` is whom the player has something to do with, see Circle.

# How it's sorted for whoever looks for something. The first ones are also suggested first.
static func _sorted() -> Array[Dictionary]: return [
	{ id = &"people", name = "People", about = "Whispers, friends and parties", icon = &"users", commands = PeopleCommands.all() },
	{ id = &"fun", name = "Fun", about = "Emotes, dances, dice and food", icon = &"smile", commands = FunCommands.all() },
	{ id = &"places", name = "Getting around", about = "Camps, the map and invites", icon = &"map-pin", commands = PlaceCommands.all() },
	{ id = &"own-camp", name = "Your camp", about = "Time, weather, seasons and rules", icon = &"tent", commands = CampCommands.all() },
	{ id = &"peace", name = "Peace and quiet", about = "Mute, block and report", icon = &"moon", commands = PeaceCommands.all() },
	{ id = &"staff", name = "Game moderators", about = "For the whole game", icon = &"shield", commands = StaffCommands.all() },
]

# These are made once someone asks for them, as the classes in there may not be ready before that
static var _groups: Array[Dictionary] = []
static var _all: Array[Command] = []
static var _optional: Array[Command] = []

const SLASH := "/"
const AT_CAMP := "That only works at a camp"
const EVERYONE_READS := "Everyone would read that. Write to everyone first, with the x next to the name"

# What a command is, and nothing else decides that: a line whose first letter that can be seen is a slash, also the wide one of Japanese and
# Chinese keyboards. Gaps, marks and signs without a picture, some of which count as letters, can be in front of it.
static var slash := RegEx.create_from_string("(?s)^([\\s\\p{Z}\\p{C}\\p{M}\\x{115f}\\x{1160}\\x{2800}\\x{3164}\\x{ffa0}\\x{fffc}]*[/\\x{ff0f}](\\S*)\\s*)(.*)$")
static var begun_name := RegEx.create_from_string("^/([\\p{L}-]*)$")
static var first_word := RegEx.create_from_string("(?s)^(\\S*)(\\s*)(.*)$")
static var begun_mention := RegEx.create_from_string("(?<!\\S)@[^@]*$")

static func groups() -> Array[Dictionary]:
	if _groups: return _groups
	_groups = _sorted()
	for group in _groups: for command: Command in group.commands:
		command.group = group.id
		_all.append(command)
		if command.is_optional: _optional.append_array(command.subs)
	return _groups

static func all() -> Array[Command]:
	groups()
	return _all

# Those that are a part of another one, and work without its name too
static func optional() -> Array[Command]:
	groups()
	return _optional

# A line as it's meant: a command begins with its slash
static func clean(line: String) -> String:
	var found := slash.search(line)
	return SLASH + line.substr(found.get_start(2)) if found else line

# All that someone can use where they are
static func usable(who: Dictionary) -> Array[Command]: return all().filter(func(command: Command) -> bool: return command.is_offered(who))

# The one with that name, if there's one for them somewhere, or null
static func find(typed: String, who: Dictionary) -> Command:
	for command: Command in all() + optional(): if command.is_called(typed.to_lower()) and command.is_for(who): return command
	return null

# The one that a line begins with, as it's typed right now
static func in_line(line: String, who: Dictionary) -> Command:
	var found := slash.search(line)
	return find(found.get_string(2), who) if found else null

# --- Reading

# What a typed line asks for. Empty for a plain message: whatever starts with a slash is never one. Otherwise there's only an { error }, or
#   command
#   called: how it was typed, to say what's wrong with it
#   the value of each of its options by its name, such as `to` and `text`
#   is_question: whether it only asks, see Command.ask
static func read(line: String, who: Dictionary) -> Dictionary:
	var found := slash.search(line)
	if not found: return {}
	var typed := found.get_string(2)
	var command := find(typed, who)
	if not command:
		var meant := closest(typed, who)
		return { error = ("There is no /%s. " % typed if typed else "") + ("Did you mean /%s?" % meant if meant else "Type /help to see what there is.") }
	if who.inMenu and not command.in_menu: return { error = AT_CAMP }
	return _read(command, "/" + typed.to_lower(), found.get_string(3), who)

static func _read(command: Command, called: String, typed: String, who: Dictionary) -> Dictionary:
	if command.subs: return _read_sub(command, typed.strip_edges(), who)
	var asked := { command = command, called = called, is_question = false }
	if command.is_alone and typed.strip_edges(): return { error = command.wrong_usage() }
	var rest := typed
	for option: CommandOption in command.options:
		if not rest.strip_edges() and option.is_optional and not (command.ask.is_valid() and who.inMenu):
			asked[option.name] = option.left_out
			asked.is_question = command.ask.is_valid()
			continue
		var found := option.read(rest, asked, who)
		if found.has("error"): return found
		asked[option.name] = found.value
		rest = found.rest.strip_edges(true, false)
	return asked

static func _read_sub(command: Command, typed: String, who: Dictionary) -> Dictionary:
	var found := first_word.search(typed)
	var word := found.get_string(1).to_lower() if typed else command.usual
	var sub := command.sub(word)
	var rest := found.get_string(3)
	if not sub and command.by_name and command.by_name.is_name(typed, who):
		var whom := command.by_name.read(typed, { command = command, called = command.path }, who)
		if whom.has("error"): return whom
		var meant: Variant = command.named.call(whom.value, who)
		if meant is Dictionary: return meant
		sub = command.sub(meant)
		return { command = sub, called = sub.path, is_question = false, to = whom.value }
	if not sub: return { error = "Try %s with one of these: %s" % [command.path, CommandOption.one_of_these(command.subs.map(func(one: Command) -> String: return one.name))] }
	if who.inMenu and not sub.in_menu: return { error = AT_CAMP }
	return _read(sub, sub.path if command.is_optional else "%s %s" % [command.path, word], rest, who)

# The command that's most like one that isn't there, without its slash, or "": one that it's the beginning of, or that a slip or
# two of the finger made it from, which is a letter that's wrong, missing or too many, or two that changed places. It may also be a word that only
# works after another one, such as the "leave" of /party.
static func closest(typed: String, who: Dictionary) -> String:
	const SHORT := 3
	const LONG := 5
	var word := typed.to_lower()
	# That could be any of them
	if word.length() < SHORT: return ""
	var best := ""
	# In short ones, two of them would make anything of it
	var least := (2 if word.length() >= LONG else 1) + 1
	for one: Array in _known_words(who):
		var name: String = one[0]
		if name.begins_with(word): return one[1]
		if name.length() < SHORT or absi(name.length() - word.length()) >= least: continue
		var slips := _slips(word, name)
		if slips >= least: continue
		least = slips
		best = one[1]
	return best

# All names of commands, and then the words that only work after one of them, each with what to write for it: [name, words]
static func _known_words(who: Dictionary) -> Array:
	var names := []
	var parts := []
	for command in usable(who) + optional().filter(func(one: Command) -> bool: return one.is_offered(who)):
		for name: String in [command.name] + command.also: names.append([name, name])
		if command.is_optional: continue
		for part: Command in command.subs:
			# Also if it doesn't work right now, as it says why
			if part.is_for(who) and (part.in_menu or not who.inMenu): for name: String in [part.name] + part.also: parts.append([name, part.path.trim_prefix(SLASH)])
	return names + parts

# How many slips there are between two words
static func _slips(one: String, other: String) -> int:
	var before: Array = []
	var row: Array = range(other.length() + 1)
	for i in one.length():
		var next := [i + 1]
		for j in other.length():
			var cost := mini(mini(row[j + 1], next[j]) + 1, row[j] + (0 if one[i] == other[j] else 1))
			if i > 0 and j > 0 and one[i] == other[j - 1] and one[i - 1] == other[j]: cost = mini(cost, before[j - 1] + 1)
			next.append(cost)
		before = row
		row = next
	return row[-1]

# Whether a command would do something if it was sent, as far as anyone knows before that
static func works(line: String, who: Dictionary) -> bool:
	var asked := read(line, who)
	return asked and not asked.has("error") and asked.command.is_offered(who)

# Whether a line is a whole question, such as what time it is, and more would only change that. Nobody is asked about before they
# are picked. /help is one as well: whoever types it and sends it at once wants to see all of it, and not what's first in there.
static func is_question(line: String, who: Dictionary) -> bool:
	if not line.begins_with(SLASH): return false
	var command := in_line(line, who)
	if not command or command.begins_with_name(): return false
	if command.is_shown: return slash.search(line).get_string(1) == line and not line.ends_with(" ")
	if command.subs: return command.usual != "" and slash.search(line).get_string(3) == ""
	return command.ask.is_valid() and read(line, who).get("is_question", false)

# Whether that's a command, right or wrong, and nothing to say
static func is_command(line: String) -> bool: return slash.search(line) != null

# Whether a line is for someone, or for the party, whether that worked or not
static func is_private(line: String, who: Dictionary) -> bool:
	var command := in_line(line, who)
	return command != null and command.writes != &""

# Whether there's something in it after a command that isn't there, which could be for someone
static func is_lost(line: String, who: Dictionary) -> bool:
	var found := slash.search(line)
	return found and found.get_string(3) and not find(found.get_string(2), who)

# Whether everyone would read what's in it, whether that worked or not
static func is_public(line: String, who: Dictionary) -> bool:
	var command := in_line(line, who)
	return command != null and command.is_public

# Whether a line is all there is to say for the command that it begins with
static func is_whole(line: String, who: Dictionary) -> bool:
	var command := in_line(line, who)
	return command != null and command.is_whole() and slash.search(line).get_string(3) == ""

# Where the message begins in a line that's for someone, or for the party, once it's clear who reads it, or -1. A name that could still
# become somebody else's isn't clear yet, nor is one that the cursor (`at`) is still in.
static func message_from(line: String, at: int, who: Dictionary) -> int:
	var command := in_line(line, who) if line.begins_with(SLASH) else null
	if not command or not command.writes: return -1
	var asked := read(line, who)
	if asked.has("error"): return -1
	# The space after it is enough if nobody has to be named
	var from := ("/" + slash.search(line).get_string(2)).length()
	if command.begins_with_name():
		from = slash.search(line).get_start(3)
		if line.substr(from).begins_with("@"): from += 1
		var typed := line.substr(from).to_lower()
		var length: int = asked.to.name.length()
		for one: Dictionary in who.here + who.elsewhere + who.friends + who.seen:
			if one.name.length() > length and one.name.to_lower().begins_with(typed): return -1
		from += length
	if at <= from: return -1
	while from < line.length() and not line[from].strip_edges(): from += 1
	return from

# --- Suggesting

# What the text in front of the cursor could become. Each way has
#   line: what it becomes, but for those that pick whom to write to
#   runs: whether that's sent right away, as there's nothing more to say
#   writes: Command.WHISPER or Command.PARTY if picking it is about whom to write to, which is `someone` for a whisper
#   someone, whole: whether their whole name is typed already, is_mention: whether they are only written about
#   title, example, about: what it's called, what can come after it and what it does, if it isn't someone
#   icon, also, leads_on: what's in front of it, its other names, and whether it's a list of its own, for those that HelpOption has
static func suggest(typed: String, who: Dictionary) -> Array[Dictionary]:
	if not typed.begins_with(SLASH): return mentions(typed, who)
	# There's only a hint that this doesn't work now
	if who.isPrivate and is_public(typed, who): return []
	var here := _at_cursor(typed, who)
	return mentions(typed, who) if here.get("option") is MessageOption else here.ways

# Where the cursor is: the `ways` to go on, and the `command` and `option` that it's in if there's one, with the `part` typed of that and
# what was `asked` before it
static func _at_cursor(typed: String, who: Dictionary) -> Dictionary:
	var ways: Array[Dictionary] = []
	var command := in_line(typed, who)
	var found := begun_name.search(typed)
	if found and not (command and command.is_shown): return { ways = _names(found.get_string(1).to_lower(), who) }
	found = slash.search(typed)
	var rest := found.get_string(3)
	if not command or who.inMenu and not command.in_menu: return { ways = ways }
	# As it was typed, and how it's written, which is what's sent
	var before := typed.left(typed.length() - rest.length())
	var written := command.path + " "
	if command.subs:
		var word := first_word.search(rest)
		var sub := command.sub(word.get_string(1).to_lower())
		if not word.get_string(2) or not sub:
			if rest.begins_with("@") and command.by_name: return _of_option(command, command.by_name, rest, before, written, { command = command, called = command.path }, who)
			for one: Command in offered(command.subs, who): if one.name.begins_with(rest.to_lower()): ways.append(_of_sub(one, who))
			return { ways = ways, command = command }
		command = sub
		if who.inMenu and not command.in_menu: return { ways = ways }
		rest = word.get_string(3)
		before = typed.left(typed.length() - rest.length())
		written = command.path + " "
	var asked := { command = command, called = command.path }
	for i in command.options.size():
		var option: CommandOption = command.options[i]
		var here := _of_option(command, option, rest, before, written, asked, who)
		var value := option.read(rest, asked, who)
		# The next one's turn is once this one is done, and there's something after it
		var is_done: bool = not value.has("error") and i + 1 < command.options.size() and (value.rest == rest or value.rest != value.rest.strip_edges(true, false))
		if here.ways or not is_done: return here
		asked[option.name] = value.value
		var next: String = value.rest.strip_edges(true, false)
		written += rest.left(rest.length() - next.length())
		before += rest.left(rest.length() - next.length())
		rest = next
	return { ways = ways, command = command }

# How a line for it begins
static func begun(command: Command) -> String: return "%s %s" % [command.path, "@" if command.begins_with_name() else ""]

static func _names(start: String, who: Dictionary) -> Array[Dictionary]:
	var ways: Array[Dictionary] = []
	# Those only another name of which begins like that come last: /me is about what someone does, and not the beginning of /message
	var by_others: Array[Dictionary] = []
	for command in usable(who):
		var way := { line = begun(command), runs = false, title = command.path, example = command.example, about = command.about }
		if command.name.begins_with(start) or start in command.also: ways.append(way)
		elif command.also.any(func(other: String) -> bool: return other.begins_with(start)): by_others.append(way)
	# There are too many of them to show before anything of it is typed
	if start: for command in optional(): if command.is_offered(who) and command.name.begins_with(start): ways.append(_of_sub(command, who))
	return ways + by_others

static func offered(subs: Array, who: Dictionary) -> Array:
	var offered := subs.filter(func(sub: Command) -> bool: return sub.is_offered(who))
	var is_first := func(sub: Command) -> bool: return sub.is_first.is_valid() and sub.is_first.call(who)
	return offered.filter(is_first) + offered.filter(func(sub: Command) -> bool: return not is_first.call(sub))

static func _of_sub(sub: Command, who: Dictionary) -> Dictionary:
	var runs := not _read(sub, sub.path, "", who).has("error")
	return { line = sub.path if runs else sub.path + (" @" if sub.begins_with_name() else " "), runs = runs, title = sub.path if sub in optional() else sub.name, example = "", about = sub.about }

static func _of_option(command: Command, option: CommandOption, part: String, before: String, written: String, asked: Dictionary, who: Dictionary) -> Dictionary:
	var is_last: bool = option == command.by_name or option == command.options[-1]
	var ways: Array[Dictionary] = []
	for way in option.suggest(part, asked, who):
		if command.writes: ways.append({ writes = Command.WHISPER, someone = way.someone })
		elif way.has("someone"): ways.append({ line = "%s@%s%s" % [before, way.someone.name, "" if is_last else " "], runs = false, someone = way.someone, whole = way.whole })
		elif way.has("line"): ways.append({ runs = false, example = "" }.merged(way, true))
		else: ways.append({ line = written + way.word + ("" if is_last else " "), runs = is_last, title = way.word, example = "", about = way.about })
	return { ways = ways, command = command, option = option, part = part, asked = asked }

# What comes next, or what's wrong, where there's nothing to pick from: { title: how the command is written, about }, or nothing
static func hint(typed: String, who: Dictionary) -> Dictionary:
	if not typed.begins_with(SLASH): return {}
	if who.isPrivate and is_public(typed, who): return { title = in_line(typed, who).usage(), about = EVERYONE_READS }
	var here := _at_cursor(typed, who)
	if here.ways: return {}
	var command: Command = here.get("command")
	if not command:
		var word := slash.search(typed).get_string(2)
		var there := find(word, who)
		if there: return { title = there.usage(), about = AT_CAMP } if who.inMenu else {}
		var meant := closest(word, who)
		return { title = "/" + word, about = "Did you mean /%s?" % meant } if meant else {}
	var option: CommandOption = here.get("option")
	var about := option.hint_for(here.part, here.asked, who) if option else "One of these: " + CommandOption.one_of_these(offered(command.subs, who).map(func(one: Command) -> String: return one.name)) if command.subs else ""
	return { title = command.usage(), about = about } if about else {}

# What's above the suggestions, see CommandOption.heading, or nothing
static func heading(typed: String, who: Dictionary) -> Dictionary:
	if not typed.begins_with(SLASH): return {}
	var here := _at_cursor(typed, who)
	return here.option.heading(here.part, here.asked, who) if here.get("option") else {}

# Whose name a message could have there
static func mentions(typed: String, who: Dictionary) -> Array[Dictionary]:
	var ways: Array[Dictionary] = []
	var found := begun_mention.search(typed)
	if not found: return ways
	var part := typed.substr(found.get_start() + 1)
	for one: Dictionary in Circle.named(part, who.here): ways.append({ line = "%s@%s " % [typed.left(found.get_start()), one.name], runs = false, someone = one, whole = one.name.to_lower() == part.to_lower(), is_mention = true })
	return ways

# Whoever can be written to from the menu, where nobody else is there: the party, and friends by their names
static func suggest_readers(typed: String, who: Dictionary) -> Array[Dictionary]:
	var start := typed.strip_edges().trim_prefix("@").to_lower()
	var ways: Array[Dictionary] = []
	if who.party and "party".begins_with(start): ways.append({ writes = Command.PARTY })
	for someone: Dictionary in who.elsewhere: if someone.name.to_lower().begins_with(start): ways.append({ writes = Command.WHISPER, someone = someone })
	return ways
