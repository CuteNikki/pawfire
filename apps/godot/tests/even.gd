extends "res://tests/checks.gd"
# Opens every page with every tab, and measures: what's next to each other in a row is in the middle of it, all the way through

const SIZES: Array[Vector2i] = [Vector2i(1280, 900), Vector2i(393, 852)]
const PAGES: Array[StringName] = [&"list", &"camps", &"own-camp", &"new-camp", &"camp", &"friends", &"party", &"catches", &"settings", &"account", &"character", &"moderation"]
# Half pixels, and letters that aren't in the middle of their line
const OFF := 1.6

var seen := {}

func run() -> void:
	Ui.is_calm = true
	for size in SIZES:
		root.size = size
		for phase: String in ["menu", "playing"]:
			var example := UiExample.new()
			Ui.game = example
			example.fill("signed-in", phase)
			UiState.the.change({ &"account_role": "developer" })
			var ui := GameUi.new()
			root.add_child(ui)
			for page in PAGES:
				ui.show_page(page)
				await _settle()
				var names: Array = _tabs(ui.menu).map(func(tab: UiButton) -> String: return tab.text)
				_measure(ui.menu, "%s %s" % [size.x, page])
				for name: String in names:
					for tab in _tabs(ui.menu): if tab.text == name: tab.pressed.emit()
					await _settle()
					_measure(ui.menu, "%s %s, %s" % [size.x, page, name])
			ui.free()
			example = null
	for what: String in seen: is_true(false, "%s, at %s" % [what, ", ".join(seen[what].slice(0, 3))])
	is_true(rows > 1000, "%d rows measured" % rows)

var rows := 0

func _settle() -> void: for i in 4: await process_frame

func _tabs(from: Node) -> Array:
	return from.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and str(one.theme_type_variation).begins_with("Tab"))

func _measure(from: Node, where: String) -> void:
	for row: HBoxContainer in from.find_children("*", "HBoxContainer", true, false):
		if not row.is_visible_in_tree(): continue
		var boxes := []
		for child in row.get_children():
			var box: Variant = _box(child)
			if box: boxes.append([child, box])
		if boxes.size() < 2: continue
		rows += 1
		var tallest: Rect2 = boxes[0][1]
		for one: Array in boxes: if one[1].size.y > tallest.size.y: tallest = one[1]
		for one: Array in boxes:
			var off: float = one[1].get_center().y - tallest.get_center().y
			if absf(off) > OFF:
				var what := "%s is %.1f px off the middle of %s" % [_name(one[0]), off, _name(boxes[0][0] if one[0] != boxes[0][0] else boxes[-1][0])]
				seen.get_or_add(what, []).append(where)

# What's to be seen of a control, or null
func _box(node: Node) -> Variant:
	if not node is Control or not node.is_visible_in_tree(): return null
	if node is Label: return node.get_global_rect() if node.text else null
	if node is BaseButton or node is TextureRect or node is UiIcon or node is Range or node is LineEdit: return node.get_global_rect()
	if node is PanelContainer and not node.get_theme_stylebox(&"panel") is StyleBoxEmpty: return node.get_global_rect()
	if node.get_child_count() == 0 and node is UiRound: return node.get_global_rect()
	var all: Variant = null
	for child in node.get_children():
		var box: Variant = _box(child)
		if box: all = all.merge(box) if all else box
	return all

func _name(node: Node) -> String:
	if node is BaseButton and (node.text or node.accessibility_name): return "'%s'" % (node.text if node.text else node.accessibility_name)
	if node is Label: return "'%s'" % node.text.left(40)
	for child in node.get_children():
		var found := _name(child)
		if found.begins_with("'"): return found
	return node.get_script().get_global_name() if node.get_script() and node.get_script().get_global_name() else node.get_class()
