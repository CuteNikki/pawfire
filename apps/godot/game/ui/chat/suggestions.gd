class_name Suggestions
# What to finish the typed text with, in place of the messages

# How many there are at most. More are found by typing on.
const MOST := 8

static func _look_of(id: String) -> Dictionary:
	var state := UiState.the
	if state.players.has(id): return state.players[id].look
	for kind: String in ["friends", "asking", "asked", "blocked"]: for one: Dictionary in state.friends.get(kind, []): if one.id == id and one.look: return one.look
	for one: Dictionary in state.party.get("members", []) + state.party_invites: if one.id == id: return one.look
	return {}

static func _two_lines(title: String, more: String, about: String) -> Dictionary:
	return H.column([H.row([H.label(title, &"Bold"), H.label(more, &"", { &"size_flags_horizontal": H.FILL }) if more else null], 4), H.label(about, &"Small", { &"size_flags_horizontal": H.FILL })], 0)

static func _inner(one: Dictionary) -> Dictionary:
	match one.kind:
		"command": return _two_lines("/" + one.command.name, one.command.needs, one.command.about)
		"zone": return _two_lines(one.place, "", CampTime.clock_time(CampTime.hour_in(one.zone)) + " right now")
		"rule": return _two_lines(one.rule, "", Commands.RULES[one.rule].about)
		# Those are commands of their own
		"emote": return _two_lines("/" + one.word, "", Commands.about_word(one))
		"value": return _two_lines(one.value, "", Commands.RULES[one.rule].values.get(one.value, ""))
		"to-party": return H.row([MenuEntries.circle(H.icon(&"headset"), 28), H.label("Party", &"Bold")])
	if one.has("word"): return _two_lines(one.word, "", Commands.about_word(one))
	return H.row([LookPicture.of(_look_of(one.someone.id), 28), H.label("@" + one.someone.name, &"Bold", { &"size_flags_horizontal": H.FILL })])

static func list(found: Array[Dictionary], picked: int, on_pick: Callable) -> Dictionary:
	return UiScroll.around(range(found.size()).map(func(i: int) -> Dictionary:
		return H.button("", &"SuggestionOn" if i == picked else &"Suggestion", on_pick.bind(found[i]), { &"focus_mode": Control.FOCUS_NONE, &"seen": i == picked }, _inner(found[i]))
	), 2)
