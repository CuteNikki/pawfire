class_name LastOption
extends CommandOption
# Whoever whispered to the player last, who doesn't have to be typed

func _init() -> void: super(&"to")

func read(typed: String, _asked: Dictionary, who: Dictionary) -> Dictionary:
	return { value = who.last, rest = typed } if who.last else { error = "There's nobody to answer" }

func suggest(part: String, _asked: Dictionary, who: Dictionary) -> Array[Dictionary]: return [{ someone = who.last }] if who.last and not part else []
