class_name Tabs
extends Container
# Tabs next to each other, with what's in the picked one below, which scrolls on its own. This is the row of them: none of the words in
# it are ever cut off. Where they don't fit, those with a shorter name go by that, and then all of them get smaller.

# What tabs are called where there is less room
const SHORTER := { "Time and weather": "Weather" }

# What they are called with enough room
var names: Array = []:
	set(next):
		names = next
		queue_sort()
var picked := "":
	set(next):
		picked = next
		queue_sort()
# With shorter names and smaller words from the start, as on phones
var is_tight := false:
	set(next):
		is_tight = next
		queue_sort()
# Whether longer names get more room, or all of them the same
var by_length := false:
	set(next):
		by_length = next
		queue_sort()

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS

func _get_minimum_size() -> Vector2:
	var needed := Vector2.ZERO
	for one: Control in get_children(): needed = Vector2(needed.x + one.get_combined_minimum_size().x, maxf(needed.y, one.get_combined_minimum_size().y))
	return needed

func _notification(what: int) -> void: if what in [NOTIFICATION_SORT_CHILDREN, NOTIFICATION_THEME_CHANGED]: _sort()

func open_one() -> UiButton: return get_child(maxi(names.find(picked), 0))

func _kind_of(name: String, is_small: bool) -> StringName: return StringName(("TabOn" if name == picked else "Tab") + ("Small" if is_small else ""))

func _sort() -> void:
	# Not all of them are there yet while a page is made bit by bit
	var count := mini(names.size(), get_child_count())
	if count == 0: return
	var words: Array = []
	var needs: Array = []
	var is_small := false
	var needed := 0.0
	# The first of these that fits
	for how: Array in [[false, false], [true, false], [true, true]].slice(2 if is_tight else 0):
		is_small = how[1]
		words = names.map(func(name: String) -> String: return SHORTER.get(name, name) if how[0] else name)
		needs = range(names.size()).map(func(i: int) -> float: return _wide(words[i], _kind_of(names[i], is_small)))
		needed = needs.reduce(func(sum: float, one: float) -> float: return sum + one)
		if needed <= size.x: break
	var parts := words.map(func(one: String) -> float: return one.length() + 2.0 if by_length else 1.0)
	var all: float = parts.reduce(func(sum: float, one: float) -> float: return sum + one)
	var widths := parts.map(func(one: float) -> float: return one / all * size.x)
	# Each is as wide as its words then, and all get the same of what's left
	if range(names.size()).any(func(i: int) -> bool: return widths[i] < needs[i]): widths = needs.map(func(one: float) -> float: return one + (size.x - needed) / names.size())
	var at := 0.0
	for i in count:
		var tab: UiButton = get_child(i)
		tab.theme_type_variation = _kind_of(names[i], is_small)
		tab.text = words[i]
		fit_child_in_rect(tab, Rect2(roundf(at), 0, roundf(at + widths[i]) - roundf(at), size.y))
		at += widths[i]

# How wide a tab with these words has to be, with a pixel more as they are only in whole ones
func _wide(words: String, kind: StringName) -> float:
	return ceilf(get_theme_font(&"font", kind).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size", kind)).x + get_theme_stylebox(&"normal", kind).get_minimum_size().x) + 1

static func bar(names: Array, picked: String, on_pick: Callable, are_short := false) -> Dictionary:
	# Five of them don't fit on a phone otherwise
	var is_tight := not are_short and Ui.size.x < 640
	# Nor does a long name next to others, or five of them if one is longer, anywhere
	var by_length := is_tight or names.size() > 4 or names.any(func(name: String) -> bool: return name in SHORTER)
	return H.panel(&"Track", H.of(Tabs, { &"names": names, &"picked": picked, &"is_tight": is_tight, &"by_length": by_length }, names.map(func(name: String) -> Dictionary:
		return H.button(name, &"TabOn" if name == picked else &"Tab", on_pick.bind(name), { &"least": Vector2(0, 28), &"size_flags_horizontal": H.FILL })
	)))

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
