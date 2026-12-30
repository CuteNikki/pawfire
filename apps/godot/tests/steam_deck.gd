extends "res://tests/checks.gd"
# With nothing but a controller, as on a Steam Deck: what there is to press on every page of the menu can be reached, and there's a keyboard
# on the screen to type with

const MadeUp := preload("res://tests/steam/made_up_steam.gd")
const Program := preload("res://game/net/steam/steam_program.gd")
const SCREEN := Vector2i(1280, 800)
const WAYS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
const PAGES: Array[StringName] = [&"list", &"camps", &"friends", &"party", &"character", &"catches", &"account", &"moderation", &"new-camp", &"own-camp", &"settings"]
const TYPES := &"own-camp"
const IN_GAME: Array[StringName] = [&"camp", &"map"]

var steam := MadeUp.new()
var program: Program
var ui: GameUi
var example := UiExample.new()

func press(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = is_down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	for i in 3: await process_frame

func run() -> void:
	root.size = SCREEN
	steam.is_big = true
	program = Program.new(steam)
	root.add_child(program)
	Ui.game = example
	example.fill("signed-in", "menu")
	example.use_steam("steam", "")
	ui = GameUi.new()
	root.add_child(ui)
	await press(JOY_BUTTON_DPAD_DOWN)
	is_equal(Ui.device, &"pad", "plays with a controller")
	await every_page("at home", [&""] + PAGES)
	await disconnecting()
	example.fill("signed-in", "playing")
	await every_page("while playing", PAGES + IN_GAME)
	ui.menu.close()
	await typing()
	await chatting()
	program.free()
	ui.free()
	steam.free()
	Ui.game = UiGame.new()

# Says who else would get into the account, asks once before anything is taken away, and never offers that for the only way into it
func disconnecting() -> void:
	var button := func(words: String) -> UiButton:
		var found := PadInput._find(ui.menu, func(one: Node) -> bool: return one is UiButton and one.accessibility_name == words and one.is_visible_in_tree(), [])
		return found[0] if found else null
	var says := func(words: String) -> bool: return not PadInput._find(ui.menu, func(one: Node) -> bool: return one is Label and words in one.text and one.is_visible_in_tree(), []).is_empty()
	var banned := EvenLines.kept(AccountPage.BANNED)
	for has: String in ["steam", "discord"]:
		example.fill("signed-in", "menu")
		example.use_steam(has, "")
		ui.show_page(&"account")
		for i in 4: await process_frame
		is_equal([button.call("Disconnect Discord"), button.call("Disconnect Steam")], [null, null], "nothing to disconnect with only " + has)
		is_true(says.call("the Pawfire account of %s from" % ("nikki" if has == "discord" else example.steam_name())), "whose account it is, with only " + has)
	example.use_steam("both", "banned")
	for i in 4: await process_frame
	for place: String in ["Discord", "Steam"]:
		button.call("Disconnect " + place).pressed.emit()
		for i in 2: await process_frame
		is_true(says.call("Disconnect %s?" % place), "asks about " + place)
		button.call("Disconnect").pressed.emit()
		for i in 2: await process_frame
		is_equal(says.call(banned), false, "clicked twice, which is no answer")
		var asked := Time.get_ticks_msec()
		while Time.get_ticks_msec() - asked <= AccountPage.TWICE: await process_frame
		button.call("Disconnect").pressed.emit()
		for i in 6: await process_frame
		is_true(says.call(banned), "what the server says to that")
		button.call("Cancel").pressed.emit()
		for i in 2: await process_frame
		is_true(button.call("Disconnect " + place) != null and not says.call(banned), "and back")
	ui.menu.close()

func every_page(where: String, pages: Array) -> void:
	for page: StringName in pages:
		ui.show_page(page)
		for i in 4: await process_frame
		var tabs := PadInput._find(ui.menu, func(one: Node) -> bool: return one is UiButton and String(one.theme_type_variation).begins_with("Tab"), [])
		for tab in maxi(1, tabs.size()):
			await reaches_all("%s, page '%s', tab %d" % [where, page, tab])
			if tabs: await press(JOY_BUTTON_RIGHT_SHOULDER)

func called(one: Control) -> String:
	var words := one.accessibility_name
	if not words and one is Button: words = one.text
	return "%s '%s'" % [one.get_class(), words]

# Goes everywhere that the arrows lead to from where they begin
func reaches_all(where: String) -> void:
	var layer := ui.layer()
	var controls := PadInput._find(layer, func(one: Node) -> bool: return one.focus_mode == Control.FOCUS_ALL and not (one is Button and one.disabled) and not one is ScrollBar and not one is ScrollContainer, [])
	var pressable := PadInput._find(layer, func(one: Node) -> bool: return (one is BaseButton and not one.disabled or one is LineEdit or one is Slider) and one.is_visible_in_tree(), [])
	var unseen := pressable.filter(func(one: Control) -> bool: return one not in controls).map(called)
	is_equal(unseen, [], "%s: all of it can be picked" % where)
	if not controls: return
	var first := PadInput._focused(layer)
	is_true(first != null, "%s: something is picked right away" % where)
	var reached: Array[Control] = [first if first else controls[0]]
	var next := 0
	while next < reached.size():
		# Lists scroll to it, so what's around it is somewhere else then
		reached[next].grab_focus()
		await process_frame
		for way in WAYS:
			# That moves the slider
			if reached[next] is HSlider and way.x: continue
			var to := PadInput.next_of(reached[next], controls, way)
			if to and to not in reached: reached.append(to)
		next += 1
	is_equal(controls.filter(func(one: Control) -> bool: return one not in reached).map(called), [], "%s: the arrows lead to all of it" % where)

func typing() -> void:
	is_equal(steam.keyboard, [], "nothing to type into, no keyboard")
	ui.show_page(TYPES)
	for i in 4: await process_frame
	var fields := PadInput._find(ui.menu, func(one: Node) -> bool: return one is UiField, [])
	is_true(fields.size() > 0, "there's something to type into")
	var field: UiField = fields[0]
	# From whatever is next to it
	for one in PadInput._find(ui.menu, func(one: Node) -> bool: return one is UiButton and not one.disabled, []): for way in WAYS:
		if field.has_focus(): break
		one.grab_focus()
		ui._pad._move(ui.menu, way)
		await process_frame
	is_equal([field.has_focus(), steam.keyboard], [true, []], "only passing by")
	await press(JOY_BUTTON_A)
	is_equal(steam.keyboard, [0, Rect2i(field.get_global_rect())], "the keyboard comes, next to the field")
	is_true(Rect2i(Vector2i.ZERO, SCREEN).encloses(steam.keyboard[1]), "which is on the screen")
	steam.floating_gamepad_text_input_dismissed.emit()
	for i in 2: await process_frame
	is_equal([field.is_editing(), field.has_focus()], [false, true], "put away, and the controller goes on from there")
	await press(JOY_BUTTON_A)
	is_equal(steam.keyboard.size(), 2, "and back")
	ui.menu.close()
	for i in 3: await process_frame
	is_equal(steam.keyboard, [], "gone with the page")
	Ui.device = &"keys"
	ui.show_page(TYPES)
	for i in 4: await process_frame
	(PadInput._find(ui.menu, func(one: Node) -> bool: return one is UiField, [])[0] as UiField).edit()
	for i in 2: await process_frame
	is_equal(steam.keyboard, [], "nobody with a real keyboard sees it")
	ui.menu.close()
	Ui.device = &"pad"

func chatting() -> void:
	ui.show_page(&"list")
	for i in 4: await process_frame
	var entry := PadInput._find(ui.menu, func(one: Node) -> bool: return one is UiButton and one.accessibility_name == "Chat", [])
	is_equal(entry.size(), 1, "the chat is in the menu")
	entry[0].grab_focus()
	await press(JOY_BUTTON_A)
	is_equal([ui.chat.is_open, ui.menu.page, steam.keyboard.size()], [true, &"", 2], "it opens, with the keyboard")
	await press(JOY_BUTTON_B)
	is_equal([ui.chat.is_open, steam.keyboard, ui.layer()], [false, [], null], "and back to the game")
