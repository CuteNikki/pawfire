class_name MessageOption
extends CommandOption
# All that's left of the line, as someone wrote it

func _init(more := {}) -> void:
	example = "message"
	hint = "What you want to say"
	left_out = ""
	super(&"text", more)

# Whoever writes already knows by then, and wants to see what others say
func hint_for(part: String, _asked: Dictionary, _who: Dictionary) -> String: return hint if not part.strip_edges() else ""

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var text := typed.strip_edges()
	return { value = text, rest = "" } if text or is_optional else { error = asked.command.wrong_usage() }
