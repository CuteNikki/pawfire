class_name UiKept
extends MarginContainer
# Pages in the same place, one of which is seen. A new one is made where nobody sees it, over a few frames if it takes that long,
# while the one before stays. So nothing stands still for it, and no page comes in bit by bit. Some stay here once they are made,
# which makes it quick to go back to them, and some can be made before anyone asks for them.

# How long making a page may take in one frame, in microseconds: while the player waits for it, and ahead of time
const WAITED_FOR := 6000
# Where frames take long anyway, it's as much of one, or it would take too many of them
const PART_OF_LONG := 0.3
const AHEAD := 2000
# How long it takes until it begins with those, in seconds, for what was just opened to be there first
const RESTS := 0.4

# There's a new one to see, or null once there's none
signal turned(key: Variant)

# `shown` is the key of the one to see, or null for none, and `page` what's on it: see H. `keeps` are the keys of those that stay,
# and `ahead` has a function for each of those to be made ahead of time, which returns what's on it.
var pages := {}:
	set(next):
		pages = next
		if is_inside_tree(): _turn()

# What's in it, by its key
var _held := {}
# What is still to be made of those that aren't complete
var _unmade := {}
var _seen: Variant = null
var _rest := 0.0
# In which frame it last made some of it, as each only has time for that once
var _made_in := -1

func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE
func _enter_tree() -> void: _turn()

func _turn() -> void:
	var keeps: Array = pages.get(&"keeps", [])
	var shown: Variant = pages.shown
	for key: Variant in _held.keys(): if key != shown and key != _seen and not key in keeps: _drop(key)
	_rest = RESTS
	set_process(true)
	if shown == null: _see(null)
	elif not shown in _held:
		_begin(shown, pages.page)
		if H.later == null: _go_on(shown, _time_for_it())
		else:
			# A part of a page that is made that way itself, and isn't seen before all of it is there
			H.later.append(_see.bind(shown))
			H.later.append_array(_unmade[shown].left)
			_unmade.erase(shown)
	elif not shown in _unmade:
		H.fill(_held[shown], pages.page)
		_see(shown)

func _drop(key: Variant) -> void:
	var old: Node = _held[key]
	_held.erase(key)
	_unmade.erase(key)
	remove_child(old)
	old.queue_free()

func _begin(key: Variant, page: Variant) -> void:
	var holder := MarginContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.visible = false
	_held[key] = holder
	_unmade[key] = { left = [H.fill_later.bind(holder, page)], page = page }
	add_child(holder)

func _time_for_it() -> int: return maxi(WAITED_FOR, int(get_process_delta_time() * PART_OF_LONG * 1_000_000))

func _go_on(key: Variant, most: int) -> void:
	_made_in = Engine.get_process_frames()
	var from := Time.get_ticks_usec()
	# Nobody waits for a frame without a screen
	var has_all_day := DisplayServer.get_name() == "headless"
	var others: Variant = H.later
	var left: Array = _unmade[key].left
	H.later = left
	while left and (has_all_day or Time.get_ticks_usec() - from < most):
		var next: Callable = left.pop_back()
		if next.is_valid(): next.call()
	H.later = others
	if left: return
	var page: Variant = _unmade[key].page
	_unmade.erase(key)
	if key != pages.shown: return
	# Finding its place takes a while, too, so that has the next frame for itself if this one was long
	if not has_all_day and Time.get_ticks_usec() - from > most / 2.0: _unmade[key] = { left = [], page = page }
	else: _finish(key, page)

func _finish(key: Variant, page: Variant) -> void:
	# Something may have changed since it began
	if not is_same(page, pages.page): H.fill(_held[key], pages.page)
	_see(key)

func _process(seconds: float) -> void:
	if pages.shown in _unmade:
		if _made_in != Engine.get_process_frames(): _go_on(pages.shown, _time_for_it())
		return
	_rest -= seconds
	if _rest > 0 or not is_visible_in_tree(): return
	var ahead: Dictionary = pages.get(&"ahead", {})
	for key: Variant in ahead:
		if key in _held and not key in _unmade: continue
		if not key in _held: _begin(key, ahead[key].call())
		_go_on(key, AHEAD)
		return
	set_process(false)

func _see(key: Variant) -> void:
	if key == _seen: return
	var before: Variant = _seen
	_seen = key
	if before != null: _held[before].visible = false
	if key != null:
		_held[key].visible = true
		_to_top(_held[key])
	if before != null and not before in pages.get(&"keeps", []): _drop(before)
	turned.emit(key)

# Whoever comes back to a page starts at its top, as on a new one
static func _to_top(node: Node) -> void:
	if node is UiScroll: node.go_to_top()
	for child in node.get_children(): _to_top(child)
