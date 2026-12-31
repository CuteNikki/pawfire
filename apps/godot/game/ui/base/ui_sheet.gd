class_name UiSheet
extends Container
# Where a menu goes: as high as what's in it needs, up to all the room there is. What scrolls in it gets smaller then.

# How much of the screen it leaves free at the left, top, right and bottom
var edges := Vector4(16, 16, 16, 16):
	set(next):
		edges = next
		queue_sort()
# How large it gets
var most := Vector2(512, 4096):
	set(next):
		most = next
		queue_sort()
# Whether it's always as high as it can be, for what has several pages in it
var is_tall := false:
	set(next):
		is_tall = next
		queue_sort()
# Where it is in the room it has: 0 is left or top, 1 is right or bottom
var place := Vector2(0.5, 0.5):
	set(next):
		place = next
		queue_sort()
# Whether there's a MenuList in it, which can be closer together
var gets_tighter := false

# Where the menu is now
signal placed(rect: Rect2)
# Nothing can be seen through it anymore, or it is somewhere else since then
signal covers(rect: Rect2)
var _placed := Rect2()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _enter_tree() -> void: if is_visible_in_tree(): _appear()

func _appear() -> void:
	if Ui.is_calm: return
	const APPEARS := 0.12
	modulate.a = 0
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, ^"modulate:a", 1.0, APPEARS)
	_fade.tween_callback(func() -> void: if is_visible_in_tree(): covers.emit(_placed))
var _fade: Tween

func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN: _sort()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		# Something else may have been in its place meanwhile
		_placed = Rect2()
		queue_sort()
		_appear()

func _sort() -> void:
	# Its place is only for others to know while it's there
	if not is_visible_in_tree(): return
	var from := Vector2(edges.x, edges.y)
	var free := size - from - Vector2(edges.z, edges.w)
	for child in get_children():
		if not child is Control or not child.visible: continue
		var width := minf(most.x, free.x)
		var height := minf(most.y, free.y)
		# Text takes as many lines as it needs at this width, which it only knows once it has it
		if child.size.x != width: child.size.x = width
		if not is_tall: height = minf(height, _wanted(child, height) if gets_tighter else _needed(child))
		var rect := Rect2(from + (free - Vector2(width, height)) * place, Vector2(width, height)).abs()
		rect.position = rect.position.round()
		fit_child_in_rect(child, rect)
		if rect != _placed:
			_placed = rect
			placed.emit(rect)
			if not _fade or not _fade.is_running(): covers.emit(rect)

static func _needed(child: Control) -> float: return child.get_combined_minimum_size().y + _scrolled(child)

# Only as close together as it takes for all of it to be seen. If that isn't enough, it's as it always is, and scrolls.
static func _wanted(child: Control, room: float) -> float:
	var list := _list_in(child)
	if not list: return _needed(child)
	list.tighten(false)
	var usual := _needed(child)
	if usual <= room: return usual
	list.tighten(true)
	var tight := _needed(child)
	if tight <= room: return tight
	list.tighten(false)
	return usual

static func _list_in(node: Node) -> MenuList:
	if node is MenuList: return node
	for child in node.get_children():
		var found := _list_in(child)
		if found: return found
	return null

# How much more there is to see in what scrolls
static func _scrolled(node: Node) -> float:
	if node is UiScroll: return node.get_wanted()
	var found := 0.0
	for child in node.get_children(): if child is Control and child.visible: found = maxf(found, _scrolled(child))
	return found
