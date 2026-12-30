class_name SeedOption
extends CommandOption
# The number that an island is made from, or a new one

const NEW := "new"

static var digits := RegEx.create_from_string("^\\d{1,15}$")

func _init(more := {}) -> void:
	hint = "The number of an island, or new"
	super(&"seed", more)

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var word := typed.strip_edges().to_lower()
	var value := Camps.new_seed() if word == NEW else int(word) if digits.search(word) else -1
	return { value = value, rest = "" } if Camps.is_land_seed(value) else { error = "Try %s new, or %s with the number of another island" % [asked.command.path, asked.command.path] }
