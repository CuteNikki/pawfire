class_name CommandOption
# Something that comes after a command: someone's name, a number, one of some words. Each kind of them is a class of its own that says
# how it's read, what there is to pick from, and what to write there.

# What its value is called in what was asked
var name: StringName
# What it looks like in how the command is written
var example := ""
# What to write there
var hint := ""
# Whether it can be left out, and what its value is then
var is_optional := false
var left_out: Variant = null

func _init(its_name: StringName, more := {}) -> void:
	name = its_name
	for key: String in more:
		assert(key in self, "An option has no '%s'" % key)
		set(key, more[key])

# What the text begins with: { value, rest: the text after it }, or only an { error }. The text is empty if it's missing. `asked` has the
# command, and the values of the options before this one.
func read(typed: String, _asked: Dictionary, _who: Dictionary) -> Dictionary: return { value = typed, rest = "" }

# Ways to finish what's typed of it so far, each { word, about } or { someone, whole: whether their whole name is there }, or whole ones as
# Commands.suggest has them
func suggest(_part: String, _asked: Dictionary, _who: Dictionary) -> Array[Dictionary]: return []

# What to write there, once nothing can be suggested for what's typed of it
func hint_for(_part: String, _asked: Dictionary, _who: Dictionary) -> String: return hint

# What's above the suggestions for it, for those that lead from one list to the next: { title, also, back: the line to go back to }
func heading(_part: String, _asked: Dictionary, _who: Dictionary) -> Dictionary: return {}

# Every word there is, and what it does, for the website
func words() -> Dictionary: return {}

# Those of some words that begin with a part
static func from(all: Dictionary, part: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for word: String in all: if word.to_lower().begins_with(part.to_lower()): found.append({ word = word, about = all[word] })
	return found

static func one_of_these(all: Array) -> String: return ", ".join(PackedStringArray(all))
