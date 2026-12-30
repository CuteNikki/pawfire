class_name KeysRow
extends Container
# What something does, and at the end of the row all there is to press for it. If the first of them, the name, had too little room next
# to that, what to press goes on in more lines.

# Between the two, and between what's next to each other or in the next line
const GAP := 16.0
const BETWEEN := 4.0
# How much of the row a long name has at least
const LEAST := 0.35

func _init() -> void: mouse_filter = MOUSE_FILTER_PASS

static func _wide(line: Array) -> float:
	return line.reduce(func(sum: float, one: Control) -> float: return sum + one.get_combined_minimum_size().x + BETWEEN, -BETWEEN)

static func _high(line: Array) -> float: return line.map(func(one: Control) -> float: return one.get_combined_minimum_size().y).max()

static func _broken(keys: Array, room: float) -> Array:
	var lines := [[]]
	for one: Control in keys:
		if lines.back() and _wide(lines.back() + [one]) > room: lines.append([])
		lines.back().append(one)
	return lines

func _lines() -> Array:
	var keys := get_children().slice(1)
	# Nobody knows how wide it is before it was laid out
	if not size.x: return [keys]
	var label: Label = get_child(0)
	var name_wide := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
	var room := size.x - GAP - minf(ceilf(name_wide), size.x * LEAST)
	var lines := _broken(keys, room)
	# As even as they can be, instead of one that's left alone in the last line
	for i in keys.size():
		var narrower := _broken(keys, lines.map(_wide).max() - 1)
		if narrower.size() > lines.size(): break
		lines = narrower
	return lines

func _get_minimum_size() -> Vector2:
	# It's made one after the other
	if get_child_count() < 2: return Vector2.ZERO
	var label: Vector2 = get_child(0).get_combined_minimum_size()
	var widest: float = get_children().slice(1).map(func(one: Control) -> float: return one.get_combined_minimum_size().x).max()
	var high: float = _lines().reduce(func(sum: float, line: Array) -> float: return sum + _high(line) + BETWEEN, -BETWEEN)
	return Vector2(label.x + GAP + widest, maxf(label.y, high))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: update_minimum_size()
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() < 2: return
	var lines := _lines()
	var wide: float = lines.map(_wide).max()
	fit_child_in_rect(get_child(0), Rect2(0, 0, size.x - GAP - wide, size.y))
	var down := roundf((size.y - lines.reduce(func(sum: float, line: Array) -> float: return sum + _high(line) + BETWEEN, -BETWEEN)) / 2)
	for line: Array in lines:
		var high := _high(line)
		var across := size.x - _wide(line)
		for one: Control in line:
			var its_wide := one.get_combined_minimum_size().x
			fit_child_in_rect(one, Rect2(across, down, its_wide, high))
			across += its_wide + BETWEEN
		down += high + BETWEEN
