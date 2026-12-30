class_name Rows
# Settings and the like, one below the other: H elements for each kind of row

# What there is to pick or drag, next to its name
const WIDE := 320
const NARROWEST := 560

# Whether there's room for that next to the name
static func is_wide() -> bool: return Ui.size.x >= NARROWEST and not UiState.the.is_in_menu() and not UiState.the.asking

# The narrowest phones have less of everything
static func is_tight() -> bool: return Ui.size.x < 346
static func side() -> float: return 12.0 if is_tight() else 16.0

# Those that belong together. `more` may have `about`, for what to know about all of them, and a `button` next to the title.
static func group(title: String, children: Array, more := {}) -> Dictionary:
	var rows: Array = []
	var shown := _flat(children)
	for i in shown.size(): rows.append([H.line() if i > 0 else null, shown[i]])
	return H.column([
		H.row([H.label(title, &"BoldLarge", { &"size_flags_horizontal": H.FILL }), more.get(&"button")], 16, { &"custom_minimum_size": Vector2(0, 24) }) if title else null,
		more.get(&"about"),
		H.panel(&"Group", H.column(rows, 0)),
	], 8)

static func _flat(children: Array) -> Array:
	var found := []
	for one: Variant in children:
		if one is Array: found.append_array(_flat(one))
		elif one != null: found.append(one)
	return found

# How far what's in a row is from the lines above and below it, as in rows with a switch
const DOWN := 14
static func inset(inner: Variant, down := DOWN) -> Dictionary: return H.room(Vector4(side(), down, side(), down), inner)

static func _name(label: String, about := "") -> Dictionary:
	return H.column([H.text(label, &"Bold"), H.text(about, &"Muted") if about else null], 2, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE })

# Something short at the end of a row, next to its name
static func row(label: String, children: Variant) -> Dictionary:
	return inset(H.row([H.label(label, &"Bold", { &"size_flags_horizontal": H.FILL }), children], 16, { &"custom_minimum_size": Vector2(0, 32) }), 10)

# Something to do, with a button for it at the end
static func button_row(label: String, about: String, button: Dictionary) -> Dictionary: return inset(H.row([_name(label, about), H.of(VBoxContainer, { &"size_flags_vertical": H.MIDDLE }, button)], 16))

# On or off. All of the row turns it.
static func switch_row(label: String, value: bool, on_change: Callable, about := "", is_off := false, is_rash := false) -> Dictionary:
	return H.button("", &"SwitchRow", func() -> void: on_change.call(not value), { &"is_off": is_off, &"is_rash": is_rash, &"least": Vector2(0, 48), &"accessibility_name": label, &"clicks": &"switch_off" if value else &"switch_on" }, H.row([
		_name(label, about),
		H.of(TextureRect, { &"texture": UiTheme.switch_picture(value), &"stretch_mode": TextureRect.STRETCH_KEEP, &"size_flags_vertical": H.MIDDLE }),
	], 16))

# Anything else to pick from or to do, as wide as in the rows around it
static func wide_row(label: String, children: Variant, about := "", is_off := false) -> Dictionary:
	var set_on := { &"modulate": Color(1, 1, 1, 0.4 if is_off else 1.0) }
	if not is_wide(): return inset(H.column([_name(label, about), children], 8, set_on))
	return inset(H.row([_name(label, about), H.column(children, 8, { &"custom_minimum_size": Vector2(WIDE, 0), &"size_flags_vertical": H.MIDDLE })], 24, set_on))

static func _columns(options: Array, names: Dictionary) -> int:
	# Five long words don't fit next to each other
	const LONG := 7
	var is_long := options.any(func(option: Variant) -> bool: return names[option].length() > LONG)
	return { 2: 2, 4: 4, 5: 5 if is_wide() and not is_long else 3, 7: 4 if is_wide() else 3, 8: 3 if is_tight() else 4 }.get(options.size(), 3)

# Buttons around which there's a track. `is_on` tells which are picked.
static func track(options: Array, names: Dictionary, is_on: Callable, on_press: Callable, is_off := func(_option: Variant) -> bool: return false) -> Dictionary:
	return H.panel(&"Track", H.grid(_columns(options, names), options.map(func(option: Variant) -> Dictionary:
		return H.button(names[option], &"OptionOn" if is_on.call(option) else &"Option", on_press.bind(option), { &"least": Vector2(0, 28), &"size_flags_horizontal": H.FILL, &"is_off": is_off.call(option) })
	), 4))

# Words to pick one from
static func pick_row(label: String, names: Dictionary, options: Array, value: Variant, on_change: Callable, about := "", is_off := false) -> Dictionary:
	var pick := func(option: Variant) -> void: if option != value: on_change.call(option)
	return wide_row(label, track(options, names, func(option: Variant) -> bool: return option == value, pick, func(_option: Variant) -> bool: return is_off), about)

# Words to pick a few from
static func picks_row(label: String, names: Dictionary, options: Array, most: int, picked: Array, on_change: Callable, about := "") -> Dictionary:
	var toggle := func(option: Variant) -> void: on_change.call(picked.filter(func(one: Variant) -> bool: return one != option) if option in picked else picked + [option])
	return wide_row(label, track(options, names, func(option: Variant) -> bool: return option in picked, toggle, func(option: Variant) -> bool: return not option in picked and picked.size() >= most), about)

# A value to drag. `limits` are { least, most, step }, `text` says it the way players read it. `more` may have `about`, `is_off`,
# `below` for what else belongs to it, and `on_let_go` for once they let go of it.
static func slider_row(label: String, value: float, limits: Dictionary, text: String, on_change: Callable, more := {}) -> Dictionary:
	return wide_row(label, [H.row([
		slider(label, value, limits, on_change, more),
		H.label(text, &"MutedNumber", { &"custom_minimum_size": Vector2(40, 0), &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT }),
	], 12), more.get(&"below")], more.get(&"about", ""), more.get(&"is_off", false))

static func slider(label: String, value: float, limits: Dictionary, on_change: Callable, more := {}) -> Dictionary:
	return H.of(UiSlider, {
		&"min_value": limits.least, &"max_value": limits.most, &"step": limits.step, &"shown": value, &"editable": not more.get(&"is_off", false), &"accessibility_name": label,
	}, null, { &"picked": on_change, &"let_go": more.get(&"on_let_go", func(_value: float) -> void: pass) })
