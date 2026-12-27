class_name Tabs
# Tabs, all of them as wide, with what's in the picked one below, which scrolls on its own

static func bar(names: Array, picked: String, on_pick: Callable, are_short := false) -> Dictionary:
	# Five of them don't fit on a phone otherwise
	var is_tight := not are_short and Ui.size.x < 640
	return H.panel(&"Track", H.row(names.map(func(name: String) -> Dictionary:
		return H.button(name, StringName(("Tab" if name != picked else "TabOn") + ("Small" if is_tight else "")), on_pick.bind(name), { &"least": Vector2(0, 28), &"size_flags_horizontal": H.FILL, &"size_flags_stretch_ratio": name.length() + 2.0 if is_tight else 1.0 })
	), 0))

# `panels` are [name, what's in it] each. A single one needs no tabs, and `are_short` is for names that always fit.
static func of(panels: Array, picked: String, on_pick: Callable, gap := 16, are_short := false) -> Dictionary:
	var shown: Array = panels[0]
	for one: Array in panels: if one[0] == picked: shown = one
	return H.column([
		bar(panels.map(func(one: Array) -> String: return one[0]), shown[0], on_pick, are_short) if panels.size() > 1 else null,
		H.keyed(shown[0], UiScroll.around(shown[1], gap)),
	], 16, { &"size_flags_vertical": H.FILL })
