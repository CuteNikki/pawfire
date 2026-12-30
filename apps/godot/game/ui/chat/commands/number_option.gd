class_name NumberOption
extends CommandOption
# A number from the least to the most there can be. With a % behind it, it's the same.

var least := 0
var most := 0
# It's one of every so many
var step := 1
# What it is, at the beginning of a sentence
var called := ""

static var number := RegEx.create_from_string("^(\\d{1,9})\\s*%?$")

func _init(its_name: StringName, what: String, from_least: int, to_most: int, more := {}) -> void:
	called = what
	least = from_least
	most = to_most
	hint = "A number from %d to %d" % [least, most]
	super(its_name, more)

func read(typed: String, _asked: Dictionary, _who: Dictionary) -> Dictionary:
	var found := number.search(typed.strip_edges())
	var value := int(found.get_string(1)) if found else least - 1
	if value < least or value > most: return { error = "%s can be from %d to %d" % [called, least, most] }
	return { value = snappedi(value, step), rest = "" }
