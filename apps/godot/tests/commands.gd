extends "res://tests/checks.gd"
# What is typed into the chat, against what Pawfire makes of it (tools/compare/commands.ts), and what belongs together there

# Those that the first Pawfire doesn't have
const NEW: Array[String] = ["reply", "emote", "pat", "hug", "light", "floatie", "volume", "camp", "invite", "me", "afk", "roll", "flip", "snowball", "cook", "map", "players", "photo"]

func run() -> void:
	own_ones()
	var wanted: Dictionary = expected("commands")
	for one: Dictionary in wanted.told:
		var circle := Commands.NOBODY.merged(wanted.circles[one.circle], true)
		if one.read != null: is_equal(Commands.read(one.line, wanted.others, circle), one.read, "reads '%s' in circle %s" % [one.line, one.circle])
		var known := Commands.suggest(one.line, wanted.others, circle).filter(func(way: Dictionary) -> bool: return way.kind != "emote" and not (way.kind == "command" and way.command.name in NEW))
		var ways := known.map(func(way: Dictionary) -> Dictionary:
			if way.kind == "command": return { kind = "command", command = way.command.name }
			return way.merged({ about = Commands.about_word(way) }) if way.has("word") else way)
		is_equal(ways, one.ways, "suggests for '%s' in circle %s" % [one.line, one.circle])
		is_equal(Commands.suggest_readers(one.line, circle), one.readers, "readers for '%s'" % one.line)
		is_equal(Commands.is_question(one.line), one.question, "question '%s'" % one.line)
	for one: Array in wanted.texts: is_equal(Mentions.split(one[0], wanted.others), one[1], "names in '%s'" % one[0])
	for one: Array in wanted.about: is_equal(Mentions.with_name(one[0], one[1]), one[2], "name in '%s'" % one[0])
	is_equal(SeasonWords.WORDS, wanted.seasonWords, "words for the seasons")
	is_equal(Commands.COMMANDS.filter(func(one: Dictionary) -> bool: return not one.name in NEW).map(func(one: Dictionary) -> Array: return [one.name, one.short, Commands.usage_of(one), one.about]), wanted.usage, "all commands")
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

# What only this one has: emotes, lights, floaties, answers, and hugs by name
func own_ones() -> void:
	var others := [{ id = "1", name = "Mo" }, { id = "2", name = "Mochi" }]
	var menu := Commands.NOBODY.merged({ inMenu = true }, true)
	var answers := Commands.NOBODY.merged({ last = others[1] }, true)
	var names := func(typed: String, circle := Commands.NOBODY) -> Array:
		return Commands.suggest(typed, others, circle).map(func(way: Dictionary) -> String: return way.command.name if way.kind == "command" else way.word if way.has("word") else way.someone.name)
	var sorted := func(words: Array) -> Array:
		var all := words.map(func(word: Variant) -> String: return str(word))
		all.sort()
		return all
	is_equal(sorted.call(Commands.EMOTE_WORDS.keys()), sorted.call(Looks.EMOTES), "a command for each emote")
	is_equal(sorted.call(Commands.DANCE_WORDS.keys()), sorted.call(Protocol.DANCE_MOVES), "and a word for each dance")
	var taken := Commands.ALIASES.keys()
	for one in Commands.COMMANDS: taken.append_array([one.name, one.short] if one.short else [one.name])
	for one: String in Commands.EMOTE_WORDS: is_true(not one in taken, "/%s is only an emote" % one)
	for one: String in Commands.EMOTE_WORDS:
		is_equal(Commands.read("/" + one, others), { name = "emote", emote = one, move = "" }, "/" + one)
		is_equal(Commands.read("/emote " + one.to_upper(), others), { name = "emote", emote = one, move = "" }, "/emote " + one)
	for typed: String in ["/dance disco", "/emote dance disco", "/Dance  Disco "]: is_equal(Commands.read(typed, others), { name = "emote", emote = "dance", move = "disco" }, typed)
	is_equal(Commands.read("/dance paws up", others).move, "arms", "as on the wheel")
	for typed: String in ["/emote", "/emote nope", "/dance waltz", "/wave you", "/nope"]: is_true(Commands.read(typed, others).has("error"), typed + " says what there is")
	is_equal(Commands.read("/wave", others, menu), { error = Commands.AT_CAMP }, "nobody waves in the menu")
	for typed: String in ["/light", "/lantern", "/torch", "/lamp", "/LAMP"]: is_equal(Commands.read(typed, others), { name = "light" }, typed)
	for one: String in Commands.ALONE_WORDS: if not one in Commands.STAFF: is_equal(Commands.read("/" + one, others), { name = one }, "/" + one)
	for one in Commands.COMMANDS: is_equal(one.name in Commands.ALONE_WORDS, not one.needs and not one.name in ["friend", "party"], "whether there's more to say for /" + one.name)
	for alias: String in Commands.ALIASES: is_equal(Commands.read("/" + alias, others), { name = Commands.ALIASES[alias] }, "/" + alias)
	is_equal(Commands.read("/me  looks at @Mo ", others), { name = "me", text = "looks at @Mo" }, "what someone does")
	is_true(Commands.read("/me", others).has("error"), "but not nothing")
	is_equal(Commands.FOOD_WORDS.keys(), Cooking.FOODS, "a word for each food")
	is_equal(Commands.read("/cook Corn", others), { name = "cook", food = "corn" }, "a food")
	for typed: String in ["/cook", "/cook boot"]: is_true(Commands.read(typed, others).has("error"), typed + " says what there is")
	is_equal(names.call("/cook m"), ["marshmallow", "mushroom"], "foods after their command")
	is_equal(names.call("/cook m", menu), [], "but not in the menu")
	for typed: String in ["/volume @Mochi 50", "/volume mochi 50%", "/volume @Mochi  52 %"]: is_equal(Commands.read(typed, others), { name = "volume", to = others[1], percent = 50 }, typed)
	is_equal(Commands.read("/volume @Mo", others), { name = "volume", to = others[0], percent = null }, "how loud someone is")
	is_equal([Commands.read("/volume Mo 0", others).percent, Commands.read("/volume Mo 200", others).percent], [0, 200], "as quiet and as loud as it gets")
	for typed: String in ["/volume", "/volume 50", "/volume @Mo 201", "/volume @Mo -5", "/volume @Mo loud", "/volume @Mo 5 5"]: is_true(Commands.read(typed, others).has("error"), typed + " doesn't work")
	is_equal(names.call("/volume @m"), ["Mo", "Mochi"], "whose volume")
	for typed: String in ["/camp bcd-fgh", "/camp BCDFGH"]:
		is_equal(Commands.read(typed, others), { name = "camp", code = "BCDFGH" }, typed)
		is_equal(Commands.read(typed, others, menu), { name = "camp", code = "BCDFGH" }, typed + " in the menu")
	is_equal(Commands.read("/camp", others), { name = "camp", code = "" }, "which camp it is")
	is_equal([Commands.is_question("/camp"), Commands.is_question("/camp BCDFGH")], [true, false], "is a question")
	is_true(Commands.read("/camp", others, menu).has("error") and Commands.read("/camp nope", others).has("error"), "no camp")
	is_equal(names.call("/camp", Commands.NOBODY.merged({ owns = true }, true)), ["camp", "camp-moderator"], "the short one comes first")
	is_equal(Commands.read("/floatie", others), { name = "floatie" }, "a floatie")
	is_equal(Commands.read("/hug @mochi", others), { name = "hug", to = others[1] }, "a hug")
	is_equal(Commands.read("/pat Mo", others), { name = "pat", to = others[0] }, "a pat")
	is_true(Commands.read("/hug", others).has("error"), "a hug for nobody")
	for typed: String in ["/r hi there", "/reply hi there"]: is_equal(Commands.read(typed, others, answers), { name = "whisper", to = others[1], text = "hi there" }, typed)
	is_true(Commands.read("/r hi", others).has("error"), "nobody whispered")
	is_equal(names.call("/r ", answers), ["Mochi"], "who gets the answer")
	is_equal(names.call("/r", answers)[0], "reply", "the short one comes first")
	is_equal(names.call("/wa"), ["wave"], "an emote")
	is_equal(names.call("/wa", menu), [], "but not in the menu")
	is_true(not "wave" in names.call("/"), "not all of them at once")
	for typed: String in ["/lan", "/to", "/lamp"]: is_equal(names.call(typed), ["light"], typed)
	is_equal(names.call("/dance d"), ["disco"], "a dance")
	is_equal(names.call("/emote gr"), ["grumpy"], "an emote after its command")
	is_equal(names.call("/hug mo"), ["Mo", "Mochi"], "whom to hug")
	var light: Dictionary = Commands.COMMANDS.filter(func(one: Dictionary) -> bool: return one.name == "light")[0]
	is_equal([Commands.is_whole(light, "/lamp "), Commands.is_whole(light, "/lam")], [true, false], "Enter sends it once it's all there")

func line(from: String, title := "") -> Dictionary:
	return { key = 0, from = { name = from, player = from, look = {} } if from else {}, who = {}, title = title, parts = [], tone = "" }

func sizes(lines: Array) -> Array: return ChatGroups.group(lines).map(func(group: Dictionary) -> int: return group.lines.size())
