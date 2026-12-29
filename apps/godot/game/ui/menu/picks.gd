class_name Picks
# What there is to pick for a character: colors, words and faces, with what's picked above them

static func _group(label: String, value: String, inner: Dictionary, is_off := false) -> Dictionary:
	return H.column([H.row([H.label(label + ":", &"Bold"), H.label(value, &"MutedBold")], 4), inner], 6, { &"modulate": Color(1, 1, 1, 0.4 if is_off else 1.0) })

# The color of one part of the player's character: those that LookNames has names for, and at the end any other
static func swatches(label: String, names: Dictionary, part: String, on_pick: Callable, is_off := false) -> Dictionary:
	const COLUMNS := 10
	const OWN := "Your own"
	var value: String = UiState.the.look[part]
	var paint := func(option: String) -> Color: return Looks.color_of(Looks.OPTIONS[part], option)
	var all: Array = names.keys().map(func(option: String) -> Dictionary: return H.of(UiRound, {
		&"paint": paint.call(option), &"is_picked": option == value, &"disabled": is_off, &"tooltip_text": names[option], &"accessibility_name": names[option],
	}, null, { &"pressed": on_pick.bind(option) }))
	var is_own := not names.has(value)
	all.append(H.of(OwnColor, {
		&"paint": paint.call(value) if is_own else Color.TRANSPARENT, &"is_picked": is_own, &"disabled": is_off, &"tooltip_text": "Mix your own", &"accessibility_name": "Mix your own",
		&"mixer": { &"value": func() -> Color: return paint.call(UiState.the.look[part]), &"on_pick": on_pick },
	}))
	for i in range(all.size(), ceili(all.size() / float(COLUMNS)) * COLUMNS): all.append(H.of(Control, { &"size_flags_horizontal": H.FILL }))
	return _group(label, "-" if is_off else OWN if is_own else names[value], H.grid(COLUMNS, all, 6), is_off)

static func words(label: String, names: Dictionary, value: String, on_pick: Callable, is_off := false, columns := 3) -> Dictionary:
	# Four of them only fit on a phone if they are smaller
	var kind := "Small" if columns > 3 and Ui.size.x < 640 else ""
	return _group(label, names[value], H.grid(columns, names.keys().map(func(option: String) -> Dictionary:
		return H.button(names[option], StringName(("ChoiceOn" if option == value else "Choice") + kind), on_pick.bind(option), { &"least": Vector2(0, 32), &"size_flags_horizontal": H.FILL, &"disabled": is_off })
	), 8), is_off)

static func faces(columns: int, looks: Array, names: Array, is_picked: Callable, on_pick: Callable, gap := 6) -> Dictionary:
	return H.grid(columns, range(looks.size()).map(func(i: int) -> Dictionary:
		return H.of(UiRound, { &"look": looks[i], &"is_picked": is_picked.call(i), &"tooltip_text": names[i], &"accessibility_name": names[i] }, null, { &"pressed": on_pick.bind(i) })
	), gap)

# Faces to pick an animal by
static func animals(label: String, value: String, on_pick: Callable) -> Dictionary:
	var species := Looks.SPECIES
	return _group(label, LookNames.SPECIES[value], faces(7, species.map(func(one: String) -> Dictionary: return Presets.ALL[one][0].look), species.map(func(one: String) -> String: return LookNames.SPECIES[one]), func(i: int) -> bool: return species[i] == value, func(i: int) -> void: on_pick.call(species[i])))
