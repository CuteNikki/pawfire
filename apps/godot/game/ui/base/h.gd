class_name H
# How the interface is written: functions that say what there is to be, as React's elements do for Pawfire. `fill` then changes
# only what's different from what is there, so that focus, scrolling and what moves stay as they are.

# A box with others in it. Children are what the functions here give, strings, arrays of them, or null for nothing.
static func box(classes: String, children: Variant = null, set_on := {}) -> Dictionary:
	return { &"type": UiBox, &"classes": classes, &"children": children, &"set": set_on }

static func text(classes: String, content: Variant, set_on := {}) -> Dictionary:
	var all := set_on.duplicate()
	if content is Array: all[&"parts"] = content
	else: all[&"text"] = str(content)
	return { &"type": UiText, &"classes": classes, &"children": null, &"set": all }

static func icon(name: StringName, classes := "", set_on := {}) -> Dictionary:
	return { &"type": UiIcon, &"classes": classes, &"children": null, &"set": set_on.merged({ &"icon": name }) }

static func picture(texture: Texture2D, classes: String) -> Dictionary:
	return { &"type": UiPicture, &"classes": classes, &"children": null, &"set": { &"texture": texture } }

static func logo(classes: String, is_on_world := false) -> Dictionary:
	return { &"type": UiLogo, &"classes": classes, &"children": null, &"set": { &"is_on_world": is_on_world } }

# Something with a life of its own: a script that extends UiView, and what it gets
static func view(type: Script, props := {}, classes := "", key: Variant = null) -> Dictionary:
	return { &"type": type, &"classes": classes, &"children": null, &"set": { &"props": props }, &"key": key }

# Any other kind of box
static func of(type: Script, classes := "", set_on := {}, children: Variant = null) -> Dictionary:
	return { &"type": type, &"classes": classes, &"children": children, &"set": set_on }

# One of several that may change their places
static func keyed(key: Variant, element: Dictionary) -> Dictionary:
	element[&"key"] = key
	return element

static func _gather(children: Variant, path: String, into: Array[Array]) -> void:
	if children == null or children is bool: return
	if children is Array:
		for i: int in children.size(): _gather(children[i], "%s.%d" % [path, i], into)
	elif children is Dictionary:
		var key: Variant = children.get(&"key")
		into.append([path if key == null else "%s=%s" % [path.get_base_dir(), key], children])
	else: into.append([path, text("", children)])

# Makes what's in a box as it's said to be
static func fill(parent: UiBox, children: Variant) -> void:
	var wanted: Array[Array] = []
	_gather(children, "", wanted)
	var before: Dictionary = parent.get_meta(&"made", {})
	if before.is_empty() and wanted.is_empty(): return
	var made := {}
	var at := 0
	var is_other := false
	for one in wanted:
		var element: Dictionary = one[1]
		var key := "%s %d" % [one[0], element.type.get_instance_id()]
		var node: UiBox = before.get(key)
		var is_new := node == null
		if is_new: node = element.type.new()
		else: before.erase(key)
		if key in made: push_error("Two with the key " + key)
		made[key] = node
		_set_on(node, element, is_new)
		if is_new:
			parent.add_child(node)
			is_other = true
		if node.get_index() != at:
			parent.move_child(node, at)
			is_other = true
		at += 1
		if element.children != null or not is_new and not node is UiView: fill(node, element.children)
		if is_new and element.set.has(&"made"): element.set[&"made"].call(node)
	for key: String in before:
		var gone: UiBox = before[key]
		is_other = true
		parent.remove_child(gone)
		gone.queue_free()
	parent.set_meta(&"made", made)
	if is_other:
		parent._recount()
		parent.queue_redraw()
		for node: UiBox in made.values():
			if node.goes_by_place(): node.restyle()

static func _set_on(node: UiBox, element: Dictionary, is_new: bool) -> void:
	node.classes = element.classes
	var last: Dictionary = {} if is_new else node.get_meta(&"set", {})
	var next: Dictionary = element.set
	for property: StringName in next:
		if property == &"made": continue
		if not last.has(property) or typeof(last[property]) != typeof(next[property]) or last[property] != next[property]: node.set(property, next[property])
	for property: StringName in last:
		if not property in next and property != &"made": node.set(property, _usual(node, property))
	node.set_meta(&"set", next)

static var _usuals: Dictionary[Script, UiBox] = {}

# What something is until it's said to be something else
static func _usual(node: UiBox, property: StringName) -> Variant:
	var type: Script = node.get_script()
	if not type in _usuals: _usuals[type] = type.new()
	return _usuals[type].get(property)
