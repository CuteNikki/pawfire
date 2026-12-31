class_name Suggestions
# What to finish the typed text with, in place of the messages

# How many there are to be seen at once at most, before they scroll
const MOST := 8
const GAP := 2
const ROOM := 5
const SIDES := 10
const FACE := 28
const SMALL_ICON := 16
const RECENT_ICON := 14

# How high one of them is with two lines, and with a face
static func _row() -> float:
	var row := ROOM * 2.0
	for size: int in [UiTheme.TEXT, UiTheme.TEXT_SMALL]: row += ceilf(UiFonts.of(&"sans", 400).get_height(size))
	return row
static func _with_face() -> float: return FACE + ROOM * 2.0

# How many of them fit without any being cut off. Never less than a few, for whoever has the same name as someone else to be seen as well.
const FEWEST := 3
static func fitting(high: float) -> int: return clampi(floori((high + GAP) / (_row() + GAP)), FEWEST, MOST)

static func _two_lines(title: String, more: String, about: String, icon := &"") -> Dictionary:
	return H.column([H.row([
		H.label(title, &"Bold"), H.label(more, &"", { &"size_flags_horizontal": H.FILL }) if more else null,
		H.space() if icon and not more else null, H.icon(icon, RECENT_ICON, &"muted-foreground") if icon else null,
	], 4), H.text(about, &"Small")], 0)

static func _inner(one: Dictionary) -> Dictionary:
	if one.has("someone"): return H.row([LookPicture.of(People.look_of(one.someone.id), FACE), _name(one.someone, one.get("is_shared", false))])
	if one.has("writes"): return H.row([MenuEntries.circle(H.icon(&"headset"), FACE), H.label("Party", &"Bold")])
	if one.has("leads_on"): return _in_help(one)
	return _two_lines(one.title, one.example, one.about, &"history" if one.get("is_recent", false) else &"")

# Someone's name. If others have it too, there's also what tells them apart. How far away they are is always there as a whole, however long their
# name is, as that may be all of it.
static func _name(someone: Dictionary, is_shared: bool) -> Dictionary:
	var words := WhoIsWho.words(someone, false, false) if is_shared else ""
	var way := WhoIsWho.how_far(someone) if is_shared else ""
	return H.column([
		H.row([H.label("@" + someone.name, &"Bold", { &"size_flags_horizontal": H.FILL }), H.label(way, &"Small") if way else null], 6),
		H.text(words, &"Small") if words else null,
	], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE })

# One of a list that leads on to others, see HelpOption
static func _in_help(one: Dictionary) -> Dictionary:
	# What comes after it is worth more than its other names
	var has_room: bool = one.get("also") and not (one.example and Ui.is_narrow())
	return H.row([
		MenuEntries.circle(H.icon(one.icon, SMALL_ICON, &"primary-icon"), FACE) if one.has("icon") else null,
		H.column([
			H.row([H.label(one.title, &"Bold"), H.label(one.example, &"Muted", { &"size_flags_horizontal": H.FILL }), H.label(one.also, &"Small") if has_room else null], 6),
			H.text(one.about, &"Small"),
		], 0, { &"size_flags_horizontal": H.FILL }),
		H.icon(&"chevron-right", SMALL_ICON, &"muted-foreground") if one.leads_on else null,
	])

# Something with its title above it, which leads back to the list that led there
const HEAD := 32
static func below(heading: Dictionary, back: Callable, inner: Dictionary) -> Dictionary:
	if not heading.get("title"): return inner
	return H.column([H.button("", &"Suggestion", back, { &"focus_mode": Control.FOCUS_NONE, &"least": Vector2(0, HEAD), &"accessibility_name": "Back" }, H.row([
		H.icon(&"chevron-left", SMALL_ICON, &"primary-icon"), H.label(heading.title, &"Bold"), H.label(heading.also, &"Small", { &"size_flags_horizontal": H.FILL }),
	], 6)), inner], 0, { &"size_flags_vertical": H.FILL })

# `on_made` gets the column with all of them
static func list(found: Array[Dictionary], picked: int, high: float, on_pick: Callable, on_made: Callable) -> Dictionary:
	var row := _row() if found[0].has("title") else _with_face()
	return UiScroll.beside_bar(H.made(H.column(range(found.size()).map(func(i: int) -> Dictionary:
		return H.button("", &"SuggestionOn" if i == picked else &"Suggestion", on_pick.bind(found[i]), { &"focus_mode": Control.FOCUS_NONE }, _inner(found[i]))
	), GAP, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL }), on_made), { &"highest": (row + GAP) * fitting(high) - GAP }, true)

# What comes next where there's nothing to pick from, as high as one of them
static func hint(what: Dictionary) -> Dictionary: return H.room(Vector4(SIDES, ROOM, SIDES, ROOM), _two_lines(what.title, "", what.about))
