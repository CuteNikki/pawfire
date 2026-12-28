extends "res://tests/checks.gd"
# Whether round corners fit into each other: whatever is in the corner of something round has to be as much less round as it's away from
# its edge, or the gap between them gets wider or narrower around the corner. Opens everything there is and measures it.

const SIZES: Array[Vector2i] = [Vector2i(1280, 900), Vector2i(393, 852), Vector2i(320, 640)]
const PAGES: Array[StringName] = [&"list", &"camps", &"own-camp", &"new-camp", &"camp", &"friends", &"party", &"catches", &"settings", &"account", &"character", &"moderation"]
# Buttons that open something, besides maps and own colors
const OPENS: Array[String] = ["Presets"]
const TYPED: Array[String] = ["", "/", "/l", "/dance ", "@", "hello"]
# How much rounder or less round something can be before it's seen, in pixels, as sizes are whole numbers
const OFF := 1.01
# Not in the corner anymore, but only close to it on one side
const UNEVEN := 2.0
# From how far away on two corners aren't seen as a pair anymore, in pixels, and each has the shape of its own kind
const APART := 9.0

var seen := {}
var pairs := 0
var opened := 0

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
				_measure(ui, "%s %s" % [size.x, page])
				await _measure_popovers(ui, "%s %s" % [size.x, page])
				for name: String in names:
					for tab in _tabs(ui.menu): if tab.text == name: tab.pressed.emit()
					await _settle()
					_measure(ui, "%s %s, %s" % [size.x, page, name])
			ui.menu.close()
			for typed in TYPED:
				ui.chat.open()
				ui.chat._type(typed)
				if is_instance_valid(ui.chat._field): ui.chat._field.shown = typed
				await _settle()
				if is_instance_valid(ui.chat._field): ui.chat._field.caret_column = typed.length()
				ui.chat.rerender()
				await _settle()
				_measure(ui, "%s chat '%s'" % [size.x, typed])
				ui.chat.close()
			for asked: Dictionary in [{ about = "report", id = "p2", name = "Mochi" }, { about = "measure", target = { player = "p2" }, measure = "warn", name = "Mochi" }, { about = "camp-moderator", id = "p2", name = "Mochi" }]:
				UiState.the.change({ &"asking": asked })
				await _settle()
				_measure(ui, "%s asking about %s" % [size.x, asked.about])
				UiState.the.change({ &"asking": {} })
			await _settle()
			_measure(ui, "%s %s" % [size.x, phase])
			if phase == "playing": await _measure_playing(ui, example, size.x)
			ui.free()
			example = null
	for what: String in seen: is_true(false, "%s, at %s" % [what, ", ".join(seen[what].slice(0, 3))])
	is_true(pairs > 100, "%d corners measured" % pairs)
	is_true(opened > 10, "%d popovers opened" % opened)

# What's over the world: hints, wheels, who is there, and games at a table
func _measure_playing(ui: GameUi, example: UiExample, wide: int) -> void:
	# The world would put them where they belong
	var slots: Array[Control] = [AboveWorld.offer_slot, AboveWorld.neighbor_slot]
	for slot in slots:
		root.add_child(slot)
		slot.show()
	for device: StringName in [&"keys", &"pad", &"touch"]:
		ui.set_device(device)
		for snowball: StringName in [&"near", &"held"]:
			UiState.the.change({ &"snowball": snowball })
			await _settle()
			for part: Node in [ui] + slots: _measure(part, "%s playing with %s" % [wide, device])
		ui.hud._show_players()
		await _settle()
		_measure(ui, "%s players with %s" % [wide, device])
		if UiPopover.opened: UiPopover.opened.close()
		for how: String in ["chess", "chesswon"]:
			example.sit_down(how)
			await _settle()
			_measure(ui, "%s %s with %s" % [wide, how, device])
		UiState.the.change({ &"board": {}, &"neighbor": { id = "p2", name = "Biscuit", open = true, dances = false, hungry = true, treat = "" }, &"offer": { kind = &"cook" } })
	for slot in slots: root.remove_child(slot)
	ui.set_device(&"keys")

# What opens on top of a page: maps of camps, colors and looks
func _measure_popovers(ui: GameUi, where: String) -> void:
	for button: UiButton in ui.menu.find_children("*", "UiButton", true, false):
		var opens: bool = button is OwnColor or button.accessibility_name.begins_with("Map of ") or button.accessibility_name in OPENS or button.text in OPENS
		if not opens or not button.is_visible_in_tree(): continue
		# As it is once something else is known, such as who is there
		for name: StringName in [&"camps", &"look"]: UiState.the.changed.emit(name)
		await _settle()
		button.pressed.emit()
		await _settle()
		is_true(UiPopover.opened != null, "%s, %s opens something" % [where, button.accessibility_name])
		if not UiPopover.opened: continue
		opened += 1
		_measure(UiPopover.opened, "%s, what %s opens" % [where, button.accessibility_name if button.accessibility_name else _name(button)])
		UiPopover.opened.close()
		await _settle()

func _settle() -> void: for i in 4: await process_frame

func _tabs(from: Node) -> Array:
	return from.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree() and str(one.theme_type_variation).begins_with("Tab"))

# What is drawn behind a control, also only once the mouse is over it
func _box(node: Control) -> StyleBoxFlat:
	# That one draws its own
	if node is IslandPicture: return UiTheme.box(Color.WHITE, node.radius) if node.is_square else null
	var names: Array[StringName] = []
	if node is PanelContainer or node is Panel: names = [&"panel"]
	elif node is Button: names = [&"normal", &"hover"]
	elif node is LineEdit: names = [&"normal"]
	for name in names:
		var box := node.get_theme_stylebox(name) as StyleBoxFlat
		if box and (box.bg_color.a >= 0.02 or box.border_width_top and box.border_color.a >= 0.02): return box
	return null

func _measure(from: Node, where: String) -> void:
	for inner: Control in from.find_children("*", "Control", true, false):
		if not inner.is_visible_in_tree(): continue
		var its_box := _box(inner)
		# A dot says that there's something new, wherever it is
		if not its_box or inner.theme_type_variation == &"Dot": continue
		var around := inner.get_parent()
		while around is Control and not _box(around): around = around.get_parent()
		if not around is Control: continue
		var outer_box := _box(around)
		var room: Rect2 = around.get_global_rect()
		var rect := inner.get_global_rect()
		for corner: Corner in 4:
			var is_right := corner in [CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT]
			var is_low := corner in [CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]
			var across := room.end.x - rect.end.x if is_right else rect.position.x - room.position.x
			var down := room.end.y - rect.end.y if is_low else rect.position.y - room.position.y
			var round_as := minf(outer_box.get_corner_radius(corner), minf(room.size.x, room.size.y) / 2)
			var gap := (across + down) / 2
			if across < 0 or down < 0 or absf(across - down) > UNEVEN or gap >= minf(round_as, APART): continue
			pairs += 1
			var is_as := minf(its_box.get_corner_radius(corner), minf(rect.size.x, rect.size.y) / 2)
			var wanted := maxf(round_as - gap, 0)
			if absf(is_as - wanted) <= OFF: continue
			var what := "%s in %s, %.0f px from its corner of %.0f: %.0f instead of %.0f" % [_name(inner), _name(around), gap, round_as, is_as, wanted]
			seen.get_or_add(what, [])
			if not where in seen[what]: seen[what].append(where)

func _name(node: Control) -> String: return str(node.theme_type_variation) if node.theme_type_variation else node.get_class()
