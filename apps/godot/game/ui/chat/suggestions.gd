class_name Suggestions
# What to finish the typed text with, in place of the messages

# How many there are at most. More are found by typing on.
const MOST := 8

static func _two_lines(title: String, more: String, about: String) -> Dictionary:
	return H.column([H.row([H.label(title, &"Bold"), H.label(more, &"", { &"size_flags_horizontal": H.FILL }) if more else null], 4), H.label(about, &"Small", { &"size_flags_horizontal": H.FILL })], 0)

static func _inner(one: Dictionary) -> Dictionary:
	if one.has("someone"): return H.row([LookPicture.of(People.look_of(one.someone.id), 28), H.label("@" + one.someone.name, &"Bold", { &"size_flags_horizontal": H.FILL })])
	if one.has("writes"): return H.row([MenuEntries.circle(H.icon(&"headset"), 28), H.label("Party", &"Bold")])
	return _two_lines(one.title, one.example, one.about)

static func list(found: Array[Dictionary], picked: int, on_pick: Callable) -> Dictionary:
	return UiScroll.around(range(found.size()).map(func(i: int) -> Dictionary:
		return H.button("", &"SuggestionOn" if i == picked else &"Suggestion", on_pick.bind(found[i]), { &"focus_mode": Control.FOCUS_NONE, &"seen": i == picked }, _inner(found[i]))
	), 2)
