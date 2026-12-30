class_name UiLines
extends Container
# Lines below each other, and in each of them what's next to each other, like rows in a column. All of it is right in here, so that a
# phone that's turned can have other lines: what's made anew for that loses the focus, and what someone is typing with it.

# The numbers of what's in each line
var lines: Array = []:
	set(next):
		lines = next
		update_minimum_size()
		queue_sort()
# Between what's next to each other, and between the lines
var gaps := Vector2.ZERO:
	set(next):
		gaps = next
		update_minimum_size()
		queue_sort()

func _init() -> void: mouse_filter = MOUSE_FILTER_PASS

# Not all of it is there yet while a page is made bit by bit
func _shown() -> Array:
	return lines.map(func(line: Array) -> Array: return line.filter(func(i: int) -> bool: return i < get_child_count() and get_child(i).visible).map(get_child)).filter(func(line: Array) -> bool: return not line.is_empty())

static func _high(line: Array) -> float: return line.map(func(one: Control) -> float: return one.get_combined_minimum_size().y).max()

func _get_minimum_size() -> Vector2:
	var needed := Vector2(0, -gaps.y)
	for line: Array in _shown():
		var wide: float = line.reduce(func(sum: float, one: Control) -> float: return sum + one.get_combined_minimum_size().x + gaps.x, -gaps.x)
		needed = Vector2(maxf(needed.x, wide), needed.y + _high(line) + gaps.y)
	return needed.max(Vector2.ZERO)

# As wide as each is, and those that are to grow share the rest, if none of them needs more than that
func _widths(line: Array) -> Array:
	var widths := line.map(func(one: Control) -> float: return one.get_combined_minimum_size().x)
	var growing := range(line.size()).filter(func(i: int) -> bool: return line[i].size_flags_horizontal & SIZE_EXPAND)
	var share := 0.0
	while growing:
		var left := size.x - gaps.x * (line.size() - 1)
		for i: int in line.size(): if i not in growing: left -= widths[i]
		share = left / growing.size()
		var fitting := growing.filter(func(i: int) -> bool: return widths[i] <= share)
		if fitting.size() == growing.size(): break
		growing = fitting
	# In whole pixels, all of them together as wide as there's room
	var part := 0.0
	for i: int in growing:
		widths[i] = floorf(part + share) - floorf(part)
		part += share
	return widths

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN: return
	var down := 0.0
	for line: Array in _shown():
		var widths := _widths(line)
		var high := _high(line)
		var across := 0.0
		for i: int in line.size():
			fit_child_in_rect(line[i], Rect2(across, down, widths[i], high))
			across += widths[i] + gaps.x
		down += high + gaps.y
