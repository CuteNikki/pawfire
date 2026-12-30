class_name RuleValueOption
extends CommandOption
# What the rule before it is set to. Its value is a change of GameRules.

func _init(more := {}) -> void: super(&"change", more)

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var rule: String = asked.rule
	var change := GameRules.parse_rule(rule, RuleWords.value_of(rule, Texts.gaps.sub(typed.strip_edges().to_lower(), " ", true).get_slice(" ", 0)))
	return { value = change, rest = "" } if change else { error = "%s can be %s" % [rule, _allowed(rule)] }

func hint_for(_part: String, asked: Dictionary, _who: Dictionary) -> String: return "It can be " + _allowed(asked.rule)

static func _allowed(rule: String) -> String:
	if GameRules.RULE_OPTIONS.has(rule): return one_of_these(GameRules.RULE_OPTIONS[rule])
	if not GameRules.LIMITS.has(rule): return "on or off"
	return "from %d to %d%s" % (GameRules.LIMITS[rule] + [", or calendar" if rule == "seasonDays" else ""])

func suggest(part: String, asked: Dictionary, _who: Dictionary) -> Array[Dictionary]: return from(RuleWords.RULES[asked.rule].values, part)
