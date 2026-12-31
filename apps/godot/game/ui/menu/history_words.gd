class_name HistoryWords
# What is in a camp's history and in that of the game's staff, in words. See CampTeam and
# Moderation for what the server says about it.

const PARTS := {
	name = "Name", isPublic = "Who can come", accountsOnly = "Only players with an account", voice = "Voice chat", size = "Room for", tags = "Tags",
	island = "Island size", seed = "Island", hour = "Time", zone = "Time zone", weather = "Weather", season = "Season",
	timeCycle = "Time goes on", dayMinutes = "Minutes a day takes", weatherCycle = "Weather changes", weatherMinutes = "Minutes weather lasts",
	seasonCycle = "Seasons change", seasonDays = "Days a season has", auroras = "Northern lights",
}
# What the values of a part are called, where they are words. Those of the weather are its own names, and seasons are in SeasonWords.
const VALUES := {
	isPublic = { "true": "Everyone", "false": "With an invite" },
	tags = CampList.TAG_NAMES,
	island = CampList.ISLAND_NAMES,
	auroras = { rare = "Rare", always = "Every night", never = "Never" },
}
# What nothing is called
const NONE := { seasonDays = "Calendar", zone = "The camp's own" }

static func _capital(word: String) -> String: return word.left(1).to_upper() + word.substr(1)

static func _value_of(what: String, value: Variant) -> String:
	if value is Array: return ", ".join(value.map(func(one: Variant) -> String: return _value_of(what, one))) if value else "None"
	if value == null: return NONE.get(what, "None")
	var word := str(value)
	if VALUES.get(what, {}).has(word): return VALUES[what][word]
	if value is bool: return "On" if value else "Off"
	if value is float or value is int: return Texts.of_number(value)
	match what:
		"zone": return CampTime.place_of(word)
		"weather": return _capital(word) if word in Weather.WEATHERS else word
		"season": return SeasonWords.WORDS[word].name if SeasonWords.WORDS.has(word) else word
	return word

# What was changed, and what it was before and after: [what, before, after]. A newer server may know of parts that this game doesn't.
static func edit(one: Dictionary) -> Array[String]:
	return [PARTS.get(one.what, _capital(one.what)), _value_of(one.what, one.before), _value_of(one.what, one.after)]

static func _name_of(whom: Variant) -> String:
	if whom == null: return "Someone"
	return whom.name + ", a guest" if whom.isGuest else whom.name

# What someone did at a camp, next to their name
static func camp_event(event: Dictionary) -> String:
	var name := _name_of(event.whom)
	match event.action:
		"edit": return "Changed the camp"
		"new-code": return "Gave the camp a new code"
		"send-out": return "Sent out " + name
		"keep-out": return "Kept out " + name
		"let-in": return "Let %s in again" % name
		"pick-camp-moderator": return "Made %s a camp moderator" % name
		"drop-camp-moderator": return "Removed %s as a camp moderator" % name
	return "Did something"

# What someone who looks after the game did, and why or where: [what, more], of which the second may be empty
static func staff_event(event: Dictionary) -> Array[String]:
	var name := _name_of(event.whom)
	var measure: String = event.measure if event.measure else ""
	var what: String = ModerationCalls.MEASURE_NAMES.get(measure, "")
	var why := ", ".join([ModerationCalls.REASON_NAMES.get(event.reason, "") if event.reason else "", event.note].filter(func(part: String) -> bool: return part != ""))
	match event.action:
		"measure": return ["%s for %s%s" % [what, name, " " + ModerationCalls.describe_until(event.until) if Moderation.is_ban(measure) else ""], why]
		"lift": return ["Ended the %s of %s" % [what.to_lower(), name], "It was for: " + why if why else ""]
		"report": return ["Closed a report about " + name, why]
		"unseen": return ["Was unseen at %s" % event.camp, ""]
		"look-into": return ["Looked into a report about %s, unseen at %s" % [name, event.camp], ""]
		"pick-game-moderator": return ["Made %s a game moderator" % name, ""]
		"drop-game-moderator": return ["Removed %s as a game moderator" % name, ""]
		"announce": return ["Told everyone who plays", event.note]
		"edit": return ["Changed everyone's camp", ""]
	return ["Did something", ""]
