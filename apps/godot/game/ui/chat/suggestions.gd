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
	for size: int in [UiTheme.TEXT, UiTheme.TEXT_SMALL]: row += ceilf(UiFonts.of(&"sans", 400).get_height(roundi(size * Ui.text_scale)))
	return clampi(floori((high + GAP) / (row + GAP)), FEWEST, MOST)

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
	return H.row([LookPicture.of(People.look_of(one.someone.id), 28), H.label("@" + one.someone.name, &"Bold", { &"size_flags_horizontal": H.FILL })])

static func list(found: Array[Dictionary], picked: int, on_pick: Callable) -> Dictionary:
	return UiScroll.beside_bar(H.column(range(found.size()).map(func(i: int) -> Dictionary:
		return H.button("", &"SuggestionOn" if i == picked else &"Suggestion", on_pick.bind(found[i]), { &"focus_mode": Control.FOCUS_NONE, &"seen": i == picked }, _inner(found[i]))
	), GAP, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL }), {}, true)
