class_name RuleOption
extends CommandOption
# One of the rules of a camp, see GameRules

func _init(more := {}) -> void: super(&"rule", more)

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var word := typed.get_slice(" ", 0)
	for rule in GameRules.RULE_NAMES: if rule.to_lower() == word.to_lower(): return { value = rule, rest = typed.substr(word.length()) }
	return { error = "Try %s with one of these: %s" % [asked.command.path, one_of_these(GameRules.RULE_NAMES)] }

func suggest(part: String, _asked: Dictionary, _who: Dictionary) -> Array[Dictionary]: return from(words(), part)

func hint_for(_part: String, _asked: Dictionary, _who: Dictionary) -> String: return "One of these: " + one_of_these(GameRules.RULE_NAMES)

func words() -> Dictionary:
	var all := {}
	for rule in GameRules.RULE_NAMES: all[rule] = RuleWords.RULES[rule].about
	return all
