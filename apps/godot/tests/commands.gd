extends "res://tests/checks.gd"
# What is typed into the chat, against what Pawfire makes of it (tools/compare/commands.ts), and what belongs together there

func run() -> void:
	var wanted: Dictionary = expected("commands")
	for one: Dictionary in wanted.told:
		var circle: Dictionary = wanted.circles[one.circle]
		if one.read != null: is_equal(Commands.read(one.line, wanted.others, circle), one.read, "reads '%s' in circle %s" % [one.line, one.circle])
		var ways := Commands.suggest(one.line, wanted.others, circle).map(func(way: Dictionary) -> Dictionary:
			if way.kind == "command": return { kind = "command", command = way.command.name }
			return way.merged({ about = Commands.about_word(way) }) if way.has("word") else way)
		is_equal(ways, one.ways, "suggests for '%s' in circle %s" % [one.line, one.circle])
		is_equal(Commands.suggest_readers(one.line, circle), one.readers, "readers for '%s'" % one.line)
		is_equal(Commands.is_question(one.line), one.question, "question '%s'" % one.line)
	for one: Array in wanted.texts: is_equal(Mentions.split(one[0], wanted.others), one[1], "names in '%s'" % one[0])
	for one: Array in wanted.about: is_equal(Mentions.with_name(one[0], one[1]), one[2], "name in '%s'" % one[0])
	is_equal(SeasonWords.WORDS, wanted.seasonWords, "words for the seasons")
	is_equal(Commands.COMMANDS.map(func(one: Dictionary) -> Array: return [one.name, one.short, Commands.usage_of(one), one.about]), wanted.usage, "all commands")
	for rule: String in wanted.rules:
		var values: Dictionary = Commands.RULES[rule].values
		is_equal([Commands.RULES[rule].about, values.keys(), values.values()], [wanted.rules[rule].about, wanted.rules[rule].values.map(func(one: Array) -> String: return one[0]), wanted.rules[rule].values.map(func(one: Array) -> String: return one[1])], "rule " + rule)
	for one: Array in wanted.history.edits: is_equal(HistoryWords.edit(one[0]), one[1], "says %s" % one[0])
	for one: Array in wanted.history.camp: is_equal(HistoryWords.camp_event(one[0]), one[1], "says %s" % one[0])
	for one: Array in wanted.history.staff: is_equal(HistoryWords.staff_event(one[0]), one[1], "says %s" % one[0])
	is_true(Commands.read("/seed new", []).seed >= 0, "a new island")
	is_equal(Commands.times.here.change.zone, DeviceZone.find(), "the zone of this device")

	# apps/game/src/chat-groups.test.ts
	is_equal(sizes([line("Mochi"), line("Mochi"), line("Biscuit"), line("Mochi")]), [2, 1, 1], "what someone writes in one go stays together")
	is_equal(sizes([line("Mochi"), line("Mochi", "whispers to you"), line("Mochi")]), [1, 1, 1], "a whisper is apart")
	is_equal(sizes([line(""), line(""), line("Mochi")]), [1, 1, 1], "everything the game says is for itself")

func line(from: String, title := "") -> Dictionary:
	return { key = 0, from = { name = from, player = from, look = {} } if from else {}, who = {}, title = title, parts = [], tone = "" }

func sizes(lines: Array) -> Array: return ChatGroups.group(lines).map(func(group: Dictionary) -> int: return group.lines.size())
