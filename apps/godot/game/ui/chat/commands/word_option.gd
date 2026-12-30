class_name WordOption
extends CommandOption
# One of some words, each with what it does

var all := {}
# Other names for some of them
var also := {}
# Whether only the first word counts, whatever comes after it
var takes_first := false

func _init(its_name: StringName, its_words: Dictionary, more := {}) -> void:
	all = its_words
	super(its_name, more)

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var word := typed.strip_edges().to_lower()
	if takes_first: word = Texts.gaps.sub(word, " ", true).get_slice(" ", 0)
	word = also.get(word, word)
	return { value = word, rest = "" } if all.has(word) else { error = "Try %s with one of these: %s" % [asked.command.path, one_of_these(all.keys())] }

func suggest(part: String, _asked: Dictionary, _who: Dictionary) -> Array[Dictionary]: return from(all, part)

func hint_for(_part: String, _asked: Dictionary, _who: Dictionary) -> String: return "One of these: " + one_of_these(all.keys())

func words() -> Dictionary: return all
