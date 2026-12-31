extends "res://tests/checks.gd"
# What is typed into the chat, against what the first Pawfire made of it, and what belongs together there

# Those that the first Pawfire didn't have
const NEW: Array[String] = ["reply", "emote", "pat", "hug", "light", "floatie", "volume", "camp", "invite", "me", "afk", "roll", "flip", "snowball", "cook", "map", "players", "photo"]

# Those that go on after a name, and those that nothing comes after
const GOES_ON: Array[String] = ["whisper", "msg", "message", "volume", "pat", "hug"]
const ALONE: Array[String] = ["players", "invite", "map", "respawn", "light", "floatie", "afk", "roll", "flip", "snowball", "photo", "fly", "vanish"]
# Those with a message, in which others can be named. Nobody is offered after others that aren't about anyone.
const MESSAGES: Array[String] = ["/w", "/whisper", "/pc", "/partychat", "/announce"]

# It showed all of them at once there, see help.gd
const HELP := "/help"

var begun_name := RegEx.create_from_string("(?is)^(/(friends?|p(?:arty)?)\\s+)@(.*)$")

func _who(others: Array, circle: Dictionary) -> Dictionary: return circle.merged({ here = others }, true)

# What a line asks for, in the words that the first Pawfire had for it
func _read(line: String, others: Array, circle := Circle.NOBODY) -> Dictionary:
	var asked := Commands.read(line, _who(others, circle))
	if not asked: return {}
	if asked.has("error"): return { error = _in_order(asked.error) }
	var words: PackedStringArray = asked.command.path.trim_prefix("/").split(" ")
	var told := { name = { reply = "whisper", gamerules = "rule" }.get(words[0], words[0]) }
	if asked.command in Commands.optional(): told = { name = "emote", emote = asked.command.name, move = "" }
	elif words.size() > 1: told.action = words[1]
	for value: String in asked: if not value in ["command", "called", "is_question"]: told[value] = asked[value]
	var nothing := { change = "" if told.name in ["weather", "season"] else {}, rule = "", code = "" }
	for value: String in nothing: if told.has(value) and told[value] == null: told[value] = nothing[value]
	return told

# Words to pick from are in another order by now
func _in_order(error: String) -> String:
	const WORDS := " with one of these: "
	if not WORDS in error: return error
	var words := error.get_slice(WORDS, 1).split(", ")
	words.sort()
	return error.get_slice(WORDS, 0) + WORDS + ", ".join(words)

func _ways(typed: String, others: Array, circle := Circle.NOBODY) -> Array:
	var who := _who(others, circle)
	return Commands.suggest(typed, who).map(func(way: Dictionary) -> Dictionary: return _way(way, typed, who))

func _way(way: Dictionary, typed: String, who: Dictionary) -> Dictionary:
	if way.has("writes"): return { kind = "to-party" } if way.writes == Command.PARTY else { kind = "whisper", someone = way.someone }
	if way.has("someone"):
		var before: String = way.line.strip_edges(false).trim_suffix("@" + way.someone.name)
		if way.get("is_mention"): return { kind = "mention", someone = way.someone, from = before.length(), whole = way.whole }
		return { kind = "person", command = before, someone = way.someone, whole = way.whole }
	if way.title.begins_with("/"):
		var word: String = way.title.trim_prefix("/")
		if Commands.all().any(func(one: Command) -> bool: return one.name == word): return { kind = "command", command = word }
		return { kind = "emote", word = word, about = way.about }
	var command := Commands.in_line(typed, who).name
	var rule: String = way.line.get_slice(" ", 1)
	for one in GameRules.RULE_NAMES: if one.to_lower() == rule.to_lower(): rule = one
	if command == "gamerules": return { kind = "rule", rule = way.title } if rule == way.title else { kind = "value", rule = rule, value = way.title }
	for place: Array in Zones.PLACES: if command == "time" and place[0] == way.title: return { kind = "zone", place = place[0], zone = place[1] }
	return { kind = { cook = "food" }.get(command, command), word = way.title, about = way.about }

func run() -> void:
	own_ones()
	documented()
	var wanted: Dictionary = kept("commands")
	for one: Dictionary in wanted.told: for circle_number: int in one.circles:
		if one.line.to_lower().get_slice(" ", 0) == HELP: continue
		var circle := Circle.NOBODY.merged(wanted.circles[circle_number], true)
		var read := _read(one.line, wanted.others, circle)
		if one.read != null and one.read.has("error"): one.read.error = _in_order(one.read.error)
		# A name where the first Pawfire wanted a word, see `own_ones`
		var is_short: bool = one.read != null and str(one.read.get("error", "")).begins_with("Try /") and not read == one.read \
			and _is_name(Commands.slash.search(one.line).get_string(3), wanted.others + circle.asking + circle.invites + circle.elsewhere)
		# There it did something to whoever has the first of the words, see `gone_ones`
		var is_longer: bool = one.read != null and one.read.has("to") and not one.read.name in GOES_ON and _goes_on(one.line.to_lower().strip_edges(), one.read.to.name.to_lower())
		if is_longer: is_true(read.has("error"), "'%s' is nobody's name" % one.line)
		elif one.read != null and not is_short: is_equal(read, one.read, "reads '%s' in circle %s" % [one.line, circle_number])
		var ways := _ways(one.line, wanted.others, circle).filter(func(way: Dictionary) -> bool: return way.kind != "emote" and not (way.kind == "command" and way.command in NEW))
		var has_message: bool = one.line.get_slice(" ", 0).to_lower() in MESSAGES and not (read.has("error") and "whisper".begins_with(one.line.trim_prefix("/").left(1).to_lower()))
		if one.line.begins_with("/") and not has_message: one.ways = one.ways.filter(func(way: Dictionary) -> bool: return way.kind != "mention")
		# Nor after what doesn't work there, or isn't there for them
		if " " in one.line and (read.get("error", "") == Commands.AT_CAMP or read.get("error", "").begins_with("There is no")): one.ways = []
		# /stuck is another name of /respawn, which the first Pawfire didn't look for
		if one.line == "/st": one.ways = [] if circle.inMenu else [{ kind = "command", command = "respawn" }]
		if one.ways and one.ways.all(func(way: Dictionary) -> bool: return way.kind == "command"): for all: Array in [ways, one.ways]: all.sort_custom(func(way: Dictionary, other: Dictionary) -> bool: return way.command < other.command)
		# Whom a name alone can be about is wider than whom a message can mention
		if not begun_name.search(one.line): is_equal(ways, one.ways, "suggests for '%s' in circle %s" % [one.line, circle_number])
		is_equal(_readers(one.line, circle), one.readers, "readers for '%s'" % one.line)
		if read.get("error", "") != Commands.AT_CAMP: is_equal(Commands.is_question(one.line, _who(wanted.others, circle)), one.question, "question '%s'" % one.line)
	for one: Array in wanted.texts: is_equal(Mentions.split(one[0], wanted.others), one[1], "names in '%s'" % one[0])
	for one: Array in wanted.about: is_equal(Mentions.with_name(one[0], one[1]), one[2], "name in '%s'" % one[0])
	is_equal(SeasonWords.WORDS, wanted.seasonWords, "words for the seasons")
	var there := Commands.all().filter(func(one: Command) -> bool: return not one.name in NEW)
	is_equal(there.size(), wanted.usage.size(), "as many commands")
	for one: Array in wanted.usage:
		var command: Command = there[there.find_custom(func(other: Command) -> bool: return other.name == one[0])]
		if command.path != HELP: is_equal([command.name, command.also[0] if command.also and one[1] else "", command.usage(), command.about], one, "/" + one[0])
	for rule: String in wanted.rules:
		var values: Dictionary = RuleWords.RULES[rule].values
		is_equal([RuleWords.RULES[rule].about, values.keys(), values.values()], [wanted.rules[rule].about, wanted.rules[rule].values.map(func(one: Array) -> String: return one[0]), wanted.rules[rule].values.map(func(one: Array) -> String: return one[1])], "rule " + rule)
	for one: Array in wanted.history.edits: is_equal(HistoryWords.edit(one[0]), one[1], "says %s" % one[0])
	for one: Array in wanted.history.camp: is_equal(HistoryWords.camp_event(one[0]), one[1], "says %s" % one[0])
	for one: Array in wanted.history.staff: is_equal(HistoryWords.staff_event(one[0]), one[1], "says %s" % one[0])
	is_true(_read("/seed new", []).seed >= 0, "a new island")
	is_equal(TimeOption.times.here.change.zone, DeviceZone.find(), "the zone of this device")

	is_equal(sizes([line("Mochi"), line("Mochi"), line("Biscuit"), line("Mochi")]), [2, 1, 1], "what someone writes in one go stays together")
	is_equal(sizes([line("Mochi"), line("Mochi", "whispers to you"), line("Mochi")]), [1, 1, 1], "a whisper is apart")
	is_equal(sizes([line(""), line(""), line("Mochi")]), [1, 1, 1], "everything the game says is for itself")

func _readers(typed: String, circle: Dictionary) -> Array: return Commands.suggest_readers(typed, circle).map(func(way: Dictionary) -> Dictionary: return _way(way, typed, circle))

func _is_name(typed: String, people: Array) -> bool: return typed.begins_with("@") or not Mentions.name_at_start(typed, people).is_empty()

func _goes_on(typed: String, name: String) -> bool: return name in typed and not typed.ends_with(name)

# What only this one has: emotes, lights, floaties, answers, and hugs by name
func own_ones() -> void:
	var others := [{ id = "1", name = "Mo" }, { id = "2", name = "Mochi" }]
	var menu := Circle.NOBODY.merged({ inMenu = true }, true)
	var answers := Circle.NOBODY.merged({ last = others[1] }, true)
	var names := func(typed: String, circle := Circle.NOBODY) -> Array:
		return _ways(typed, others, circle).map(func(way: Dictionary) -> String: return way.command if way.kind == "command" else way.word if way.has("word") else way.someone.name)
	var sorted := func(words: Array) -> Array:
		var all := words.map(func(word: Variant) -> String: return str(word))
		all.sort()
		return all
	is_equal(sorted.call(FunCommands.EMOTES.keys() + ["dance"]), sorted.call(Looks.EMOTES), "a command for each emote")
	is_equal(sorted.call(FunCommands.DANCES.keys()), sorted.call(Protocol.DANCE_MOVES), "and a word for each dance")
	var taken := []
	for one in Commands.all():
		is_true(not "a dice" in one.about, "/%s: one of them is a die" % one.name)
		taken.append_array([one.name] + one.also)
	for one in Commands.optional(): is_true(not one.name in taken, "/%s is only an emote" % one.name)
	for i in taken.size(): is_true(taken.find(taken[i]) == i, "/%s is only one command" % taken[i])
	for one in Commands.optional().map(func(command: Command) -> String: return command.name):
		is_equal(_read("/" + one, others), { name = "emote", emote = one, move = "" }, "/" + one)
		is_equal(_read("/emote " + one.to_upper(), others), { name = "emote", emote = one, move = "" }, "/emote " + one)
	for typed: String in ["/dance disco", "/emote dance disco", "/Dance  Disco "]: is_equal(_read(typed, others), { name = "emote", emote = "dance", move = "disco" }, typed)
	is_equal(_read("/dance paws up", others).move, "arms", "as on the wheel")
	for typed: String in ["/emote", "/emote nope", "/dance waltz", "/wave you", "/nope"]: is_true(_read(typed, others).has("error"), typed + " says what there is")
	is_equal(_read("/wave", others, menu), { error = Commands.AT_CAMP }, "nobody waves in the menu")
	for typed: String in ["/light", "/lantern", "/torch", "/lamp", "/LAMP"]: is_equal(_read(typed, others), { name = "light" }, typed)
	var staff := Circle.NOBODY.merged({ staff = "developer" }, true)
	for one: String in ALONE: is_equal(_read("/" + one, others, staff), { name = one }, "/" + one)
	for one in Commands.all():
		is_equal(one.is_whole(), one.name in ALONE, "whether there's more to say for /" + one.name)
		for alias: String in one.also: is_equal(_without_called(_read("/" + alias, others)), _without_called(_read("/" + one.name, others)), "/" + alias)
	whispers(others)
	is_equal(_read("/me  looks at @Mo ", others), { name = "me", text = "looks at @Mo" }, "what someone does")
	is_true(_read("/me", others).has("error"), "but not nothing")
	is_equal(FunCommands.FOODS.keys(), Cooking.FOODS, "a word for each food")
	is_equal(_read("/cook Corn", others), { name = "cook", food = "corn" }, "a food")
	for typed: String in ["/cook", "/cook boot"]: is_true(_read(typed, others).has("error"), typed + " says what there is")
	is_equal(names.call("/cook m"), ["marshmallow", "mushroom"], "foods after their command")
	is_equal(names.call("/cook m", menu), [], "but not in the menu")
	for typed: String in ["/volume @Mochi 50", "/volume mochi 50%", "/volume @Mochi  52 %"]: is_equal(_read(typed, others), { name = "volume", to = others[1], percent = 50 }, typed)
	is_equal(_read("/volume @Mo", others), { name = "volume", to = others[0], percent = null }, "how loud someone is")
	is_equal([_read("/volume Mo 0", others).percent, _read("/volume Mo 200", others).percent], [0, 200], "as quiet and as loud as it gets")
	for typed: String in ["/volume", "/volume 50", "/volume @Mo 201", "/volume @Mo -5", "/volume @Mo loud", "/volume @Mo 5 5"]: is_true(_read(typed, others).has("error"), typed + " doesn't work")
	is_equal(names.call("/volume @m"), ["Mo", "Mochi"], "whose volume")
	for typed: String in ["/camp bcd-fgh", "/camp BCDFGH"]:
		is_equal(_read(typed, others), { name = "camp", code = "BCDFGH" }, typed)
		is_equal(_read(typed, others, menu), { name = "camp", code = "BCDFGH" }, typed + " in the menu")
	is_equal(_read("/camp", others), { name = "camp", code = "" }, "which camp it is")
	is_equal([Commands.is_question("/camp", Circle.NOBODY), Commands.is_question("/camp BCDFGH", Circle.NOBODY)], [true, false], "is a question")
	is_true(_read("/camp", others, menu).has("error") and _read("/camp nope", others).has("error"), "no camp")
	is_equal(names.call("/camp", Circle.NOBODY.merged({ owns = true }, true)), ["camp", "camp-moderator"], "the short one comes first")
	is_equal(_read("/floatie", others), { name = "floatie" }, "a floatie")
	is_equal(_read("/hug @mochi", others), { name = "hug", to = others[1] }, "a hug")
	is_equal(_read("/pat Mo", others), { name = "pat", to = others[0] }, "a pat")
	is_true(_read("/hug", others).has("error"), "a hug for nobody")
	only_names(others)
	same_names()
	parties()
	for typed: String in ["/r hi there", "/reply hi there"]: is_equal(_read(typed, others, answers), { name = "whisper", to = others[1], text = "hi there" }, typed)
	is_true(_read("/r hi", others).has("error"), "nobody whispered")
	is_equal(names.call("/r ", answers), ["Mochi"], "who gets the answer")
	is_equal(names.call("/r", answers)[0], "reply", "the short one comes first")
	is_equal(names.call("/wa"), ["wave"], "an emote")
	is_equal(names.call("/wa", menu), [], "but not in the menu")
	is_true(not "wave" in names.call("/"), "not all of them at once")
	for typed: String in ["/lan", "/to", "/lamp"]: is_equal(names.call(typed), ["light"], typed)
	is_equal(names.call("/dance d"), ["disco"], "a dance")
	is_equal(names.call("/emote gr"), ["grumpy"], "an emote after its command")
	is_equal(names.call("/hug mo"), ["Mo", "Mochi"], "whom to hug")
	is_equal([Commands.is_whole("/lamp ", Circle.NOBODY), Commands.is_whole("/lam", Circle.NOBODY)], [true, false], "Enter sends it once it's all there")

# How it was typed is only in what's said about mistakes
func _without_called(read: Dictionary) -> Dictionary: return { error = "" } if read.has("error") else read

# However it's called, it finds the same people, and takes nothing away from what begins the same
func whispers(others: Array) -> void:
	var names := func(typed: String, circle := Circle.NOBODY) -> Array:
		return _ways(typed, others, circle).map(func(way: Dictionary) -> String: return way.command if way.kind == "command" else way.word)
	var moss := { id = "f4", name = "Moss", friend = "f4" }
	var elsewhere := Circle.NOBODY.merged({ elsewhere = [moss] }, true)
	var menu := elsewhere.merged({ inMenu = true }, true)
	for alias: String in ["msg", "tell", "dm", "message"]:
		for typed: String in ["/%s @Mochi  psst", "/%s mochi psst"]: is_equal(_read(typed % alias, others), { name = "whisper", to = others[1], text = "psst" }, typed % alias)
		for circle: Dictionary in [elsewhere, menu]: is_equal(_read("/%s Moss psst" % alias, others, circle).get("to"), moss, "/%s to a friend elsewhere" % alias)
		for typed: String in ["/%s", "/%s ", "/%s nobody hi", "/%s@Mochi hi"]: is_true(_read(typed % alias, others).has("error"), "'%s' is for nobody" % (typed % alias))
		for typed: String in ["/%s ", "/%s @", "/%s Mo", "/%s @Moss"]: is_equal(_ways(typed % alias, others, elsewhere), _ways(typed % "w", others, elsewhere), "whom '%s' is for" % (typed % alias))
		is_equal(names.call("/" + alias), ["whisper"], "/" + alias)
	is_equal([names.call("/me"), names.call("/m", menu)], [["me", "whisper"], ["whisper"]], "/me is there first")
	for typed: String in ["/m", "/t", "/d"]: is_equal([names.call(typed)[0] != "whisper", "whisper" in names.call(typed)], [true, true], typed + " begins with others")
	var whisper := Commands.all()[0]
	is_equal([HelpOption._of_command(whisper, "").also, Commands.is_whole("/msg", Circle.NOBODY)], ["/w /msg", false], "its other names")

# A name alone is enough to ask someone, or to say yes to them
func only_names(others: Array) -> void:
	var cy := { id = "3", name = "Cy" }
	var asked := Circle.NOBODY.merged({ asking = [cy], invites = [cy] }, true)
	for typed: String in ["@Mochi", "Mochi", "@mochi "]:
		is_equal(_read("/friend " + typed, others), { name = "friend", action = "add", to = others[1] }, "/friend " + typed)
		is_equal(_read("/party " + typed, others), { name = "party", action = "invite", to = others[1] }, "/party " + typed)
	is_equal(_read("/friend @Cy", others, asked), { name = "friend", action = "accept", to = cy }, "yes to a friend")
	is_equal(_read("/party @Cy", others, asked), { name = "party", action = "join", to = cy }, "yes to a party")
	for role: String in ["leader", "member"]:
		var inside := asked.merged({ role = role }, true)
		is_equal(_read("/party @Cy", others, inside), { error = "Cy invites you to their party, but you're in one already. /party join @Cy switches to it" }, "nobody leaves their party by accident, as its " + role)
		is_equal(_read("/party join @Cy", others, inside), { name = "party", action = "join", to = cy }, "only if they say so")
		is_equal(_read("/party @Mochi", others, inside), { name = "party", action = "invite", to = others[1] }, "others are still asked to come")
	is_equal(_read("/friend @Nobody", others), { error = "Nobody else here has that name" }, "/friend and nobody's name")
	is_equal(_read("/party @Nobody", others), { error = PeopleCommands.NO_FRIEND }, "/party and nobody's name")
	is_true(_read("/friend nope", others).error.begins_with("Try /friend"), "neither a word nor a name")
	var moss := { id = "f4", name = "Moss", friend = "f4" }
	var ways := func(typed: String, circle: Dictionary) -> Array:
		return _ways(typed, others, circle).map(func(way: Dictionary) -> Array: return [way.kind, way.get("command"), way.someone])
	asked.elsewhere = [moss]
	is_equal(ways.call("/friend @", asked), [cy, others[0], others[1]].map(func(one: Dictionary) -> Array: return ["person", "/friend ", one]), "whom /friend can be about")
	is_equal(ways.call("/p @", asked), [cy, others[0], others[1], moss].map(func(one: Dictionary) -> Array: return ["person", "/p ", one]), "and /party, also friends elsewhere")
	is_equal(_read("/party @Moss", others, asked).to, moss, "who can be asked by name")

# Whoever leads has nobody to go to
func parties() -> void:
	for role: String in ["", "member", "leader"]:
		for in_menu: bool in [false, true]:
			var words := _ways("/party ", [], Circle.NOBODY.merged({ role = role, inMenu = in_menu }, true)).map(func(way: Dictionary) -> String: return way.word)
			is_equal(["go" in words, "warp" in words], [role == "member", role == "leader" and not in_menu], "who goes and who calls, as '%s'%s" % [role, " in the menu" if in_menu else ""])

# It's never up to chance who of them is blocked
func same_names() -> void:
	var others := [{ id = "1", name = "Mochi" }, { id = "2", name = "mochi" }, { id = "3", name = "Mo" }]
	for typed: String in ["/block @Mochi", "/w @Mochi psst", "/msg @Mochi psst", "/tell @Mochi psst", "/dm @Mochi psst", "/message @Mochi psst", "/friend @Mochi", "/party invite @mochi", "/volume @Mochi 50"]:
		is_equal(_read(typed, others), { error = "There is more than one Mochi. Type @ and pick the right one from the list" }, typed)
		is_equal(_read(typed, others, Circle.NOBODY.merged({ meant = others[1] }, true)).get("to"), others[1], typed + " for the one who was picked")
	is_equal(_read("/block @Mo", others).get("to"), others[2], "a name that only begins the same")
	one_of_them_asked()
	gone_ones()

# If the one who is meant leaves, it's nobody else
func gone_ones() -> void:
	var bee := { id = "p1", name = "Bee" }
	var two := { id = "p2", name = "Bee Two" }
	var staff := Circle.NOBODY.merged({ staff = "moderator", owns = true }, true)
	var lines: Array[String] = ["/friend", "/friend add", "/party", "/party invite", "/party join", "/whisper", "/msg", "/message"]
	for one in ["mute", "unmute", "volume", "block", "report", "camp-moderator", "goto", "bring", "moderate", "pat", "hug"]: lines.append("/" + one)
	for line in lines:
		is_equal(_read(line + " @Bee", [bee], staff.merged({ meant = { id = "p3", name = "Bee" } }, true)), { error = "Bee isn't there anymore" }, line + " for another one of that name")
		is_equal(_read(line + " @Bee Two", [bee], staff.merged({ meant = two }, true)), { error = "Bee Two isn't there anymore" }, line + " for one with a longer name")
		is_equal(_read(line + " @Bee", [bee], staff.merged({ meant = { name = "Bee" } }, true)), { error = "There is more than one Bee. Type @ and pick the right one from the list" }, line + " when nobody was picked of two")
		is_equal(_read(line + " @Bee", [bee], staff.merged({ meant = two }, true)).get("to"), bee, line + " for someone else after all")
		if line.trim_prefix("/") in GOES_ON: continue
		for rest: String in [" Two", " <3", "!", " 🦊"]: is_equal(_read(line + " @Bee" + rest, [bee], staff), { error = "Write only the name after " + line }, line + " for what may be another name")
	for line: String in ["/mute @Mo 🦊", "/block @Mo!", "/party @Mo 🦊"]:
		is_equal(_read(line, [{ id = "p4", name = "Mo" }]), { error = "Write only the name after " + line.get_slice(" ", 0) }, line + " isn't for Mo")
	for line: String in ["/pat @Bee <3", "/hug @Bee <3", "/hug @Bee hey"]: is_equal(_read(line, [bee]).get("to"), bee, line + " does no harm")
	for way: Array in [["/party kick", "party"], ["/party promote", "party"], ["/party decline", "invites"], ["/friend remove", "friends"], ["/friend accept", "asking"], ["/unblock", "blocked"]]:
		is_equal(_read(way[0] + " @Bee", [], staff.merged({ way[1]: [bee], "meant": { id = "p3", name = "Bee" } }, true)), { error = "Bee isn't there anymore" }, way[0] + " for another one of that name")
	is_equal(_read("/block @Bee", [bee], staff.merged({ meant = { id = "f1", name = "Bee", player = "p1" } }, true)).to, bee, "the same one by another id")

# A yes is only for the one who asked, whatever the other one is called
func one_of_them_asked() -> void:
	var asker := { id = "p1", name = "Bee", friend = "f1" }
	var other := { id = "p2", name = "Bee" }
	var asking := { id = "f1", name = "Bee", player = "p1" }
	var invite := { id = "a party", name = "Bee", player = "p1", friend = "f1" }
	var asked := Circle.NOBODY.merged({ asking = [asking], invites = [invite] }, true)
	for way: Array in [["friend", "accept", asking, "add"], ["party", "join", invite, "invite"]]:
		var line := "/%s @Bee" % way[0]
		is_true(_read(line, [asker, other], asked).get("error", "").begins_with("There is more than one Bee"), line + " asks which one")
		for one: Array in [[way[2], way[1], way[2]], [asker, way[1], way[2]], [other, way[3], other]]:
			is_equal(_read(line, [asker, other], asked.merged({ meant = one[0] }, true)), { name = way[0], action = one[1], to = one[2] }, "%s for %s" % [line, one[0]])
		is_equal(_read(line, [asker], asked), { name = way[0], action = way[1], to = way[2] }, line + " with only one of them")
	is_equal(_people("/party join @", [asker, other], asked), [invite, other], "nobody is there twice, nor missing")
	# Once the one who asks is at another camp
	invite.player = null
	is_equal(_people("/party join @", [other], asked.merged({ elsewhere = [{ id = "f1", name = "Bee", friend = "f1" }] }, true)), [invite, other], "also from elsewhere")
	# Older servers only say what they are called
	is_equal(_people("/party join @", [asker], asked.merged({ invites = [{ id = "a party", name = "Bee" }] }, true)).size(), 1, "nor twice with an older server")

# What docs/development.md says a new command looks like is one that works
func documented() -> void:
	const DOCS := "res://../../docs/development.md"
	var text := FileAccess.get_file_as_string(ProjectSettings.globalize_path(DOCS))
	var example := text.get_slice("## Commands in the chat", 1).get_slice("```gdscript\n", 1).get_slice("```", 0).strip_edges().trim_suffix(",")
	is_true(example.begins_with("Command.new("), "the example is there")
	var script := GDScript.new()
	script.source_code = "extends RefCounted\nstatic func _tell_volume(_asked: Dictionary) -> void: pass\nstatic func _set_volume(_asked: Dictionary) -> void: pass\nstatic func made() -> Command: return " + example
	is_equal(script.reload(), OK, "it's right as it stands there")
	var command: Command = script.call("made")
	var who := _who([{ id = "b", name = "Bee" }], Circle.NOBODY)
	var ways := [["@Bee 50", 50, false], ["@Bee", null, true]]
	for way: Array in ways:
		var asked := Commands._read(command, command.path, way[0], who)
		is_equal([asked.get("error"), asked.get("to", {}).get("id"), asked.get("percent"), asked.get("is_question")], [null, "b", way[1], way[2]], "'%s %s' does something" % [command.path, way[0]])

func _people(typed: String, others: Array, circle: Dictionary) -> Array: return _ways(typed, others, circle).map(func(way: Dictionary) -> Dictionary: return way.someone)

func line(from: String, title := "") -> Dictionary:
	return { key = 0, from = { name = from, player = from, look = {} } if from else {}, who = {}, title = title, parts = [], tone = "" }

func sizes(lines: Array) -> Array: return ChatGroups.group(lines).map(func(group: Dictionary) -> int: return group.lines.size())
