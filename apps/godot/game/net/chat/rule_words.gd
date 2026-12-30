class_name RuleWords
# Everything the game says about the rules of a camp, see GameRules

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
# What can be typed for some values
const TYPED := { "on": true, "true": true, "off": false, "false": false, "calendar": null }

static var number := RegEx.create_from_string("^[+-]?(\\d+\\.?\\d*|\\.\\d+)$")

# A rule's value the way it's typed
static func rule_text(value: Variant) -> String:
	if value == null: return "calendar"
	if value is bool: return "on" if value else "off"
	return Texts.of_number(value) if value is float or value is int else value

# The value that someone typed. A number is read the way JavaScript does, or NAN.
static func value_of(rule: String, typed: String) -> Variant:
	if GameRules.RULE_OPTIONS.has(rule): return typed
	return TYPED[typed] if TYPED.has(typed) else float(typed) if number.search(typed) else NAN

# What someone did who changed a rule. A newer server may have some that this game doesn't know.
static func rule_done(rule: String, value: Variant) -> String:
	match rule:
		"timeCycle": return "let time go on" if value else "stopped the time"
		"dayMinutes": return "made a day go by in %s" % DAY_NAMES.real.to_lower() if value == REAL_DAY else "made a day take " + _long(value, DAY_NAMES, "min")
		"weatherCycle": return CampUpdates.CALLED.go if value else CampUpdates.CALLED.stop
		"weatherMinutes": return "made the weather last " + _long(value, SPELL_NAMES, "min")
		"seasonCycle": return CampUpdates.TURNED.go if value else CampUpdates.TURNED.stop
		"seasonDays": return "let the seasons follow the calendar" if value == null else "made a season last " + _long(value, YEAR_NAMES, "days")
		"auroras": return { rare = "made northern lights rare", always = "called northern lights for every night", never = "turned off the northern lights" }.get(value, "changed the northern lights")
	return "changed a rule of the camp"

# The same words as in the menu, which other numbers than those have no name in
static func _long(value: float, names: Dictionary, unit: String) -> String:
	var typed := Texts.of_number(value)
	return names.get(typed, "%s %s" % [typed, unit])
