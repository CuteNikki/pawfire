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
	# home:benchmark-result is what came out of a benchmark. home:camps is a page of the menu that the game opens with, game:camps one while playing, and hub:camp one at everyone's camp
	var is_home := page[0] == "home"
	example.fill(given.get("account", "guest" if is_home and page.size() == 1 else "signed-in"), "menu" if is_home else "playing")
	if page[0] == "hub": example.go_to_hub()
	if not is_home:
		# What belongs to a spot in the world
		var above := AboveWorld.new()
		add_child(above)
		await get_tree().process_frame
		var middle := get_viewport().get_visible_rect().size / 2
		for slot: Array in [[AboveWorld.neighbor_slot, Vector2(-80, 0)], [AboveWorld.offer_slot, Vector2(60, 90)]]:
			slot[0].position = middle + slot[1]
			slot[0].visible = true
	var ui := GameUi.new()
	add_child(ui)
	if page.size() > 1 and page[1].begins_with("benchmark"): ui.add_child(UiExample.benchmark(&"before" if page[1] == "benchmark" else &"result"))
	elif page.size() > 1 and page[1] == "chat": ui.chat.open(page[2].replace("_", " ") if page.size() > 2 else "")
	elif page.size() > 1 and page[1]: ui.show_page(StringName(page[1]))
	await get_tree().create_timer(0.6).timeout
	for step in page.slice(3 if page.size() > 1 and page[1] == "chat" else 2): await _do(step)
	print("SHOT")

# Presses the button with these words, for what's further in
func _do(words: String) -> void:
	# A place to point at, such as at=640/360
	if words.begins_with("at="):
		var to := InputEventMouseMotion.new()
		to.position = Vector2(words.trim_prefix("at=").get_slice("/", 0).to_float(), words.get_slice("/", 1).to_float())
		Input.parse_input_event(to)
		await get_tree().create_timer(0.1).timeout
		return
	# At a table, such as board=ticTacToe, and with "won" after it once it's over
	if words.begins_with("board="):
		Ui.game.sit_down(words.trim_prefix("board="))
		await get_tree().create_timer(0.2).timeout
		return
	# What is asked once more, such as ask=report
	if words.begins_with("ask="):
		var about := words.trim_prefix("ask=")
		UiState.the.change({ &"asking": { about = "measure", target = { player = "p2" }, name = "Biscuit", measure = about } if about in ["warn", "chat", "game"] else { about = about, id = "p2", name = "Biscuit", look = UiExample.fox, camp = "Shot's camp", since = CampTime.calendar() - 4e9 } })
		await get_tree().create_timer(0.3).timeout
		return
	# Steam's version for a guest, or an account with "discord", "steam" or "both", such as steam=discord/taken for how connecting the other one goes
	if words.begins_with("steam="):
		Ui.game.use_steam(words.trim_prefix("steam=").get_slice("/", 0), words.get_slice("/", 1) if "/" in words else "")
		await get_tree().create_timer(0.3).timeout
		return
	# A setting, such as set=performance/details
	if words.begins_with("set="):
		Settings.change({ StringName(words.trim_prefix("set=").get_slice("/", 0)): StringName(words.get_slice("/", 1)) })
		await get_tree().create_timer(0.8).timeout
		return
	# Another name for someone, such as name=p3/Biscuit
	if words.begins_with("name="):
		var players := UiState.the.players.duplicate(true)
		players[words.trim_prefix("name=").get_slice("/", 0)].name = words.get_slice("/", 1)
		UiState.the.change({ &"players": players })
		return
	# Something sent in the chat, such as send=/time_night, which stays open
	if words.begins_with("send="):
		Ui.root.chat.open(words.trim_prefix("send=").replace("_", " "))
		Ui.root.chat._submit()
		Ui.root.chat.open()
		await get_tree().process_frame
		return
	# The same without sending it, as someone types it, such as type=/w_@Biscuit_hi
	if words.begins_with("type="):
		for letter in words.trim_prefix("type=").replace("_", " "):
			var event := InputEventKey.new()
			event.unicode = letter.unicode_at(0)
			event.pressed = true
			get_viewport().push_input(event)
			await get_tree().process_frame
		return
	# Those of the number pad for walking, as they have long names: keys=numbers, or keys=usual again
	if words.begins_with("keys="):
		var numbers := { &"forward": KEY_KP_8, &"left": KEY_KP_4, &"back": KEY_KP_5, &"right": KEY_KP_6 }
		Settings.change({ &"keys": Keys.USUAL.merged(numbers, true) if words == "keys=numbers" else Keys.USUAL.duplicate() })
		await get_tree().create_timer(0.3).timeout
		return
	# What they play with: device=keys, device=pad or device=touch
	if words.begins_with("device="):
		Ui.root.set_device(StringName(words.trim_prefix("device=")))
		await get_tree().create_timer(0.5).timeout
		return
	# Down to where these words are at the top of what scrolls, such as to=Button_icons
	if words.begins_with("to="):
		var said := words.trim_prefix("to=").replace("_", " ")
		for one: Label in get_tree().root.find_children("*", "Label", true, false):
			var scroll := one.get_parent()
			while scroll and not scroll is ScrollContainer: scroll = scroll.get_parent()
			if one.text == said and scroll and one.is_visible_in_tree(): scroll.scroll_vertical += int(one.global_position.y - scroll.global_position.y) - 16
		await get_tree().create_timer(0.3).timeout
		return
	# The button whose name begins with these words, for one that also says what's picked, such as press=Button_icons
	if words.begins_with("press="):
		var begins := words.trim_prefix("press=").replace("_", " ")
		for one: UiButton in get_tree().root.find_children("*", "UiButton", true, false): if one.accessibility_name.begins_with(begins): one.pressed.emit()
		await get_tree().create_timer(0.5).timeout
		return
	# Someone who asks the player into their party, while nobody else wants anything: party=ask
	if words == "party=ask":
		UiState.the.change({ &"party": {}, &"neighbor": {}, &"party_invites": [{ id = "p2", name = "Biscuit", look = UiExample.fox }] })
		await get_tree().create_timer(0.3).timeout
		return
	# What to press for something, for someone new, such as hint=walk
	if words.begins_with("hint="):
		for row: HintRow in get_tree().root.find_children("*", "HintRow", true, false):
			row._now = StringName(words.trim_prefix("hint="))
			row._began = row._time
			row.rerender()
		await get_tree().create_timer(0.3).timeout
		return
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
	# As someone who doesn't click twice: AccountPage.TWICE
	await get_tree().create_timer(0.5).timeout

static func _find(node: Node, words: String) -> UiButton:
	if node is UiButton and node.is_visible_in_tree() and (node.text == words or node.accessibility_name == words or node.tooltip_text == words): return node
	for child in node.get_children():
		var found := _find(child, words)
		if found: return found
	return null
