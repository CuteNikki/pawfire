class_name Saves
# packages/shared/src/people/saves.ts. What a player has made theirs is { name, look, kept: the characters they saved, to go back to,
# catches: a Collection }, kept with their account or on their device.

# How many characters a player can save
const KEPT_LOOKS := 12

static func has_look(looks: Array, look: Dictionary) -> bool:
	return looks.any(func(other: Dictionary) -> bool: return Looks.is_same_look(other, look))

# Empty if it isn't one
static func parse_save(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	var look := Looks.parse_saved_look(value.get("look"))
	if not value.get("name") is String or look.is_empty() or not value.get("kept") is Array: return {}
	var looks := []
	for one: Variant in value.kept.slice(0, KEPT_LOOKS):
		var another := Looks.parse_saved_look(one)
		if another and not has_look(looks, another): looks.append(another)
	return { name = Texts.clean_text(value.name, Protocol.MAX_NAME_LENGTH), look = look, kept = looks, catches = Collection.parse_collection(value.get("catches")) }

static func is_same_kept(one: Array, other: Array) -> bool:
	if one.size() != other.size(): return false
	for i in one.size(): if not Looks.is_same_look(one[i], other[i]): return false
	return true

static func is_same_save(one: Dictionary, other: Dictionary) -> bool:
	return one.name == other.name and Looks.is_same_look(one.look, other.look) and is_same_kept(one.kept, other.kept) and Collection.is_same_collection(one.catches, other.catches)

# Both one after the other, without the same one twice, as `kept`. What doesn't fit is `left`.
static func join_kept(first: Array, second: Array) -> Dictionary:
	var all := first.duplicate()
	for look: Dictionary in second: if not has_look(first, look): all.append(look)
	return { kept = all.slice(0, KEPT_LOOKS), left = all.slice(KEPT_LOOKS) }

# Brings together what two devices made of the same save, `base`. Where only one of them changed something, that counts. Where
# both did, `newer` says whose it is: "mine" or "theirs".
static func merge_saves(base: Dictionary, mine: Dictionary, theirs: Dictionary, newer: String) -> Dictionary:
	var pick := func(is_same_one: Callable, before: Variant, here: Variant, there: Variant) -> Variant:
		if is_same_one.call(before, here): return there
		if is_same_one.call(before, there): return here
		return here if newer == "mine" else there
	# Removed here, or added here
	var left: Array = theirs.kept.filter(func(look: Dictionary) -> bool: return has_look(mine.kept, look) or not has_look(base.kept, look))
	var added: Array = mine.kept.filter(func(look: Dictionary) -> bool: return not has_look(base.kept, look))
	return {
		name = pick.call(Checked.is_same_value, base.name, mine.name, theirs.name),
		look = pick.call(Looks.is_same_look, base.look, mine.look, theirs.look),
		kept = join_kept(left, added).kept,
		catches = Collection.join_collections(mine.catches, theirs.catches),
	}
