class_name ChatGroups
# apps/game/src/chat-groups.ts. A group is { key, lines }: what someone wrote in one go, which only needs their name and their
# picture once.

static func is_same_sender(a: Dictionary, b: Dictionary) -> bool:
	# What someone does has their name in it
	if not a.from or not b.from or b.tone == "action": return false
	return a.from.player == b.from.player and a.from.name == b.from.name and a.title == b.title and a.tone == b.tone

# Puts lines together that follow one another from the same person to the same people. What the game says stays apart.
static func group(lines: Array) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for line: Dictionary in lines:
		if groups and is_same_sender(groups[-1].lines[-1], line): groups[-1].lines.append(line)
		else: groups.append({ key = line.key, lines = [line] })
	return groups
