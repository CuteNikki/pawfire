class_name Suggestions
# What to finish the typed text with, in place of the messages

# How many there are at most. More are found by typing on.
const MOST := 8
const GAP := 2
const ROOM := 5

# How many of them fit without any being cut off, as only fingers scroll through them. Never less than a few, for whoever has the
# same name as someone else to be seen as well.
const FEWEST := 3
static func fitting(high: float) -> int:
	var row := ROOM * 2.0
	for size: int in [UiTheme.TEXT, UiTheme.TEXT_SMALL]: row += ceilf(UiFonts.of(&"sans", 400).get_height(size))
	return clampi(floori((high + GAP) / (row + GAP)), FEWEST, MOST)

static func _two_lines(title: String, more: String, about: String) -> Dictionary:
	return H.column([H.row([H.label(title, &"Bold"), H.label(more, &"", { &"size_flags_horizontal": H.FILL }) if more else null], 4), H.label(about, &"Small", { &"size_flags_horizontal": H.FILL })], 0)

static func _inner(one: Dictionary) -> Dictionary:
	if one.has("someone"): return H.row([LookPicture.of(People.look_of(one.someone.id), 28), H.label("@" + one.someone.name, &"Bold", { &"size_flags_horizontal": H.FILL })])
	if one.has("writes"): return H.row([MenuEntries.circle(H.icon(&"headset"), 28), H.label("Party", &"Bold")])
	return _two_lines(one.title, one.example, one.about)

static func list(found: Array[Dictionary], picked: int, on_pick: Callable) -> Dictionary:
	return UiScroll.beside_bar(H.column(range(found.size()).map(func(i: int) -> Dictionary:
		return H.button("", &"SuggestionOn" if i == picked else &"Suggestion", on_pick.bind(found[i]), { &"focus_mode": Control.FOCUS_NONE, &"seen": i == picked }, _inner(found[i]))
	), GAP, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL }), {}, true)
