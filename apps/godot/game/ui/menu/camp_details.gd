class_name CampDetails
# What a camp's owner decides about it, as rows. `change` only gets what they changed, as the rest may be
# older by then than what they changed just before. The camp moderators they picked only see what they can change as well. At
# everyone's camp, that's for developers, and anyone can come.

static func rows(details: Dictionary, change: Callable, is_owner := true, is_hub := false) -> Dictionary:
	var sizes := Camps.HUB_SIZES if is_hub else Camps.CAMP_SIZES
	var name_it := func(typed: String) -> void:
		var name := Texts.clean_text(typed, Camps.MAX_CAMP_NAME_LENGTH)
		if name and name != details.name: change.call({ name = name })
	return Rows.group("", [
		Rows.wide_row("Name", H.of(SettledField, { &"shown": details.name, &"max_length": Camps.MAX_CAMP_NAME_LENGTH, &"placeholder_text": "What is it called?", &"accessibility_name": "Name", &"takes": func(typed: String) -> bool: return Texts.clean_text(typed, Camps.MAX_CAMP_NAME_LENGTH) != "" }, null, { &"settled": name_it })),
		Rows.pick_row("Who can come", { "code": "With an invite", "everyone": "Everyone" }, ["code", "everyone"], "everyone" if details.isPublic else "code", func(who: String) -> void: change.call({ isPublic = who == "everyone" }), "Everyone puts it in the list of open camps.") if is_owner and not is_hub else null,
		Rows.switch_row("Only players with an account", details.accountsOnly, func(on: bool) -> void: change.call({ accountsOnly = on }), "Keeps guests out, who can only be blocked for a day. Those here can stay.") if is_owner else null,
		Rows.switch_row("Voice chat", details.voice, func(on: bool) -> void: change.call({ voice = on }), "Those close to each other can talk. Without it, only parties hear each other here.") if is_owner else null,
		Rows.pick_row("Room for", _names_of(sizes), sizes, int(details.size), func(size: int) -> void: change.call({ size = size }), "How many can be here at once. You can always come.") if is_owner else null,
		Rows.picks_row("Tags", CampList.TAG_NAMES, Camps.TAGS, Camps.MOST_TAGS, details.tags, func(tags: Array) -> void: change.call({ tags = tags }), "Up to %d, for others to see in the list of camps." % Camps.MOST_TAGS),
	])

static func _names_of(sizes: Array[int]) -> Dictionary:
	var names := {}
	for size in sizes: names[size] = str(size)
	return names

# Only what an owner decides, out of all that's known about a camp
static func only(about: Dictionary) -> Dictionary:
	var details := {}
	for name: String in ["name", "isPublic", "accountsOnly", "voice", "size", "tags", "island", "seed"]: details[name] = about[name]
	return details
