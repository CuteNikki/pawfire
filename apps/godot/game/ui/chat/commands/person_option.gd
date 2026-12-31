class_name PersonOption
extends CommandOption
# Someone's name. A name that several have doesn't say who is meant, so it's never up to chance: the player picks one from the list.

const GONE := "%s isn't there anymore"
const NOBODY_NOW := "There's nobody for that right now"
const HERE := "Nobody else here has that name"

# Whom it can be about: gets the circle and returns them. Without it, that's everyone at the camp.
var among := func(who: Dictionary) -> Array: return who.here
# Nobody else is meant by the names of those
var away := func(_who: Dictionary) -> Array: return []
# What to say if it's nobody, also in the menu if that's something else
var nobody := HERE
var nobody_in_menu := ""
# Whom it's about without a name, or nobody
var usual := func(_who: Dictionary) -> Dictionary: return {}
# In which order they are suggested
var order := func(people: Array) -> Array: return people
# Whether something can come after the name. Otherwise, that may belong to the name of someone who isn't there.
var goes_on := false

func _init(more := {}) -> void:
	example = "@name"
	hint = "Someone's name"
	super(&"to", more)

func read(typed: String, asked: Dictionary, who: Dictionary) -> Dictionary:
	var words := typed.trim_prefix("@")
	if not words:
		var only: Dictionary = usual.call(who)
		return { value = only, rest = "" } if only else { error = asked.command.wrong_usage() }
	var people: Array = among.call(who)
	var meant: Dictionary = who.meant
	var there: Array = people + ([meant] if meant else []) + who.seen
	var to := Mentions.name_at_start(words, there + away.call(who))
	if not to or not to in there: return { error = nobody_in_menu if who.inMenu and nobody_in_menu else nobody }
	var rest := words.substr(to.name.length())
	if not goes_on and rest.strip_edges(): return { error = "Write only the name after " + asked.called }
	var called: Array = people.filter(func(one: Dictionary) -> bool: return one.name.to_lower() == to.name.to_lower())
	if meant and meant.name.to_lower() == to.name.to_lower():
		for one: Dictionary in called: if Circle.same_person(one, meant): return { value = one, rest = rest }
		if Circle.ids_of(meant): return { error = GONE % meant.name }
	elif not called: return { error = GONE % to.name }
	elif called.size() == 1: return { value = to, rest = rest }
	return { error = "There is more than one %s. Type @ and pick the right one from the list" % to.name, unclear = to.name }

# The same as once it's sent
func hint_for(part: String, asked: Dictionary, who: Dictionary) -> String: return NOBODY_NOW if not part.trim_prefix("@") else read(part, asked, who).get("error", nobody_in_menu if who.inMenu and nobody_in_menu else nobody)

# Whether that's a name where something else could be. With an @, it can't be anything else.
func is_name(typed: String, who: Dictionary) -> bool: return typed.begins_with("@") or not Mentions.name_at_start(typed, among.call(who)).is_empty()

func suggest(part: String, _asked: Dictionary, who: Dictionary) -> Array[Dictionary]:
	var typed := part.trim_prefix("@").to_lower()
	var found: Array[Dictionary] = []
	for one: Dictionary in Circle.named(typed, order.call(among.call(who))): found.append({ someone = one, whole = one.name.to_lower() == typed })
	return found
