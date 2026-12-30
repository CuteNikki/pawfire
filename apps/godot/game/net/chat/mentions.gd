class_name Mentions
# A part of a message is { text, mention }: plain text, or someone's name, with an @ in front where
# someone wrote it.

const NAME := "{name}"

# Someone's name goes on with one of these
static var letter := RegEx.create_from_string("^[\\p{L}\\p{N}]")
static var at_sign := RegEx.create_from_string("(?<!\\S)@")

# Whoever has the longest of the names that `text` begins with, as names can have spaces and begin with one another. Empty if
# it's nobody.
static func name_at_start(text: String, people: Array) -> Dictionary:
	var lower := text.to_lower()
	var best := {}
	for one: Dictionary in people:
		var length: int = one.name.length()
		if not lower.begins_with(one.name.to_lower()) or length <= best.get("name", "").length(): continue
		# "@Mo" isn't meant in "@Mochi"
		if not letter.search(text.substr(length)): best = one
	return best

# Whether someone's name is anywhere in a text
static func is_in(text: String, someone: Dictionary) -> bool: return someone.get("name", "") != "" and someone.name.to_lower() in text.to_lower()

# Finds the names in a message, and writes them the way their owners do
static func split(text: String, people: Array) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var done := 0
	for found in at_sign.search_all(text):
		var index := found.get_start()
		var someone := {} if index < done else name_at_start(text.substr(index + 1), people)
		if not someone: continue
		if index > done: parts.append({ text = text.substr(done, index - done), mention = false })
		parts.append({ text = "@" + someone.name, mention = true })
		done = index + 1 + someone.name.length()
	if done < text.length(): parts.append({ text = text.substr(done), mention = false })
	return parts

# What someone does, after their name
static func action(someones: String, text: String, people: Array) -> Array[Dictionary]:
	var parts: Array[Dictionary] = [{ text = someones, mention = true }, { text = " ", mention = false }]
	return parts + split(text, people)

# What the game says about someone, with their name wherever the text has `{name}`
static func with_name(text: String, someones: String) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var pieces := text.split(NAME)
	for i in pieces.size():
		if i > 0: parts.append({ text = someones, mention = true })
		if pieces[i]: parts.append({ text = pieces[i], mention = false })
	return parts
