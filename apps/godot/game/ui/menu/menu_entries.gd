class_name MenuEntries
# What there is to open in a menu, and what there is to know about it already

# In more than one column, there's room for the larger ones on any laptop
static func _high(columns: int, is_tight: bool) -> int: return 44 if Ui.is_small() else 48 if is_tight or Ui.is_short() and columns == 1 else 56
# On the menu that the game opens with, and on the one while playing
static func columns(is_home: bool) -> int:
	const THREE := 570
	# Beside the character there's only half of it
	if Ui.is_small(): return 3 if Ui.size.x >= (THREE * 1.4 if is_home and Ui.is_flat() else THREE) else 2
	return 2 if Ui.is_low() and not is_home else 1

# What most open the menu for
static func main(title: String, status: String, on_press: Callable, set_on := {}) -> Dictionary:
	return H.button("", &"Main", on_press, { &"least": Vector2(0, 52 if Ui.is_small() else 64), &"accessibility_name": title }.merged(set_on, true), H.column([
		H.label(title, &"OnPrimaryLarge", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_CENTER }),
		H.label(status, &"OnPrimary", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_CENTER, &"size_flags_horizontal": H.FILL }),
	], 0, { &"alignment": BoxContainer.ALIGNMENT_CENTER }))

# Around an icon. Small menus have no room for it.
static func circle(inner: Dictionary, side := 40) -> Dictionary:
	return H.of(UiCircle, { &"custom_minimum_size": Vector2(side, side), &"size_flags_vertical": H.MIDDLE }, inner)

# An icon's name, or something that is round already
static func picture(icon: Variant, side: int, icon_side: int) -> Dictionary:
	if icon is Dictionary: return icon
	return H.of(CenterContainer, { &"custom_minimum_size": Vector2(24, 24), &"size_flags_vertical": H.MIDDLE }, H.icon(icon, icon_side)) if Ui.is_small() else circle(H.icon(icon, icon_side), side)

# Something to open. `more` may have `asks`, for what waits for an answer, the `action` whose key opens it too, and a `mark`.
# It's as high as `entries` makes it.
static func entry(icon: Variant, title: String, status: Variant, on_press: Callable, more := {}) -> Dictionary:
	var is_small := Ui.is_small()
	return H.button("", &"Entry", on_press, {
		&"mark": more.get(&"mark", &""), &"size_flags_horizontal": H.FILL, &"accessibility_name": title,
	}, [H.row([
		picture(icon, 40, 16),
		H.column([
			H.label(title, &"Bold" if is_small else &"BoldLarge", { &"size_flags_horizontal": H.FILL }),
			null if is_small else H.label(status if status != null else "", &"Muted", { &"size_flags_horizontal": H.FILL }),
		], 2, { &"size_flags_horizontal": H.FILL, &"alignment": BoxContainer.ALIGNMENT_CENTER }),
		_dot(H.MIDDLE, H.MIDDLE) if more.get(&"asks", false) and not is_small else null,
		KeyCap.menu(more.action) if more.has(&"action") else null,
		null if is_small else H.icon(&"chevron-right", 16, &"muted-foreground"),
	], (4 if Ui.is_tiny() else 6) if is_small else 12),
		# In the corner, for the title to keep its room
		H.of(MarginContainer, { &"theme_override_constants/margin_right": -4, &"theme_override_constants/margin_top": 2 }, _dot(Control.SIZE_SHRINK_END, 0)) if more.get(&"asks", false) and is_small else null,
	])

static func _dot(across: int, down: int) -> Dictionary: return H.panel(&"Dot", null, { &"custom_minimum_size": Vector2(10, 10), &"size_flags_horizontal": across, &"size_flags_vertical": down })

# In columns, as many as there's room for. One left over takes all of its line. `is_tight` is for more than there usually is.
static func entries(children: Array, columns: int, is_tight := false) -> Dictionary:
	var shown := children.filter(func(one: Variant) -> bool: return one != null)
	for one: Dictionary in shown: one.set[&"least"] = Vector2(0, _high(columns, is_tight))
	return _in_columns(shown, columns, 4 if is_tight else 6 if Ui.is_tiny() else 8)

static func _in_columns(children: Array, columns: int, gap: int) -> Dictionary:
	return H.lines(children, range(0, children.size(), columns).map(func(i: int) -> Array: return range(i, mini(i + columns, children.size()))), Vector2(gap, gap))

# Below the rest, for what isn't about the game. At the very end of a page that's higher than what's on it.
static func footer(children: Array, is_last := false) -> Dictionary:
	var shown := children.filter(func(one: Variant) -> bool: return one != null)
	# More than three of them would be too high for a usual window
	const HIGH := 3
	var columns := 2 if shown.size() > HIGH and not Ui.is_small() else 1
	if Ui.is_small() and not Ui.size.x < 640: columns = shown.size()
	return H.column([H.line(), _in_columns(shown, columns, 4)], 8 if Ui.is_small() else 16, { &"size_flags_vertical": Control.SIZE_EXPAND | Control.SIZE_SHRINK_END } if is_last else {})

static func footer_entry(icon: Variant, title: String, on_press: Callable, more := {}) -> Dictionary:
	return H.button("", &"FooterEntry", on_press, { &"least": Vector2(0, 44), &"mark": more.get(&"mark", &""), &"size_flags_horizontal": H.FILL, &"accessibility_name": title }, H.row([
		H.room(Vector4.ZERO if Ui.is_small() else Vector4(4, 0, 4, 0), picture(icon, 32, 16)),
		H.label(title, &"Bold", { &"size_flags_horizontal": H.FILL }),
	], 6 if Ui.is_small() else 12))

static func count(number: int, one: String, many := "") -> String:
	return "%d %s" % [number, one if number == 1 else many if many else one + "s"]
