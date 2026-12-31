class_name HelpOption
extends CommandOption
# What /help is about: a group of commands, one of them that has parts of its own, or any words, to find those that have to do with it. All
# of it comes from the entries of the commands, and only what the player can use where they are.

# With fewer letters, only the names of commands are looked through
const FEW := 3
# As many of a command's other names are next to it. The rest would leave no room for what comes after it, and works all the same.
const NAMES := 2
const NOTHING := "No command has to do with that"

func _init(more := {}) -> void:
	is_optional = true
	left_out = ""
	hint = NOTHING
	super(&"about", more)

static func _clean(part: String) -> String: return Texts.gaps.sub(part.strip_edges().to_lower().trim_prefix(Commands.SLASH), " ", true)

# What everyone reads is there too while only someone reads what's written, as it's still a command to know about. It says itself why it
# doesn't work then.
static func _for_anyone(who: Dictionary) -> Dictionary: return who.merged({ isPrivate = false }, true)

# All that someone can use where they are, but for the one that they are looking at
static func _usable(who: Dictionary) -> Array[Command]: return Commands.usable(who).filter(func(command: Command) -> bool: return not command.is_shown)

# Groups with anything in them for the player: { name, about, icon, commands }
static func _groups(who: Dictionary) -> Array:
	var there := _usable(who)
	return Commands.groups().map(func(group: Dictionary) -> Dictionary: return group.merged({ commands = group.commands.filter(func(command: Command) -> bool: return command in there) }, true)).filter(func(group: Dictionary) -> bool: return not group.commands.is_empty())

static func _group(name: String, who: Dictionary) -> Dictionary:
	for group: Dictionary in _groups(who): if group.name.to_lower() == name: return group
	return {}

# The command with that name that has parts of its own, or null
static func _with_parts(name: String, who: Dictionary) -> Command:
	for command in _usable(who): if command.is_called(name) and command.subs: return command
	return null

func suggest(part: String, asked: Dictionary, who: Dictionary) -> Array[Dictionary]:
	who = _for_anyone(who)
	var start: String = asked.command.path + " "
	var typed := _clean(part)
	var ways: Array[Dictionary] = []
	var group := _group(typed, who)
	var command := _with_parts(typed, who)
	if group: for one: Command in group.commands: ways.append(_of_command(one, start))
	elif command: for one: Command in Commands.offered(command.subs, who): ways.append(_of_part(one, command))
	else:
		for one in _groups(who): if one.name.to_lower().begins_with(typed): ways.append({ line = start + one.name.to_lower(), title = one.name, about = one.about, icon = one.icon, leads_on = true })
		if typed: for one in _found(typed, who): ways.append(_of_command(one, start))
	return ways

static func _other_names(command: Command) -> PackedStringArray: return PackedStringArray(command.also.map(func(name: String) -> String: return Commands.SLASH + name))

static func _of_command(command: Command, start: String) -> Dictionary:
	return {
		line = start + command.name if command.subs else Commands.begun(command), title = command.path, example = "" if command.subs else command.example, about = command.about,
		also = " ".join(_other_names(command).slice(0, NAMES)), leads_on = not command.subs.is_empty(),
	}

static func _of_part(one: Command, command: Command) -> Dictionary:
	return { line = Commands.begun(one), title = one.path if command.is_optional else one.name, example = one.example, about = one.about, also = " ".join(PackedStringArray(one.also)), leads_on = false }

# Those that have to do with some words. The ones that are called like that come first.
static func _found(typed: String, who: Dictionary) -> Array[Command]:
	var called: Array[Command] = []
	var others: Array[Command] = []
	for command in _usable(who):
		var names: Array = [command.name] + command.also + command.subs.map(func(one: Command) -> String: return one.name)
		if names.any(func(name: String) -> bool: return name.begins_with(typed)): called.append(command)
		elif typed.length() >= FEW and (typed in command.name or _is_about(command, typed)): others.append(command)
	return called + others

# Whether each of the words begins one of those that say what a command does, or what can come after it
static func _is_about(command: Command, typed: String) -> bool:
	var texts := PackedStringArray([command.about, command.example])
	for one: Command in [command] + command.subs:
		texts.append(one.about)
		for option: CommandOption in one.options:
			var words := option.words()
			for word: String in words: texts.append("%s %s" % [word, words[word]])
	var all := " " + " ".join(texts).to_lower()
	return Array(typed.split(" ", false)).all(func(word: String) -> bool: return " " + word in all)

# What's on top of the list: its title, other names of the command, and the line that leads back
func heading(part: String, asked: Dictionary, who: Dictionary) -> Dictionary:
	who = _for_anyone(who)
	var top: String = asked.command.path
	var typed := _clean(part)
	if not typed: return { title = "", also = "", back = "" }
	var group := _group(typed, who)
	if group: return { title = group.name, also = "", back = top }
	var command := _with_parts(typed, who)
	if not command: return { title = "About \"%s\"" % typed, also = "", back = top }
	var around: Dictionary = _groups(who).filter(func(one: Dictionary) -> bool: return command in one.commands)[0]
	return { title = command.path, also = "also " + ", ".join(_other_names(command)) if command.also else "", back = "%s %s" % [top, around.name.to_lower()] }
