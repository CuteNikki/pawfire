class_name EvenLines
# Has no word stand alone on the last line, as `text-balance` and `text-pretty` do in browsers. Godot breaks each line only once it's full.

const UNBROKEN := "\u00a0"
# A longer word may be alone, as there would be a big gap at the end of the line before it
const LONG := 14
# With fewer words than that there's nothing to choose
const FEW := 4
# How exact widths are, in pixels
const EXACT := 1.0

# The narrowest that some text can be without taking more lines than with `most`, for all of its lines to be about as long.
# `lines_at.call(width)` is how many it takes.
static func narrowest(most: float, lines_at: Callable) -> float:
	var count: int = lines_at.call(most)
	if count <= 1: return most
	var from := most / count / 2.0
	var to := most
	while to - from > EXACT:
		var middle := (from + to) / 2.0
		if lines_at.call(middle) > count: from = middle
		else: to = middle
	return ceilf(to)

# The same text, but its last two words stay together, for text that is as wide as whatever it's in
static func kept(text: String) -> String:
	if text.count(" ") < FEW - 1: return text
	var at := text.rfind(" ")
	if at <= text.rfind("\n") or text.length() - at - 1 > LONG or at + 1 == text.length(): return text
	return text.left(at) + UNBROKEN + text.substr(at + 1)
