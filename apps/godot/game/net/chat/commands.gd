class_name Commands
# What can be typed into the chat after a slash, and what a line of it could become.
#
# Someone is { id, name, friend: the id of the friendship, for writing to them wherever they go, if they are a friend, member: their
# id in the player's party, if they are in it }.
# A circle is those the player has something to do with, wherever they are:
#   friends, asking, blocked
#   elsewhere: friends who are somewhere else
#   invites: those who want the player in their party
#   party: the others in it
#   role: what the player is in their party, "leader", "member" or nothing
#   staff: whether they look after the whole game, "moderator", "developer" or nothing
#   owns: whether the camp they are at is theirs
#   isPublic: whether anyone can join their party
#   inMenu: whether they aren't at a camp yet
#   meant: whom they picked for the line they write, as others may have the same name. Without an id, it isn't clear yet which one.
#   seen: whom they could pick while they wrote it, as some of them may have left

const NOBODY := { friends = [], asking = [], blocked = [], elsewhere = [], invites = [], party = [], role = "", staff = "", owns = false, isPublic = false, inMenu = false, last = {}, meant = {}, seen = [] }

# What can be done about friends
const FRIEND_WORDS := {
	add = "Asks someone at the camp",
	accept = "Says yes to someone who asks",
	decline = "Says no, without telling them",
	remove = "Ends it",
	list = "Who is online, and where",
}
# What can be done about parties
const PARTY_WORDS := {
	create = "Starts one",
	invite = "Asks someone here, or a friend",
	join = "Goes into someone's party",
	decline = "Says no to an invitation",
	leave = "You go on without them",
	public = "Anyone can join",
	private = "Only for those with an invite",
	go = "Takes you to the leader's camp",
	warp = "Brings everyone to your camp",
	promote = "Someone else leads",
	kick = "Takes someone out",
	disband = "Ends it for everyone",
	list = "Who is in it, and where",
}
# Those that aren't about anyone
const ALONE: Array[String] = ["create", "leave", "public", "private", "go", "warp", "disband", "list"]
# Other names for them
const PARTY_ALIASES := { accept = "join" }

# `needs` is what comes after it, `short` another name, and either may be empty. `also` is one of the ALIASES that many look for.
const COMMANDS: Array[Dictionary] = [
	{ name = "whisper", short = "w", also = "msg", needs = "@name message", about = "Only they can read it, and friends anywhere" },
	{ name = "reply", short = "r", needs = "message", about = "Answers whoever whispered to you last" },
	{ name = "friend", short = "friends", needs = "add @name", about = "Who is online, or adds and removes someone" },
	{ name = "party", short = "p", needs = "invite @name, go", about = "Stays together, across camps" },
	{ name = "partychat", short = "pc", needs = "message", about = "Only your party can read it" },
	{ name = "mute", short = "", needs = "@name", about = "You don't hear their voice" },
	{ name = "unmute", short = "", needs = "@name", about = "You hear them again" },
	{ name = "volume", short = "", needs = "@name 50", about = "How loud you hear them, from 0 to 200" },
	{ name = "block", short = "", needs = "@name", about = "They can't come to your camp or talk to you" },
	{ name = "unblock", short = "", needs = "@name", about = "Lets them again" },
	{ name = "report", short = "", needs = "@name", about = "Tells the game moderators about them" },
	{ name = "camp", short = "", needs = "code", about = "Which camp this is, or goes to another one" },
	{ name = "invite", short = "", needs = "", about = "Copies the link to this camp" },
	{ name = "camp-moderator", short = "", needs = "@name", about = "They help with this camp only, or not anymore" },
	{ name = "time", short = "", needs = "night, 18:30, Berlin", about = "What time it is, or changes it" },
	{ name = "weather", short = "", needs = "rain, aurora, stop, go", about = "What the weather is, or changes it" },
	{ name = "season", short = "", needs = "fall, winter, stop, go", about = "Which season it is, or changes it" },
	{ name = "gamerules", short = "gamerule", needs = "dayMinutes 40", about = "What changes by itself, and how fast" },
	{ name = "seed", short = "", needs = "new, 123456", about = "Which island this is, or goes to another one" },
	{ name = "respawn", short = "stuck", needs = "", about = "Takes you back to the fire" },
	{ name = "help", short = "", needs = "", about = "Shows this list" },
	{ name = "emote", short = "", needs = "wave, laugh, dance disco", about = "Also without it, such as /wave" },
	{ name = "pat", short = "", needs = "@name", about = "For someone close by" },
	{ name = "hug", short = "", needs = "@name", about = "Opens your arms for them, or hugs them back" },
	{ name = "light", short = "", needs = "", about = "Takes out your lantern or torch, or puts it away" },
	{ name = "floatie", short = "", needs = "", about = "Puts one on, or takes it off" },
	{ name = "me", short = "", needs = "looks at the stars", about = "Tells everyone here what you do" },
	{ name = "afk", short = "", needs = "", about = "Shows that you're away, until you move" },
	{ name = "roll", short = "", needs = "", about = "Rolls a die, for everyone to see" },
	{ name = "flip", short = "", needs = "", about = "Flips a coin, for everyone to see" },
	{ name = "snowball", short = "", needs = "", about = "Makes one, or throws it" },
	{ name = "cook", short = "", needs = "marshmallow, corn", about = "At a fire that burns" },
	{ name = "map", short = "", needs = "", about = "Shows the island" },
	{ name = "players", short = "", needs = "", about = "Shows who is here" },
	{ name = "photo", short = "", needs = "", about = "Hides everything for a picture" },
	{ name = "fly", short = "", needs = "", about = "Starts or stops flying" },
	{ name = "vanish", short = "", needs = "", about = "Nobody sees you, or everyone again" },
	{ name = "goto", short = "tp", needs = "@name", about = "Takes you to them" },
	{ name = "bring", short = "", needs = "@name", about = "Brings them to you" },
	{ name = "moderate", short = "", needs = "@name", about = "Warns, kicks or bans them from the whole game" },
	{ name = "announce", short = "", needs = "message", about = "Everyone who plays reads it" },
]
# Even more names for them
const ALIASES := { msg = "whisper", tell = "whisper", dm = "whisper", message = "whisper", lantern = "light", torch = "light", lamp = "light", away = "afk", dice = "roll", coin = "flip" }
# Every emote, which are commands of their own too, and what it does
const EMOTE_WORDS := {
	wave = "Says hello", bow = "Very polite", yes = "Nods", no = "Shakes your head", shrug = "Who knows", kiss = "Blows a kiss",
	cheer = "Hooray", laugh = "That was funny", love = "Your heart beats faster", shy = "Hides a little", gasp = "What a surprise", cry = "So sad", grumpy = "Not amused",
	dance = "A mix, or one move such as /dance disco", sit = "Takes a seat, or gets up", lie = "Lies down, or rolls over", sleep = "Good night, or good morning",
	stretch = "Long and slow",
}
const DANCE_WORDS := {
	sidestep = "From side to side", groove = "Nice and easy", kick = "Legs up", arms = "Paws up", disco = "Points at the stars", hips = "Swings them", twist = "Round and round",
}
# What they are called on the wheel
const DANCE_ALIASES := { kicks = "kick", paws = "arms" }
# Every food there is to cook, and what it's like
const FOOD_WORDS := { marshmallow = "Sweet, and gone in no time", bread = "Dough around a stick", sausage = "Hearty", corn = "Straight from the cob", mushroom = "From the forest" }
# Those only for who looks after the game, and the least it takes
const STAFF := { fly = "moderator", vanish = "moderator", goto = "moderator", bring = "moderator", moderate = "moderator", announce = "developer" }
# What works in the menu too, as it isn't about a camp
const ANYWHERE: Array[String] = ["whisper", "reply", "friend", "party", "partychat", "unblock", "camp", "help"]

# What can be said instead of an hour, and what it does. `here` is the time zone of the player.
static var times := {
	sunrise = { change = { hour = 6 }, about = "6:00" },
	day = { change = { hour = 12 }, about = "12:00" },
	sunset = { change = { hour = 19.5 }, about = "19:30" },
	night = { change = { hour = 23 }, about = "23:00" },
	here = { change = { zone = DeviceZone.find() }, about = "Your own time zone, for everyone" },
	stop = { change = { moves = false }, about = "It stays what it is" },
	go = { change = { moves = true }, about = "It goes on" },
}
# What the weather can be, and whether it changes by itself
const SKIES := {
	clear = "Sun, or stars",
	cloudy = "Mostly clouds",
	rain = "Better get into a tent",
	storm = "Rain and lightning",
	fog = "Can't see far",
	snow = "It settles on everything",
	blizzard = "Snow, and a storm that howls",
	aurora = "A clear night with northern lights",
	stop = "It stays what it is",
	go = "It comes and goes by itself",
}
# The same for the season
static var year := year_words()

const SWITCH := { on = "It changes by itself", off = "It stays what it is" }
# What each rule is about, and what it can be. Other numbers work too.
const RULES := {
	timeCycle = { about = "Whether time goes on", values = SWITCH },
	dayMinutes = { about = "How long a day takes", values = { "10": "Quick", "20": "The usual", "60": "An hour", "1440": "As long as a real one" } },
	weatherCycle = { about = "Whether the weather changes", values = SWITCH },
	weatherMinutes = { about = "How long weather lasts", values = { "2": "Quick", "5": "The usual", "20": "As long as a usual day" } },
	seasonCycle = { about = "Whether seasons change", values = SWITCH },
	seasonDays = {
		about = "How many days a season has",
		values = { "1": "A new one every day", "3": "Quick", "7": "A week at the camp", "calendar": "The same as outside" },
	},
	auroras = {
		about = "How often there are northern lights",
		values = { rare = "On some clear nights", always = "Every night, in any weather", never = "None at all" },
	},
}
# How long a day, weather and a season can take, as the menu calls it, and what a day of real time is there
const DAY_NAMES := { "never": "Stopped", "10": "10 min", "20": "20 min", "40": "40 min", "60": "1 hour", "real": "Real time" }
const SPELL_NAMES := { "never": "Never", "2": "2 min", "5": "5 min", "20": "20 min" }
const YEAR_NAMES := { "never": "Never", "calendar": "Calendar", "1": "1 day", "3": "3 days", "7": "7 days" }
const REAL_DAY := 1440
const RULE_WORDS := { "on": true, "true": true, "off": false, "false": false, "calendar": null }

# The commands that are all there is to say
const ALONE_WORDS: Array[String] = ["help", "respawn", "fly", "vanish", "light", "floatie", "invite", "afk", "roll", "flip", "snowball", "map", "players", "photo"]

# The commands with more to say after a name, and those that do no harm
const GOES_ON: Array[String] = ["whisper", "volume", "pat", "hug"]

const AT_CAMP := "That only works at a camp"
const GONE := "%s isn't there anymore"
const NOBODY_HERE := "Nobody here and no friend of yours has that name"

static var number := RegEx.create_from_string("^[+-]?(\\d+\\.?\\d*|\\.\\d+)$")
static var digits := RegEx.create_from_string("^\\d+$")
static var clock := RegEx.create_from_string("^(\\d{1,2})(?::(\\d{2}))?$")
static var slash := RegEx.create_from_string("(?s)^\\s*/(\\S*)\\s*(.*)$")
static var word_and_name := RegEx.create_from_string("(?s)^(\\S*)\\s*@?(.*)$")
static var question := RegEx.create_from_string("(?i)^/(time|weather|season|seed|camp|gamerules?|friends?|p(?:arty)?)\\s*(\\w*)\\s*$")
static var begun_command := RegEx.create_from_string("^/([\\p{L}-]*)$")
static var begun_place := RegEx.create_from_string("(?i)^/time\\s+(\\p{L}[\\p{L} '-]*)$")
static var begun_change := RegEx.create_from_string("(?i)^/(time|weather|season)\\s+(\\p{L}*)$")
static var begun_rule := RegEx.create_from_string("(?i)^/gamerules?\\s+(\\p{L}*)(?:\\s+(\\w*))?$")
static var begun_friend := RegEx.create_from_string("(?i)^/friends?\\s+(\\p{L}*)$")
static var begun_party := RegEx.create_from_string("(?i)^/p(?:arty)?\\s+(\\p{L}*)$")
static var begun_member := RegEx.create_from_string("(?is)^(/p(?:arty)?\\s+(invite|join|accept|decline|promote|kick)\\s+)@?(.*)$")
static var begun_person := RegEx.create_from_string("(?is)^(/friends?\\s+(add|accept|decline|remove)\\s+|/(block|unblock|mute|unmute|volume|report|camp-moderator|goto|tp|bring|moderate|pat|hug)\\s+)@?(.*)$")
static var begun_name := RegEx.create_from_string("(?is)^(/(friends?|p(?:arty)?)\\s+)@(.*)$")
static var begun_reply := RegEx.create_from_string("(?i)^/r(?:eply)?\\s+$")
static var begun_emote := RegEx.create_from_string("(?i)^/emote\\s+(\\p{L}*)$")
static var begun_food := RegEx.create_from_string("(?i)^/cook\\s+(\\p{L}*)$")
static var percent := RegEx.create_from_string("^(\\d{1,3})\\s*%?$")
static var begun_dance := RegEx.create_from_string("(?i)^/(?:emote\\s+)?dance\\s+(\\p{L}*)$")
static var begun_whisper := RegEx.create_from_string("(?is)^/(?:w|whisper|msg|tell|dm|message)\\s+@?(.*)$")
static var begun_message := RegEx.create_from_string("(?i)^/(?:(?:w|whisper|msg|tell|dm|message)(\\s+@?)|(?:r|reply|pc|partychat)(?=\\s))")
static var begun_mention := RegEx.create_from_string("(?<!\\S)@[^@]*$")

static func year_words() -> Dictionary:
	var words := {}
	for season in Season.SEASONS: words[season] = SeasonWords.WORDS[season].about
	return words.merged({ stop = "It stays what it is", go = "It changes by itself" })

# All that someone can use
static func commands_for(staff: String, in_menu: bool, owns: bool) -> Array[Dictionary]:
	return COMMANDS.filter(func(command: Dictionary) -> bool:
		var least: String = STAFF.get(command.name, "")
		if in_menu and not command.name in ANYWHERE: return false
		# Only at a camp of their own, whoever they are in the game
		if command.name == "camp-moderator": return owns
		return not least or staff == "developer" or staff == least)

# Whether a command goes by that name
static func is_called(command: Dictionary, typed: String) -> bool:
	return typed != "" and (typed in [command.name, command.short] or ALIASES.get(typed) == command.name)

# Whether a line is for someone, or for the party, whether that worked or not
static func is_private(line: String) -> bool: return begun_message.search(line.strip_edges(true, false)) != null

# Whether a line answers whoever whispered last
static func is_reply(line: String) -> bool:
	var found := slash.search(line)
	return found != null and COMMANDS.any(func(command: Dictionary) -> bool: return command.name == "reply" and is_called(command, found.get_string(1).to_lower()))

# Whether a line is all there is to say for a command
static func is_whole(command: Dictionary, line: String) -> bool:
	return not command.needs and is_called(command, line.strip_edges().trim_prefix("/").to_lower())

# Whether what comes after a command is someone's name
static func begins_with_name(command: Dictionary) -> bool: return command.needs.begins_with("@name")

# How to write a command
static func usage_of(command: Dictionary) -> String: return "/%s %s" % [command.name, command.needs] if command.needs else "/" + command.name

# What it does, and what else it's called if that's quicker to type
static func help_of(command: Dictionary) -> String:
	if not command.short or command.short.length() >= command.name.length(): return command.about
	return "%s. Short: /%s%s" % [command.about, command.short, " or /" + command.also if command.has("also") else ""]

# A rule's value the way it's typed
static func rule_text(value: Variant) -> String:
	if value == null: return "calendar"
	if value is bool: return "on" if value else "off"
	return Texts.of_number(value) if value is float or value is int else value

# What someone did who changed a rule. A newer server may have some that this game doesn't know.
static func rule_done(rule: String, value: Variant) -> String:
	match rule:
		"timeCycle": return "let time go on" if value else "stopped the time"
		"dayMinutes": return "made a day go by in %s" % DAY_NAMES.real.to_lower() if value == REAL_DAY else "made a day take " + _long(value, DAY_NAMES, "min")
		"weatherCycle": return Session.CALLED.go if value else Session.CALLED.stop
		"weatherMinutes": return "made the weather last " + _long(value, SPELL_NAMES, "min")
		"seasonCycle": return Session.TURNED.go if value else Session.TURNED.stop
		"seasonDays": return "let the seasons follow the calendar" if value == null else "made a season last " + _long(value, YEAR_NAMES, "days")
		"auroras": return { rare = "made northern lights rare", always = "called northern lights for every night", never = "turned off the northern lights" }.get(value, "changed the northern lights")
	return "changed a rule of the camp"

# The same words as in the menu, which other numbers than those have no name in
static func _long(value: float, names: Dictionary, unit: String) -> String:
	var typed := Texts.of_number(value)
	return names.get(typed, "%s %s" % [typed, unit])

# Those that do something for whoever is in a party, leads one or is in none
static func party_words_for(circle: Dictionary) -> Array[String]:
	var words: Array[String] = []
	var is_invited: bool = circle.invites.size() > 0
	if circle.role == "leader":
		words.append_array(["invite", "private" if circle.isPublic else "public"])
		if not circle.inMenu: words.append("warp")
		words.append_array(["promote", "kick", "leave", "disband", "list"])
		return words
	if circle.role == "member": words.append_array(["invite", "go", "leave"])
	if is_invited: words.append_array(["join", "decline"])
	if circle.role == "":
		words.append_array(["create", "invite"])
		if not is_invited: words.append("join")
	words.append("list")
	return words

static func one_of_these(words: Array) -> String: return ", ".join(PackedStringArray(words))

# A number the way JavaScript reads one, or NAN
static func to_number(word: String) -> float: return float(word) if number.search(word) else NAN

static func read_rule(typed: String) -> Dictionary:
	var words := Texts.gaps.sub(typed.to_lower(), " ", true).split(" ", false)
	if words.is_empty(): return { name = "rule", rule = "", change = {} }
	var rule := ""
	for one in GameRules.RULE_NAMES: if one.to_lower() == words[0]: rule = one
	if not rule: return { error = "Try /gamerules with one of these: " + one_of_these(GameRules.RULE_NAMES) }
	if words.size() < 2: return { name = "rule", rule = rule, change = {} }
	var word := words[1]
	var value: Variant = word
	if not GameRules.RULE_OPTIONS.has(rule): value = RULE_WORDS[word] if RULE_WORDS.has(word) else to_number(word)
	var change := GameRules.parse_rule(rule, value)
	if change: return { name = "rule", rule = rule, change = change }
	if GameRules.RULE_OPTIONS.has(rule): return { error = "%s can be %s" % [rule, one_of_these(GameRules.RULE_OPTIONS[rule])] }
	if not GameRules.LIMITS.has(rule): return { error = rule + " can be on or off" }
	var limits: Array = GameRules.LIMITS[rule]
	return { error = "%s can be from %d to %d%s" % [rule, limits[0], limits[1], ", or calendar" if rule == "seasonDays" else ""] }

# What a word does
static func about_word(picked: Dictionary) -> String:
	match picked.kind:
		"time": return times[picked.word].about
		"weather": return SKIES[picked.word]
		"friend": return FRIEND_WORDS[picked.word]
		"party": return PARTY_WORDS[picked.word]
		"emote": return EMOTE_WORDS[picked.word]
		"dance": return DANCE_WORDS[picked.word]
		"food": return FOOD_WORDS[picked.word]
	return year[picked.word]

# A word for a time, a place, or one as on a clock, such as 18 or 18:30. A change of CampTime, or empty.
static func read_time(typed: String) -> Dictionary:
	if times.has(typed): return times[typed].change
	for place: Array in Zones.PLACES: if place[0].to_lower() == typed: return { zone = place[1] }
	var found := clock.search(typed)
	if not found: return {}
	var hours := int(found.get_string(1))
	var minutes := int(found.get_string(2))
	return { hour = hours + minutes / 60.0 } if hours < 24 and minutes < 60 else {}

# What someone goes by: at the camp, as a friend, or in a list of the server's
static func ids_of(one: Dictionary) -> Array: return [one.get("id"), one.get("player"), one.get("friend"), one.get("member")].filter(func(id: Variant) -> bool: return id != null and id != "")

# Whether it's the same person, who may be here in one list and a friend or someone who asks in the other
static func same_person(one: Dictionary, other: Dictionary) -> bool: return ids_of(one).any(func(id: String) -> bool: return id in ids_of(other))

# Those listed, and then whoever else is around. Older servers don't say who they are at the camp, only their names.
static func and_around(listed: Array, around: Array) -> Array:
	return listed + around.filter(func(one: Dictionary) -> bool: return not listed.any(func(other: Dictionary) -> bool: return same_person(one, other) or not other.has("player") and one.name == other.name))

# Whom a command can be about, and what to say if it's nobody. Without a word such as "add", it's whom /friend can be about.
# Nobody else is meant by the name of those `away`.
static func people_for(command: String, others: Array, circle: Dictionary) -> Dictionary:
	match command:
		"": return { people = and_around(circle.asking, others), nobody = AT_CAMP if circle.inMenu else "Nobody else here has that name" }
		"accept", "decline": return { people = circle.asking, nobody = "Nobody with that name asks" }
		"remove": return { people = circle.friends, nobody = "You have no friend with that name" }
		"whisper": return { people = others + circle.elsewhere, away = circle.friends, nobody = "Nobody here and no friend who is online has that name" }
		"unblock": return { people = circle.blocked, nobody = "You haven't blocked anyone with that name" }
	return { people = others, nobody = "Nobody else here has that name" }

# Who of them a text begins with, { to }, or only an `error`. A name that several have doesn't say who is meant, and if the one
# who is meant has left, it's nobody else. More after the name may belong to the name of someone who isn't there, so `after`
# those commands it isn't done.
static func whom(typed: String, asked: Dictionary, circle: Dictionary, after := "") -> Dictionary:
	var meant: Dictionary = circle.get("meant", {})
	var there: Array = asked.people + ([meant] if meant else []) + circle.get("seen", [])
	var to := Mentions.name_at_start(typed, there + asked.get("away", []))
	if not to or not to in there: return { error = asked.nobody }
	if after and typed.substr(to.name.length()).strip_edges(): return { error = "Write only the name after " + after }
	var called: Array = asked.people.filter(func(one: Dictionary) -> bool: return one.name.to_lower() == to.name.to_lower())
	if meant and meant.name.to_lower() == to.name.to_lower():
		for one: Dictionary in called: if same_person(one, meant): return { to = one }
		if ids_of(meant): return { error = GONE % meant.name }
	elif not called: return { error = GONE % to.name }
	elif called.size() == 1: return { to = to }
	return { error = "There is more than one %s. Type @ and pick the right one from the list" % to.name }

# Whether someone's name comes where a word such as "invite" would. With an @, it can't be anything else.
static func is_name(typed: String, people: Array) -> bool: return typed.begins_with("@") or not Mentions.name_at_start(typed, people).is_empty()

static func read_friend(typed: String, others: Array, circle: Dictionary) -> Dictionary:
	var found := word_and_name.search(typed)
	var action := found.get_string(1).to_lower()
	var named := found.get_string(2)
	if action in ["", "list"]: return { name = "friend", action = "list" }
	var anyone := people_for("", others, circle)
	if not FRIEND_WORDS.has(action) and is_name(typed, anyone.people):
		var one := whom(typed.trim_prefix("@"), anyone, circle, "/friend")
		return one if one.has("error") else { name = "friend", action = "accept" if one.to in circle.asking else "add", to = one.to }
	if not FRIEND_WORDS.has(action): return { error = "Try /friend with one of these: " + one_of_these(FRIEND_WORDS.keys()) }
	if action == "add" and circle.inMenu: return { error = AT_CAMP }
	if not named: return { error = "Write it like this: /friend %s @name" % action }
	var found_one := whom(named, people_for(action, others, circle), circle, "/friend " + action)
	return found_one if found_one.has("error") else { name = "friend", action = action, to = found_one.to }

# Whom something about a party can be about. Without a word such as "invite", it's whom /party can be about.
static func people_for_party(action: String, others: Array, circle: Dictionary) -> Dictionary:
	var around: Array = others + circle.elsewhere
	match action:
		"invite": return { people = around, nobody = NOBODY_HERE }
		"promote", "kick": return { people = circle.party, nobody = "Nobody in your party has that name" }
		"join", "": return { people = and_around(circle.invites, around), nobody = NOBODY_HERE }
	return { people = circle.invites, nobody = "Nobody with that name invites you" }

static func read_party(typed: String, others: Array, circle: Dictionary) -> Dictionary:
	var found := word_and_name.search(typed)
	var said := found.get_string(1).to_lower()
	var named := found.get_string(2)
	if not said: said = "list"
	var action: String = PARTY_ALIASES.get(said, said)
	var anyone := people_for_party("", others, circle)
	if not PARTY_WORDS.has(action) and is_name(typed, anyone.people):
		var one := whom(typed.trim_prefix("@"), anyone, circle, "/party")
		if one.has("error"): return one
		if not one.to in circle.invites: return { name = "party", action = "invite", to = one.to }
		# Nobody leaves the party they are in by only a name
		if circle.role: return { error = "%s invites you to their party, but you're in one already. /party join @%s switches to it" % [one.to.name, one.to.name] }
		return { name = "party", action = "join", to = one.to }
	if not PARTY_WORDS.has(action): return { error = "Try /party with one of these: " + one_of_these(PARTY_WORDS.keys()) }
	if action == "warp" and circle.inMenu: return { error = AT_CAMP }
	if action in ALONE: return { name = "party", action = action }
	# There's mostly only one to answer
	var only: Dictionary = circle.invites[0] if action in ["join", "decline"] and circle.invites.size() == 1 else {}
	if not named and not only: return { error = "Write it like this: /party %s @name" % action }
	var found_one := whom(named, people_for_party(action, others, circle), circle, "/party " + said) if named else { to = only }
	return found_one if found_one.has("error") else { name = "party", action = action, to = found_one.to }

# An emote, and for a dance also which one
static func read_emote(typed: String) -> Dictionary:
	var words := Texts.gaps.sub(typed.to_lower(), " ", true).split(" ", false)
	if words.is_empty() or not EMOTE_WORDS.has(words[0]): return { error = "Try /emote with one of these: " + one_of_these(EMOTE_WORDS.keys()) }
	var emote := words[0]
	if words.size() < 2: return { name = "emote", emote = emote, move = "" }
	if emote != "dance": return { error = "Write it like this: /" + emote }
	var move: String = DANCE_ALIASES.get(words[1], words[1])
	return { name = "emote", emote = emote, move = move } if DANCE_WORDS.has(move) else { error = "Try /dance with one of these: " + one_of_these(DANCE_WORDS.keys()) }

# How loud someone should be, or only the question how loud they are
static func read_volume(to: Dictionary, typed: String) -> Dictionary:
	if not typed: return { name = "volume", to = to, percent = null }
	var found := percent.search(typed)
	var loud := int(found.get_string(1)) if found else -1
	if loud < VoiceLimits.LEAST or loud > VoiceLimits.MOST: return { error = "Volume can be from %d to %d" % [VoiceLimits.LEAST, VoiceLimits.MOST] }
	return { name = "volume", to = to, percent = snappedi(loud, VoiceLimits.STEP) }

# What a typed line asks for. Empty for a plain message: whatever starts with a slash is never one. Otherwise `name` is the
# command, or there's only an `error`. What else is in it:
#   time, weather, season: change, which is empty if it's only a question
#   rule: rule, or nothing for all of them, and change
#   seed: seed, or null if it's only a question
#   whisper: to, text, which is also what a reply is
#   emote: emote, and move, which is empty for a mix or anything but a dance
#   friend, party: action, and to if it's about someone
#   partychat, announce, me: text
#   camp: code, or nothing if it's only a question
#   volume: to, and percent, or null if it's only a question
#   cook: food
#   block, unblock, mute, unmute, report, camp-moderator, goto, bring, moderate, pat, hug: to
#   any of ALONE_WORDS: nothing else
static func read(line: String, others: Array, circle: Dictionary = NOBODY) -> Dictionary:
	var found := slash.search(line)
	if not found: return {}
	var typed := found.get_string(1)
	var rest := found.get_string(2)
	var is_meant := func(one: Dictionary) -> bool: return is_called(one, typed.to_lower())
	var meant := commands_for(circle.staff, circle.inMenu, circle.owns).filter(is_meant)
	if not meant:
		if EMOTE_WORDS.has(typed.to_lower()): return { error = AT_CAMP } if circle.inMenu else read_emote(typed + " " + rest)
		if commands_for(circle.staff, false, circle.owns).any(is_meant): return { error = AT_CAMP }
		return { error = ("There is no /%s. " % typed if typed else "") + "Type /help to see what there is." }
	var command: Dictionary = meant[0]
	var word := rest.strip_edges().to_lower()
	if command.name in ALONE_WORDS: return { name = command.name }
	match command.name:
		"emote": return read_emote(rest)
		"reply": return { name = "whisper", to = circle.last, text = rest.strip_edges() } if circle.last else { error = "There's nobody to answer" }
		"announce", "me":
			var text := rest.strip_edges()
			return { name = command.name, text = text } if text else { error = "Write it like this: " + usage_of(command) }
		"time":
			if not word: return { name = "time", change = {} }
			var change := read_time(word)
			if change: return { name = "time", change = change }
			return { error = "Try /time with one of these: %s, a time such as 18:30, or a big city" % one_of_these(times.keys()) }
		"weather", "season":
			var words: Dictionary = SKIES if command.name == "weather" else year
			if not word or words.has(word): return { name = command.name, change = word }
			return { error = "Try /%s with one of these: %s" % [command.name, one_of_these(words.keys())] }
		"seed":
			if not word: return { name = "seed", seed = null }
			var seed_number := Camps.new_seed() if word == "new" else (int(word) if digits.search(word) and word.length() < 16 else -1)
			return { name = "seed", seed = seed_number } if Camps.is_land_seed(seed_number) else { error = "Try /seed new, or /seed with the number of another island" }
		"camp":
			if not word and not circle.inMenu: return { name = "camp", code = "" }
			var code := Camps.parse_code(word)
			return { name = "camp", code = code } if code else { error = "Write it like this: /camp BCD-FGH, with the code of a camp" }
		"cook": return { name = "cook", food = word } if FOOD_WORDS.has(word) else { error = "Try /cook with one of these: " + one_of_these(FOOD_WORDS.keys()) }
		"gamerules": return read_rule(rest.strip_edges())
		"friend": return read_friend(rest.strip_edges(), others, circle)
		"party": return read_party(rest.strip_edges(), others, circle)
		"partychat": return { name = "partychat", text = rest.strip_edges() }
	var words := rest.trim_prefix("@")
	if not words: return { error = "Write it like this: " + usage_of(command) }
	var found_one := whom(words, people_for(command.name, others, circle), circle, "" if command.name in GOES_ON else "/" + typed.to_lower())
	if found_one.has("error"): return found_one
	var to: Dictionary = found_one.to
	if command.name == "volume": return read_volume(to, words.substr(to.name.length()).strip_edges())
	if command.name != "whisper": return { name = command.name, to = to }
	return { name = "whisper", to = to, text = words.substr(to.name.length()).strip_edges() }

# Where the message begins in a line that's for someone, or for the party, once it's clear who reads it, or -1. A name that could still
# become somebody else's isn't clear yet, nor is one that the cursor (`at`) is still in.
static func message_from(line: String, at: int, others: Array, circle: Dictionary) -> int:
	var found := begun_message.search(line)
	if not found: return -1
	var from := found.get_end()
	var asked := read(line, others, circle)
	if not asked.has("text"): return -1
	if found.get_string(1):
		var typed := line.substr(from).to_lower()
		var length: int = asked.to.name.length()
		if not typed.substr(length): return -1
		for one: Dictionary in others + circle.elsewhere + circle.friends + circle.get("seen", []):
			if one.name.length() > length and one.name.to_lower().begins_with(typed): return -1
		from += length
	if at <= from: return -1
	while from < line.length() and not line[from].strip_edges(): from += 1
	return from

# Whether a line is a whole question, such as what time it is, and more would only change that
static func is_question(line: String) -> bool:
	var found := question.search(line)
	if not found: return false
	var rest := found.get_string(2).to_lower()
	if not rest: return true
	return found.get_string(1).to_lower().begins_with("gamerule") and GameRules.RULE_NAMES.any(func(rule: String) -> bool: return rule.to_lower() == rest)

# Whoever can be written to from the menu, where nobody else is there: the party, and friends by their names
static func suggest_readers(typed: String, circle: Dictionary) -> Array[Dictionary]:
	var start := typed.strip_edges().trim_prefix("@").to_lower()
	var found: Array[Dictionary] = []
	if circle.party and "party".begins_with(start): found.append({ kind = "to-party" })
	for someone: Dictionary in circle.elsewhere: if someone.name.to_lower().begins_with(start): found.append({ kind = "whisper", someone = someone })
	return found

# What a command that goes on with someone's name does with them, such as "hug", or "" if it's nothing like that
static func action_in(typed: String) -> String:
	var found := begun_person.search(typed)
	return found.get_string(3).to_lower() if found else ""

# Whoever is called exactly that comes before those whose names go on
static func named(part: String, people: Array) -> Array:
	var lower := part.to_lower()
	var found := people.filter(func(one: Dictionary) -> bool: return one.name.to_lower().begins_with(lower))
	var is_whole := func(one: Dictionary) -> bool: return one.name.to_lower() == lower
	return found.filter(is_whole) + found.filter(func(one: Dictionary) -> bool: return not is_whole.call(one))

static func words_from(kind: String, words: Array, start: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for word: String in words: if word.begins_with(start): found.append({ kind = kind, word = word })
	return found

static func people_from(command: String, part: String, people: Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for someone: Dictionary in named(part, people): found.append({ kind = "person", command = command, someone = someone, whole = someone.name.to_lower() == part.to_lower() })
	return found

# What the text in front of the cursor could become: ways to finish it, by their `kind`.
#   command { command: one of COMMANDS }
#   time, weather, season, friend, party, emote, dance, food { word }: about_word says what it does
#   zone { place, zone }: a place whose real time the camp's can follow
#   person { command, someone, whole }: whom a command is about, which is written before their name
#   rule { rule }, value { rule, value: what to set it to }
#   whisper { someone }, to-party: whom to write to
#   mention { someone, from, whole }: someone's name in a message, in place of what was typed since `from`
static func suggest(typed: String, others: Array, circle: Dictionary = NOBODY) -> Array[Dictionary]:
	var ways: Array[Dictionary] = []
	var found := begun_command.search(typed)
	if found:
		var start := found.get_string(1).to_lower()
		# Those only another name of which begins like that come last: /me is about what someone does, and not the beginning of /message
		var by_alias: Array[Dictionary] = []
		for command in commands_for(circle.staff, circle.inMenu, circle.owns):
			var way := { kind = "command", command = command }
			if command.name.begins_with(start) or (command.short and command.short == start): ways.append(way)
			elif ALIASES.keys().any(func(alias: String) -> bool: return alias.begins_with(start) and ALIASES[alias] == command.name): by_alias.append(way)
		# There are too many of them to show before anything of it is typed
		if start and not circle.inMenu: ways.append_array(words_from("emote", EMOTE_WORDS.keys(), start))
		return ways + by_alias
	var lower := typed.to_lower()
	var zones: Array[Dictionary] = []
	found = begun_place.search(lower)
	if found: for place: Array in Zones.PLACES: if place[0].to_lower().begins_with(found.get_string(1)): zones.append({ kind = "zone", place = place[0], zone = place[1] })
	found = begun_change.search(lower)
	if found:
		var asked := found.get_string(1)
		var words: Dictionary = times if asked == "time" else (SKIES if asked == "weather" else year)
		return words_from(asked, words.keys(), found.get_string(2)) + zones
	if zones: return zones
	found = begun_rule.search(lower)
	if found:
		var ruled := found.get_string(1)
		for rule in GameRules.RULE_NAMES:
			if found.get_start(2) < 0:
				if rule.to_lower().begins_with(ruled): ways.append({ kind = "rule", rule = rule })
			elif rule.to_lower() == ruled:
				for value: String in RULES[rule].values: if value.begins_with(found.get_string(2)): ways.append({ kind = "value", rule = rule, value = value })
		return ways
	if not circle.inMenu:
		found = begun_dance.search(lower)
		if found: return words_from("dance", DANCE_WORDS.keys(), found.get_string(1))
		found = begun_food.search(lower)
		if found: return words_from("food", FOOD_WORDS.keys(), found.get_string(1))
		found = begun_emote.search(lower)
		if found: return words_from("emote", EMOTE_WORDS.keys(), found.get_string(1))
	if circle.last and begun_reply.search(typed): return [{ kind = "whisper", someone = circle.last }]
	found = begun_friend.search(typed)
	if found:
		var words := FRIEND_WORDS.keys().filter(func(word: String) -> bool: return word != "add" or not circle.inMenu)
		return words_from("friend", words, found.get_string(1).to_lower())
	found = begun_party.search(typed)
	if found: return words_from("party", party_words_for(circle), found.get_string(1).to_lower())
	found = begun_member.search(typed)
	if found: return people_from(found.get_string(1), found.get_string(3), people_for_party(found.get_string(2).to_lower(), others, circle).people)
	found = begun_name.search(typed)
	if found:
		var is_friend := found.get_string(2).to_lower().begins_with("f")
		return people_from(found.get_string(1), found.get_string(3), (people_for("", others, circle) if is_friend else people_for_party("", others, circle)).people)
	found = begun_person.search(typed)
	if found:
		var action := found.get_string(2) if found.get_string(2) else found.get_string(3)
		return people_from(found.get_string(1), found.get_string(4), people_for(action.to_lower(), others, circle).people)
	found = begun_whisper.search(typed)
	if found: for someone: Dictionary in named(found.get_string(1), people_for("whisper", others, circle).people): ways.append({ kind = "whisper", someone = someone })
	return ways if ways else mentions(typed, others)

# Whose name a message could have there
static func mentions(typed: String, others: Array) -> Array[Dictionary]:
	var ways: Array[Dictionary] = []
	var found := begun_mention.search(typed)
	if not found: return ways
	var part := typed.substr(found.get_start() + 1)
	for someone: Dictionary in named(part, others): ways.append({ kind = "mention", someone = someone, from = found.get_start(), whole = someone.name.to_lower() == part.to_lower() })
	return ways
