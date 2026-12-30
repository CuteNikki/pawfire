class_name Tabs
# What tabs are called where there is less room
const SHORTER := { "Time and weather": "Weather" }

# Tabs, all of them as wide, with what's in the picked one below, which scrolls on its own

static func bar(names: Array, picked: String, on_pick: Callable, are_short := false) -> Dictionary:
	# Five of them don't fit on a phone otherwise
	var is_tight := not are_short and Ui.size.x < 640
	# Nor does a long name next to others, or five of them if one is longer, anywhere
	var by_length := is_tight or names.size() > 4 or names.any(func(name: String) -> bool: return name in SHORTER)
	# The menu that the game opens with is narrow on every screen
	var is_short := is_tight or names.size() > 4 and UiState.the.is_in_menu()
	return H.panel(&"Track", H.row(names.map(func(name: String) -> Dictionary:
		var words: String = SHORTER.get(name, name) if is_short else name
		return H.button(words, StringName(("Tab" if name != picked else "TabOn") + ("Small" if is_tight else "")), on_pick.bind(name), { &"least": Vector2(0, 28), &"size_flags_horizontal": H.FILL, &"size_flags_stretch_ratio": words.length() + 2.0 if by_length else 1.0 })
	), 0))

# `panels` are [name, what's in it, a gap of its own] each, the last of which may be missing. A single one needs no tabs, and `are_short` is for names that always fit.
# With `makes`, which returns what's in the one with a name, all of them stay once they were seen, and are made before that: see UiKept.
static func of(panels: Array, picked: String, on_pick: Callable, gap := 16, are_short := false, makes := Callable()) -> Dictionary:
	var shown: Array = panels[0]
	for one: Array in panels: if one[0] == picked: shown = one
	var pages := { &"shown": shown[0], &"page": UiScroll.around(shown[1], shown[2] if shown.size() > 2 else gap) }
	if makes.is_valid():
		pages.keeps = panels.map(func(one: Array) -> String: return one[0])
		pages.ahead = {}
		for name: String in pages.keeps: pages.ahead[name] = func() -> Dictionary: return UiScroll.around(makes.call(name), gap)
	return H.column([
		bar(panels.map(func(one: Array) -> String: return one[0]), shown[0], on_pick, are_short) if panels.size() > 1 else null,
		H.of(UiKept, { &"pages": pages, &"size_flags_vertical": H.FILL }),
	], 16, { &"size_flags_vertical": H.FILL })
