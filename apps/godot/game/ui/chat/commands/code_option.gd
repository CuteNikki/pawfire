class_name CodeOption
extends CommandOption
# The code of a camp

func _init(more := {}) -> void:
	example = "code"
	hint = "The code of a camp, such as BCD-FGH"
	super(&"code", more)

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var code := Camps.parse_code(typed.strip_edges().to_lower())
	return { value = code, rest = "" } if code else { error = "Write it like this: %s BCD-FGH, with the code of a camp" % asked.command.path }
