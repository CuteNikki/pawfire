class_name UiEqual
extends Container
# Buttons next to each other, all as wide as the others, as many to a line as there's room for. What's left over takes all of the last
# line. None of them is ever wider than there's room, or has its words cut off for that.

const GAP := 8.0

# How many are next to each other at most
var most := 2:
	set(next):
		most = next
		update_minimum_size()
		queue_sort()

func _init() -> void: mouse_filter = MOUSE_FILTER_PASS

func _shown() -> Array: return get_children().filter(func(one: Node) -> bool: return one is Control and one.visible)

static func _widest(all: Array) -> float: return all.map(func(one: Control) -> float: return one.get_combined_minimum_size().x).max() if all else 0.0

func _lines() -> Array:
	var all := _shown()
	var count := clampi(floori((size.x + GAP) / (_widest(all) + GAP)), 1, most)
	return range(0, all.size(), count).map(func(i: int) -> Array: return all.slice(i, i + count))

func _get_minimum_size() -> Vector2:
	return Vector2(_widest(_shown()), _lines().reduce(func(sum: float, line: Array) -> float: return sum + UiLines._high(line) + GAP, -GAP) if _shown() else 0.0)

func _notification(what: int) -> void:
	# How many lines it takes is only known once it has its width
	if what == NOTIFICATION_RESIZED: update_minimum_size()
	if what != NOTIFICATION_SORT_CHILDREN: return
	var down := 0.0
	for line: Array in _lines():
		var share := (size.x - GAP * (line.size() - 1)) / line.size()
		var high := UiLines._high(line)
		for i: int in line.size():
			# In whole pixels, all of them together as wide as there's room
			var from := roundf(i * (share + GAP))
			fit_child_in_rect(line[i], Rect2(from, down, roundf(i * (share + GAP) + share) - from, high))
		down += high + GAP
