extends "res://tests/checks.gd"
# All commands with everything that can come after them, for the website's test to compare its guide with: expected/command-list.json,
# which -- --write makes anew once a command has changed.

const LIST := "res://tests/expected/command-list.json"

func run() -> void:
	var list := Commands.groups().map(func(group: Dictionary) -> Dictionary: return { id = group.id, commands = group.commands.map(_told) })
	if "--write" in OS.get_cmdline_user_args(): _write(list)
	# As it is once it was written
	is_equal(JSON.parse_string(JSON.stringify(list)), JSON.parse_string(FileAccess.get_file_as_string(LIST)), "the list for the website is that of the game")
	for command in Commands.all():
		is_true(command.about != "" and not command.about.ends_with("."), "/%s says what it does" % command.name)
		is_true(command.run.is_valid() or command.subs or command.is_shown, "/%s does something" % command.name)
		for one: Command in command.subs: is_true(one.about != "" and one.run.is_valid(), one.path + " says what it does, and does it")
	# Whatever is typed leads to one of them only
	var names := {}
	for command in Commands.all() + Commands.optional(): for name: String in [command.name] + command.also:
		is_true(not names.has(name), "only one is called /" + name)
		names[name] = true
		is_equal(name, name.to_lower(), "/%s is found, whichever way it's typed" % name)
	for command in Commands.all():
		var parts := []
		for one: Command in command.subs: parts.append_array([one.name] + one.also)
		is_equal(parts.filter(func(name: String) -> bool: return parts.count(name) > 1), [], "/%s has each of its parts once" % command.name)

func _told(command: Command) -> Dictionary:
	var words := {}
	var also := {}
	for option: CommandOption in command.options:
		words.merge(option.words())
		if option is WordOption: also.merge(option.also)
	return {
		name = command.name, also = command.also, about = command.about, rank = command.rank, in_menu = command.in_menu, usage = command.usage(), is_alone = command.is_whole(),
		takes_name = command.begins_with_name(), is_optional = command.is_optional, words = words, words_also = also, subs = command.subs.map(_told),
	}

func _write(list: Array) -> void:
	var file := FileAccess.open(LIST, FileAccess.WRITE)
	file.store_string(JSON.stringify(list, "  ") + "\n")
	print("Wrote ", LIST)
