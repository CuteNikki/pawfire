class_name GameRules
# packages/shared/src/camps/rules.ts: how a camp goes on by itself, and how fast. The rules have the names of RULE_NAMES, and a
# change is { rule, value }.
#   timeCycle, weatherCycle, seasonCycle: whether that changes by itself
#   dayMinutes: how long a day and a night take together
#   weatherMinutes: how long the weather stays the same before it may change
#   seasonDays: how many of the camp's days a season has, or null to follow the calendar
#   auroras: one of Weather.AURORAS

# The least and the most that can be set for those with a number. A day can be as long as a real one.
const LIMITS := { dayMinutes = [1, 24 * 60], weatherMinutes = [1, 24 * 60], seasonDays = [1, 100] }
# The words that can be set for those without a number, other than on and off
const RULE_OPTIONS := { auroras = Weather.AURORAS }
const RULE_NAMES: Array[String] = ["timeCycle", "dayMinutes", "weatherCycle", "weatherMinutes", "seasonCycle", "seasonDays", "auroras"]
const MINUTE := 60000.0

# Reads a change, or returns an empty one if there's no such rule, or it can't be that
static func parse_rule(rule: Variant, value: Variant) -> Dictionary:
	var is_right := false
	match rule:
		"timeCycle", "weatherCycle", "seasonCycle": is_right = value is bool
		"auroras": is_right = Weather.is_auroras(value)
		"seasonDays", "dayMinutes", "weatherMinutes":
			is_right = (value == null and rule == "seasonDays") or (Checked.is_number(value) and value >= LIMITS[rule][0] and value <= LIMITS[rule][1])
	return { rule = rule, value = value } if is_right else {}

# What the rules at a camp are
static func rules_of(time: Dictionary, weather: Dictionary, season: Dictionary) -> Dictionary:
	return {
		timeCycle = time.moves,
		dayMinutes = CampTime.day_length(time) / MINUTE,
		weatherCycle = weather.picked == null,
		weatherMinutes = weather.length / MINUTE,
		seasonCycle = season.moves,
		seasonDays = season.days,
		auroras = weather.auroras,
	}
