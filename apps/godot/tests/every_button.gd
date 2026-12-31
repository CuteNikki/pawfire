extends "res://tests/checks.gd"
# The arrows get to every button of every question and of everything small that opens on a page, whatever is behind it

const ARROWS: Array[Key] = [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const QUESTIONS: Array[String] = ["block", "send-out", "keep-out", "camp-moderator", "drop-camp-moderator", "stop-helping", "new-code", "report", "measure", "game-moderator"]
const BEHIND: Array[StringName] = [&"", &"list", &"camp", &"own-camp", &"friends", &"camps", &"party", &"settings", &"moderation"]
# What opens something small, by the page it's on and what it's called or begins with
const SMALL := { &"camps": "Map of", &"character": "Presets", &"settings": "Microphone:" }

# How often it takes the same arrow at most
const READS := 4

class Wired extends UiExample:
	func microphones() -> Array: return ["Headset", "Webcam", "Desk"].map(func(name: String) -> Dictionary: return { id = name, name = name })

var ui: GameUi

func run() -> void:
	Ui.is_calm = true
	var game := Wired.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	var before := root.size
	root.min_size = Vector2i(200, 200)
	for size: Vector2i in [Vector2i(1280, 800), Vector2i(640, 400)]:
		root.size = size
		for page in BEHIND:
			if page: ui.show_page(page)
			else: ui.menu.close()
			await _settle()
			for about in QUESTIONS:
				UiState.the.change({ &"asking": { about = about, id = "p2", name = "Hazel", look = UiExample.fox, camp = "Mochi's camp", since = 0, target = { player = "p2" }, measure = "warn" } })
				await _settle()
				await _go_through("%s: %s over %s" % [size, about, page if page else &"the world"])
				UiState.the.change({ &"asking": {} })
				await _settle()
		for page: StringName in SMALL:
			ui.show_page(page)
			await _settle()
			if page == &"settings":
				_called("Audio").pressed.emit()
				await _settle()
			await _opens(_called(SMALL[page]), "%s: %s" % [size, SMALL[page]])
			if page != &"character": continue
			for one: OwnColor in ui.menu.find_children("*", "OwnColor", true, false): if one.is_visible_in_tree(): await _opens(one, "%s: a color" % size)
	root.size = before
	ui.queue_free()
	await process_frame

func _opens(button: Control, what: String) -> void:
	button.grab_focus()
	button.emit_signal(&"pressed")
	await _settle()
	await _go_through(what)
	if UiPopover.opened: UiPopover.opened.close()
	await _settle()

# From each of them in each direction, to know what can be reached from where it begins
func _go_through(what: String) -> void:
	var layer := ui.layer()
	var all := PadInput.controls_in(layer)
	var reached: Array[Control] = [Menu.first_in(layer)]
	var left := false
	for one in reached:
		if not one: continue
		for key in ARROWS:
			one.grab_focus()
			# Arrows go past a field, unless someone begins to type in it
			if one is LineEdit: one.unedit()
			var on := one
			# It may be further away than all of a small list
			for i in READS:
				await _press(key)
				on = root.gui_get_focus_owner()
				if on != one: break
			if not layer.is_ancestor_of(on): left = true
			elif on not in reached: reached.append(on)
	var missed := all.filter(func(one: Control) -> bool: return one not in reached).map(_name_of)
	is_equal([missed, left], [[], false], "%s, %d of them" % [what, all.size()])

func _name_of(one: Control) -> String: return one.accessibility_name if one.accessibility_name else String(one.get(&"text"))

func _called(words: String) -> UiButton:
	for one: UiButton in ui.menu.find_children("*", "UiButton", true, false): if _name_of(one).begins_with(words) and one.is_visible_in_tree(): return one
	return null

func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func _settle() -> void: for i in 4: await process_frame
