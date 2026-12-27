extends Node
# The interface with example data, for pictures of its pages and for trying them: -- --page=home --theme=dark --account=signed-in

var given := {}

func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--") and "=" in argument: given[argument.get_slice("=", 0).trim_prefix("--")] = argument.substr(argument.find("=") + 1)
	Settings.change({ &"theme": StringName(given.get("theme", "light")) })
	var back := ColorRect.new()
	back.color = Color("#8fb08a")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var page: PackedStringArray = given.get("page", "home").split(":")
	var example := UiExample.new()
	Ui.game = example
	# home:camps is a page of the menu that the game opens with, and game:camps one while playing
	var is_home := page[0] == "home"
	example.fill(given.get("account", "guest" if is_home and page.size() == 1 else "signed-in"), "menu" if is_home else "playing")
	if not is_home:
		# What belongs to a spot in the world
		var above := AboveWorld.new()
		add_child(above)
		await get_tree().process_frame
		var middle := get_viewport().get_visible_rect().size / 2
		for slot: Array in [[AboveWorld.neighbor_slot, Vector2(-80, 0)], [AboveWorld.offer_slot, Vector2(60, 90)]]:
			slot[0].position = middle + slot[1]
			slot[0].visible = true
	if given.has("board"): example.sit_down(given.board)
	var ui := GameUi.new()
	add_child(ui)
	if page.size() > 1 and page[1] == "chat": ui.chat.open(page[2].replace("_", " ") if page.size() > 2 else "")
	elif page.size() > 1 and page[1]: ui.show_page(StringName(page[1]))
	await get_tree().create_timer(0.6).timeout
	for step in page.slice(2) if page.size() > 1 and page[1] != "chat" else PackedStringArray(): await _do(step)
	print("SHOT")

# Presses the button with these words, for what's further in
func _do(words: String) -> void:
	# A key, such as key=81
	if words.begins_with("key="):
		for is_down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = words.trim_prefix("key=").to_int() as Key
			event.physical_keycode = event.keycode
			event.pressed = is_down
			Input.parse_input_event(event)
			await get_tree().create_timer(0.1).timeout
		return
	var button := _find(get_tree().root, words.replace("_", " "))
	if button: button.pressed.emit()
	else: print("There's no ", words)
	await get_tree().create_timer(0.3).timeout

static func _find(node: Node, words: String) -> UiButton:
	if node is UiButton and node.is_visible_in_tree() and (node.text == words or node.accessibility_name == words or node.tooltip_text == words): return node
	for child in node.get_children():
		var found := _find(child, words)
		if found: return found
	return null
