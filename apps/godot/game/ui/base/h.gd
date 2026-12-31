class_name H
# How pages are written: functions that say which of Godot's controls there are to be, as dictionaries. `fill` then changes only
# what's different from what is there, so that focus, scrolling and what moves stay as they are when something new comes in.
#
# Every element has a `type`, what to `set` on it, its `children` (elements, lists of them, or null for nothing), what to do `on`
# its signals, and a `key` if it can change its place among the others.

const FILL := Control.SIZE_EXPAND_FILL
const MIDDLE := Control.SIZE_SHRINK_CENTER
# For what's only there to read, over the world: a finger or a click there is for what's behind it
const THROUGH := { &"mouse_behavior_recursive": Control.MOUSE_BEHAVIOR_DISABLED }

static func of(type: Variant, set_on := {}, children: Variant = null, on := {}) -> Dictionary:
	return { &"type": type, &"set": set_on, &"children": children, &"on": on }

static func keyed(key: Variant, element: Dictionary) -> Dictionary:
	element[&"key"] = key
	return element

# Tells about the control once it's there, for whoever has to find it again
static func made(element: Dictionary, tell: Callable) -> Dictionary:
	element.on[&"made"] = tell
	return element

# --- The usual ones

static func column(children: Variant, gap := 8, set_on := {}) -> Dictionary:
	return of(VBoxContainer, { &"theme_override_constants/separation": gap }.merged(set_on), children)

static func row(children: Variant, gap := 8, set_on := {}) -> Dictionary:
	return of(HBoxContainer, { &"theme_override_constants/separation": gap }.merged(set_on), children)

# As wide as each other, if they are to grow
static func grid(columns: int, children: Variant, gap := 8, set_on := {}) -> Dictionary:
	return of(GridContainer, { &"columns": columns, &"theme_override_constants/h_separation": gap, &"theme_override_constants/v_separation": gap }.merged(set_on), children)

# Buttons that are all as wide as each other, as many next to each other as there's room for
static func equal(children: Variant, most := 2) -> Dictionary: return of(UiEqual, { &"most": most }, children)

# A row or a column, which can become the other one without anything in it being made anew
static func box(is_row: bool, children: Variant, gap := 8, set_on := {}) -> Dictionary:
	return of(BoxContainer, { &"vertical": not is_row, &"theme_override_constants/separation": gap }.merged(set_on), children)

# The same for more lines: `lines` has the numbers of what's in each. Something that isn't always there is hidden instead of null.
static func lines(children: Array, which: Array, gaps: Vector2) -> Dictionary: return of(UiLines, { &"lines": which, &"gaps": gaps }, children)

# Left, top, right, bottom
static func room(sides: Vector4, children: Variant, set_on := {}) -> Dictionary:
	return of(MarginContainer, {
		&"theme_override_constants/margin_left": int(sides.x), &"theme_override_constants/margin_top": int(sides.y),
		&"theme_override_constants/margin_right": int(sides.z), &"theme_override_constants/margin_bottom": int(sides.w),
	}.merged(set_on), children)

static func panel(kind: StringName, children: Variant, set_on := {}) -> Dictionary:
	return of(PanelContainer, { &"theme_type_variation": kind }.merged(set_on), children)

# One line, cut off where there's no more room if it's to grow
static func label(text: Variant, kind := &"", set_on := {}) -> Dictionary:
	var all := { &"text": str(text), &"theme_type_variation": kind, &"size_flags_vertical": MIDDLE }.merged(set_on, true)
	if all.get(&"size_flags_horizontal", 0) == FILL: all[&"text_overrun_behavior"] = TextServer.OVERRUN_TRIM_ELLIPSIS
	return of(Label, all)

# As many lines as it takes, without a single word on the last one
static func text(content: String, kind := &"", set_on := {}) -> Dictionary:
	return of(Label, { &"text": EvenLines.kept(content), &"theme_type_variation": kind, &"autowrap_mode": TextServer.AUTOWRAP_WORD_SMART, &"size_flags_horizontal": FILL }.merged(set_on, true))

static func icon(name: StringName, side := 16.0, color := &"foreground", set_on := {}) -> Dictionary:
	return of(UiIcon, { &"icon": name, &"side": side, &"color": color }.merged(set_on))

static func space(set_on := {}) -> Dictionary:
	return of(Control, { &"size_flags_horizontal": FILL, &"size_flags_vertical": FILL, &"mouse_filter": Control.MOUSE_FILTER_IGNORE }.merged(set_on, true))

static func line() -> Dictionary: return of(HSeparator)

# `words` may be empty for one with an icon only, which needs a `tooltip_text` then
static func button(words: String, kind: StringName, on_press: Callable, set_on := {}, children: Variant = null) -> Dictionary:
	var all := {
		&"text": words, &"theme_type_variation": kind, &"least": Vector2(0, 36), &"mouse_filter": Control.MOUSE_FILTER_PASS,
		&"accessibility_name": words,
	}.merged(set_on, true)
	if words and all.get(&"icon") is StringName:
		# Godot's own keeps the icon at the edge
		children = of(UiButtonWords, { &"icon": all.icon, &"words": words })
		all.erase(&"icon")
		all.erase(&"text")
	elif all.get(&"icon") is StringName: all[&"icon"] = UiIcon.of(all.icon)
	if words and all.get(&"size_flags_horizontal", 0) == FILL: all[&"text_overrun_behavior"] = TextServer.OVERRUN_TRIM_ELLIPSIS
	return of(UiButton, all, children, { &"pressed": on_press })

# Does something now, and again every few seconds
static func every(seconds: float, does: Callable) -> Dictionary: return of(UiEvery, { &"seconds": seconds, &"does": does })

static func view(type: Script, props := {}, set_on := {}) -> Dictionary: return of(type, set_on.merged({ &"props": props }))

# --- Making them

# What is still to be made of a page that's made bit by bit, last one first: see UiKept. Null while everything is made at once.
static var later: Variant = null

static func _gather(children: Variant, path: String, into: Array[Array]) -> void:
	if children == null: return
	if children is Array:
		for i: int in children.size(): _gather(children[i], "%s.%d" % [path, i], into)
		return
	var key: Variant = children.get(&"key")
	into.append([path if key == null else "%s=%s" % [path.get_basename(), key], children])

# How many are made in one go of a page that's made bit by bit
const PART := 4

# Makes what's in something as it's said to be. `from` is where to go on with what isn't seen yet: all before that is there.
static func fill(parent: Node, children: Variant, from := 0) -> void:
	var wanted: Array[Array] = []
	_gather(children, "", wanted)
	var before: Dictionary = parent.get_meta(&"made", {})
	if before.is_empty() and wanted.is_empty(): return
	var made := {}
	var is_in_parts := later != null and (from > 0 or before.is_empty())
	for i in wanted.size():
		var element: Dictionary = wanted[i][1]
		var key := "%s %d" % [wanted[i][0], hash(element.type)]
		if i < from and key in before:
			made[key] = before[key]
			before.erase(key)
			continue
		if is_in_parts and i == from + PART:
			later.append(fill_later.bind(parent, children, i))
			made.merge(before)
			before = {}
			break
		var node: Node = before.get(key)
		var is_new := node == null
		if is_new: node = element.type.new()
		else: before.erase(key)
		made[key] = node
		_set_on(node, element, is_new)
		if is_new: parent.add_child(node)
		if is_new and node is PanelContainer: UiScroll.let_through(node)
		if node.get_index() != i: parent.move_child(node, i)
		if is_new and later != null:
			if element.on.has(&"made"): later.append(_tell.bind(node, element.on[&"made"]))
			if element.children and not node is UiView: later.append((_fill_at_once if node is UiButton else fill_later).bind(node, element.children))
			continue
		if not node is UiView: fill(node, element.children)
		if is_new and element.on.has(&"made"): element.on[&"made"].call(node)
	for node: Node in before.values():
		parent.remove_child(node)
		node.queue_free()
	parent.set_meta(&"made", made)

# It may be gone by then
static func fill_later(node: Variant, children: Variant, from := 0) -> void: if is_instance_valid(node): fill(node, children, from)
# For buttons, as they look through what's in them by the end of the frame
static func _fill_at_once(node: Variant, children: Variant) -> void:
	var others: Variant = later
	later = null
	fill_later(node, children)
	later = others
static func _tell(node: Variant, tell: Callable) -> void: if is_instance_valid(node): tell.call(node)

# What something that's no longer given is without it, for each kind: Godot only knows that of its own ones, and only as long as they
# don't set it on themselves
static var _usual := {}
static func _usual_of(type: Variant, property: StringName) -> Variant:
	var which := [type, property]
	if not _usual.has(which):
		var fresh: Node = type.new()
		_usual[which] = fresh.get(property)
		fresh.free()
	return _usual[which]

static func _set_on(node: Node, element: Dictionary, is_new: bool) -> void:
	var last: Dictionary = {} if is_new else node.get_meta(&"set", {})
	var next: Dictionary = element.set
	for property: StringName in next:
		if not last.has(property) or typeof(last[property]) != typeof(next[property]) or last[property] != next[property]: node.set(property, next[property])
	for property: StringName in last:
		if not next.has(property): node.set(property, _usual_of(element.type, property))
	node.set_meta(&"set", next)
	# Connected once, to whatever is to be done by then
	if is_new:
		for name: StringName in element.on:
			if name != &"made": node.connect(name, func(...given: Array) -> void: node.get_meta(&"on")[name].callv(given))
	node.set_meta(&"on", element.on)
