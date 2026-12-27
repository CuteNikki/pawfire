class_name MenuEntries
# What there is to open in a menu, and what there is to know about it already

# From this many pixels of the page on, there's room for all of the larger ones
const ROOMY := 864

# What most open the menu for
static func main(title: String, status: String, on_press: Callable, set_on := {}) -> Dictionary:
	return H.button("", &"Main", on_press, { &"least": Vector2(0, 52 if Ui.is_small() else 64), &"accessibility_name": title }.merged(set_on, true), H.column([
		H.label(title, &"OnPrimaryLarge", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_CENTER }),
		H.label(status, &"OnPrimary", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_CENTER, &"size_flags_horizontal": H.FILL }),
	], 0, { &"alignment": BoxContainer.ALIGNMENT_CENTER }))

# Around an icon. Small menus have no room for it.
static func circle(inner: Dictionary, side := 40) -> Dictionary:
	return H.panel(&"Circle", H.of(CenterContainer, {}, inner), { &"custom_minimum_size": Vector2(side, side), &"size_flags_vertical": H.MIDDLE, &"clip_children": Control.CLIP_CHILDREN_AND_DRAW })

# An icon's name, or something that is round already
static func picture(icon: Variant, side: int, icon_side: int) -> Dictionary:
	if icon is Dictionary: return icon
	return H.icon(icon, icon_side) if Ui.is_small() else circle(H.icon(icon, icon_side), side)

# Something to open. `more` may have `asks`, for what waits for an answer, the `action` whose key opens it too, and a `mark`.
static func entry(icon: Variant, title: String, status: Variant, on_press: Callable, more := {}) -> Dictionary:
	var is_small := Ui.is_small()
	return H.button("", &"Entry", on_press, {
		&"least": Vector2(0, 44 if is_small else 56 if Ui.size.y >= ROOMY else 48), &"mark": more.get(&"mark", &""), &"size_flags_horizontal": H.FILL, &"accessibility_name": title,
	}, H.row([
		picture(icon, 40, 20),
		H.column([
			H.label(title, &"Bold" if is_small else &"BoldLarge", { &"size_flags_horizontal": H.FILL }),
			null if is_small else H.label(status if status != null else "", &"Muted", { &"size_flags_horizontal": H.FILL }),
		], -2, { &"size_flags_horizontal": H.FILL, &"alignment": BoxContainer.ALIGNMENT_CENTER }),
		H.panel(&"Dot", null, { &"custom_minimum_size": Vector2(10, 10), &"size_flags_vertical": H.MIDDLE }) if more.get(&"asks", false) else null,
		KeyCap.menu(more.action) if more.has(&"action") else null,
		null if is_small else H.icon(&"chevron-right", 16, &"muted-foreground"),
	], (4 if Ui.is_tiny() else 6) if is_small else 12))

# In columns, as many as there's room for. One left over takes all of its line.
static func entries(children: Array, columns: int) -> Dictionary:
	var gap := 8
	var shown := children.filter(func(one: Variant) -> bool: return one != null)
	var rows: Array = []
	for i in range(0, shown.size(), columns): rows.append(H.row(shown.slice(i, i + columns), gap))
	return H.column(rows, gap)

# Below the rest, for what isn't about the game
static func footer(children: Variant) -> Dictionary:
	return H.column([H.line(), H.row(children, 4) if Ui.is_small() and not Ui.size.x < 640 else H.column(children, 4)], 8 if Ui.is_small() else 16)

static func footer_entry(icon: Variant, title: String, on_press: Callable, more := {}) -> Dictionary:
	return H.button("", &"FooterEntry", on_press, { &"least": Vector2(0, 40 if Ui.is_small() else 44), &"mark": more.get(&"mark", &""), &"size_flags_horizontal": H.FILL, &"accessibility_name": title }, H.row([
		H.room(Vector4.ZERO if Ui.is_small() else Vector4(4, 0, 4, 0), picture(icon, 32, 20 if Ui.is_small() else 16)),
		H.label(title, &"Bold", { &"size_flags_horizontal": H.FILL }),
	], 6 if Ui.is_small() else 12))

static func count(number: int, one: String, many := "") -> String:
	return "%d %s" % [number, one if number == 1 else many if many else one + "s"]
