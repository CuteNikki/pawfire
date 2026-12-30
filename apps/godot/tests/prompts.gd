extends "res://tests/checks.gd"
# What to press: every controller has an icon for every button that the game speaks of, and the game knows which one it is

# Vendor and product, and the name that programs get for it
const NUMBERED: Array[Array] = [
	[0x045e, 0x0b12, "Xbox Series X Controller", &"xbox"], [0x045e, 0x02ea, "Xbox One S Controller", &"xbox"], [0x045e, 0x0b00, "Xbox One Elite 2 Controller", &"xbox"],
	[0x045e, 0x028e, "Xbox 360 Controller", &"xbox_360"], [0x045e, 0x0719, "Xbox 360 Wireless Receiver", &"xbox_360"], [0x046d, 0xc21d, "Logitech Gamepad F310", &"xbox_360"],
	[0x054c, 0x0ce6, "DualSense Wireless Controller", &"playstation_5"], [0x054c, 0x0df2, "DualSense Edge Wireless Controller", &"playstation_5"],
	[0x054c, 0x05c4, "PS4 Controller", &"playstation_4"], [0x054c, 0x09cc, "Sony Interactive Entertainment Wireless Controller", &"playstation_4"],
	[0x1532, 0x0401, "Razer Panthera", &"playstation_4"],
	[0x054c, 0x0268, "Sony PLAYSTATION(R)3 Controller", &"playstation_3"], [0x054c, 0xffff, "A new one", &"playstation_5"],
	[0x057e, 0x2009, "Nintendo Switch Pro Controller", &"switch"], [0x057e, 0x2008, "Nintendo Switch Joy-Con (L/R)", &"switch"],
	[0x0f0d, 0x00c1, "HORIPAD", &"switch"], [0x0e6f, 0x0185, "PDP Wired Fight Pad Pro", &"switch"], [0x057e, 0xffff, "A new one", &"switch"],
	[0x057e, 0x2006, "Nintendo Switch Joy-Con (L)", &"joy_con_left"], [0x057e, 0x2067, "Nintendo Switch 2 Joy-Con (L)", &"joy_con_left"],
	[0x057e, 0x2007, "Nintendo Switch Joy-Con (R)", &"joy_con_right"], [0x057e, 0x2066, "Nintendo Switch 2 Joy-Con (R)", &"joy_con_right"],
	[0x057e, 0x0337, "Nintendo GameCube Controller", &"gamecube"], [0x057e, 0x2073, "Nintendo GameCube Controller", &"gamecube"],
	[0x0079, 0x1846, "DragonRise GameCube Controller Adapter", &"gamecube"], [0x20d6, 0xa711, "PowerA Wired Controller Nintendo GameCube Style", &"gamecube"],
	[0x057e, 0x2069, "Nintendo Switch 2 Pro Controller", &"switch_2"], [0x057e, 0x2068, "Nintendo Switch 2 Joy-Con (L/R)", &"switch_2"],
	[0x057e, 0x0330, "Nintendo Wii U Pro Controller", &"wii_u"], [0x057e, 0x0330, "Nintendo Wii Remote Pro Controller", &"wii_u"],
	[0x28de, 0x1205, "Steam Deck", &"steam_deck"], [0x28de, 0x1302, "Steam Controller", &"steam_controller"], [0x28de, 0x1304, "Steam Controller", &"steam_controller"],
	[0x28de, 0x1102, "Steam Controller", &"steam_controller_2015"], [0x28de, 0x1142, "Steam Controller", &"steam_controller_2015"],
	# Steam's virtual one, which says nothing about the real one unless SDL has its name
	[0x28de, 0x11ff, "Microsoft X-Box 360 pad 0", &"xbox"], [0x28de, 0x11ff, "Steam Virtual Gamepad", &"xbox"], [0x28de, 0x11ff, "PS5 Controller", &"playstation_5"],
	[0x1234, 0x5678, "Some USB Gamepad", &"xbox"],
]
# All that browsers and Android say
const NAMED: Dictionary[String, StringName] = {
	# Chrome
	"DualSense Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)": &"playstation_5",
	"Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)": &"playstation_4",
	"Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)": &"switch",
	"Xbox 360 Controller (XInput STANDARD GAMEPAD)": &"xbox",
	"Microsoft X-Box 360 pad 0 (STANDARD GAMEPAD Vendor: 28de Product: 11ff)": &"xbox",
	"Microsoft X-Box 360 pad (STANDARD GAMEPAD Vendor: 045e Product: 028e)": &"xbox_360",
	"Microsoft Controller (STANDARD GAMEPAD Vendor: 045e Product: 0b12)": &"xbox",
	"8BitDo Ultimate 2C Wireless Controller (STANDARD GAMEPAD Vendor: 2dc8 Product: 310a)": &"xbox",
	# Firefox
	"054c-0ce6-DualSense Wireless Controller": &"playstation_5",
	"054c-05c4-Wireless Controller": &"playstation_4",
	"057e-2009-Pro Controller": &"switch",
	"28de-1205-Valve Software Steam Deck Controller": &"steam_deck",
	"xinput": &"xbox",
	# Safari, with numbers and without
	"54c-9cc-Wireless Controller": &"playstation_4",
	"57e-2009-Pro Controller": &"switch",
	"DualSense Wireless Controller Extended Gamepad": &"playstation_5",
	"DUALSHOCK 4 Wireless Controller Extended Gamepad": &"playstation_4",
	"Xbox Wireless Controller Extended Gamepad": &"xbox",
	"Pro Controller Extended Gamepad": &"switch",
	"Joy-Con (L/R) Extended Gamepad": &"switch",
	"Joy-Con (L) Extended Gamepad": &"joy_con_left",
	"Joy-Con (R) Extended Gamepad": &"joy_con_right",
	"Extended Gamepad": &"xbox",
	# Android, and names alone
	"Wireless Controller": &"playstation_4",
	"Sony PLAYSTATION(R)3 Controller": &"playstation_3",
	"PLAYSTATION(R)3 Controller": &"playstation_3",
	"Nintendo Switch Pro Controller": &"switch",
	"Nintendo Switch 2 Pro Controller": &"switch_2",
	"Nintendo Switch 2 Joy-Con (R)": &"joy_con_right",
	"Nintendo Switch Left Joy-Con": &"joy_con_left",
	"Nintendo GameCube Controller": &"gamecube",
	"Steam Frame Controller": &"steam_frame",
	"8BitDo SN30 Pro": &"xbox",
	"": &"xbox",
}
const STEAM: Dictionary[int, StringName] = {
	0: &"", 1: &"steam_controller_2015", 2: &"xbox_360", 3: &"xbox", 4: &"", 5: &"playstation_4", 6: &"", 7: &"", 8: &"switch", 9: &"", 10: &"switch", 11: &"",
	12: &"playstation_3", 13: &"playstation_5", 14: &"steam_deck", 15: &"xbox", 16: &"switch_2", 17: &"steam_controller", 18: &"steam_frame", 255: &"",
}
const NOWHERE := 7

func run() -> void:
	_icons()
	_recognizes()
	Ui.is_calm = true
	Ui.game = UiExample.new()
	Ui.game.fill("signed-in", "playing")
	root.size = Vector2i(1280, 720)
	var ui := GameUi.new()
	root.add_child(ui)
	await _settle()
	await _decides(ui)
	await _shows(ui)
	await _fits(ui)
	_keys()
	await _learns(ui)
	ui.free()

func _icons() -> void:
	var asked := RegEx.create_from_string("KeyCap\\.(?:button\\(|action\\(&\"\\w+\", )&\"(\\w+)\"")
	var used: Dictionary[String, bool] = {}
	for file: String in scripts_with("KeyCap.", "res://game"): for one in asked.search_all(FileAccess.get_file_as_string(file)): used[one.get_string(1)] = true
	for one: Array in ControlsSettings._pad_controls(): for part: Variant in one[0]: if part is Dictionary: used[String(part.set.which)] = true
	is_true(used.size() >= 14, "%d buttons are spoken of" % used.size())
	var texts: Array[String] = []
	for controller in Prompts.CONTROLLERS:
		for which in used:
			var about: Array = Prompts.CONTROLLERS[controller].buttons.get(StringName(which), [])
			is_true(about and about[0] and Prompts.SHAPES[about[1]][1], "%s has an icon for %s" % [controller, which])
			if about and which in ["left", "right", "up_down"]: is_true(Prompts.SHAPES[about[1]][2] != "", "%s: which way %s is" % [controller, which])
		texts.append(Prompts.CONTROLLERS[controller].name)
	for one in Prompts.OTHERS: is_true(Prompts.SHAPES[Prompts.OTHERS[one][1]][1] != "", "%s has an icon" % one)
	for shape in Prompts.SHAPES: for path: String in shape.slice(1): if path: is_true(PromptIcon._texture("<path fill='white' d='%s'/>" % path, shape[0], 24).get_image().get_used_rect().has_area(), "can be drawn: " + path.left(40))
	is_equal(Settings.OPTIONS[&"button_icons"], [&"auto"] + Prompts.CONTROLLERS.keys(), "all of them can be picked")

func _recognizes() -> void:
	for one in NUMBERED: is_equal(Pad.family_of(one[2], { vendor_id = str(one[0]), product_id = str(one[1]), raw_name = one[2] }), one[3], "%04x:%04x %s" % one.slice(0, 3))
	for name in NAMED: is_equal(Pad.family_of(name), NAMED[name], name)
	# With Steam in between, but it tells which one it is
	is_equal(Pad.family_of("Xbox 360 Controller", { vendor_id = str(0x045e), product_id = str(0x028e), steam_input_index = "1" }), &"xbox_360", "an old one through Steam")
	is_equal(Pad.family_of("PS5 Controller", { vendor_id = str(0x054c), product_id = str(0x0ce6), steam_input_index = "1" }), &"playstation_5", "one that Steam tells about")
	for type in STEAM: is_equal(Pad.family_of_steam(type), STEAM[type], "Steam's number %d" % type)

# The player, then what's told, then what's found out, then Xbox. Everything else is drawn anew at once.
func _decides(ui: GameUi) -> void:
	var was: StringName = Settings.of(&"button_icons")
	Settings.change({ &"button_icons": &"auto" }, false)
	is_true(Input.get_connected_joypads().all(func(one: int) -> bool: return Input.is_joy_known(one) or not one in Pad._connected), "a keyboard isn't one")
	Pad._connected.clear()
	var shown := [0]
	var count := func() -> void: shown[0] += 1
	ui.use_pad(NOWHERE)
	await _settle()
	ui.changed.connect(count)
	is_equal(Pad.family, &"xbox", "nobody knows it")
	Pad._found[NOWHERE] = &"playstation_4"
	ui.use_pad(NOWHERE)
	await _settle()
	is_equal([Pad.family, shown[0]], [&"playstation_4", 1], "by its numbers or its name")
	Pad.tell(NOWHERE, &"steam_deck")
	ui.look_at_pad()
	await _settle()
	is_equal([Pad.family, shown[0]], [&"steam_deck", 2], "what's told is right")
	Settings.change({ &"button_icons": &"wii_u" }, false)
	await _settle()
	is_equal([Pad.family, Pad.recognized, shown[0]], [&"wii_u", &"steam_deck", 3], "the player is always right")
	Settings.change({ &"button_icons": &"auto" }, false)
	Pad.tell(NOWHERE, &"")
	ui.look_at_pad()
	await _settle()
	is_equal(Pad.family, &"playstation_4", "once it's no longer told")
	# Two of them that do the same at the same time, over and over
	Pad._found[NOWHERE + 1] = &"xbox"
	shown[0] = 0
	for i in 5:
		ui.use_pad(NOWHERE + 1)
		ui.use_pad(NOWHERE)
		await process_frame
	is_equal([Pad.family, shown[0]], [&"playstation_4", 0], "nothing flickers")
	ui.use_pad(NOWHERE + 1)
	await _settle()
	is_equal([Pad.family, shown[0]], [&"xbox", 1], "the one used last")
	Input.joy_connection_changed.emit(NOWHERE, false)
	Input.joy_connection_changed.emit(NOWHERE, true)
	await _settle()
	is_equal([Pad.which, shown[0]], [NOWHERE + 1, 1], "one that's plugged in doesn't replace the one they play with")
	Pad.tell(NOWHERE + 1, &"switch")
	Input.joy_connection_changed.emit(NOWHERE + 1, false)
	is_equal(Pad.which, NOWHERE + 1, "nothing changes as long as there's no other in use")
	Pad._found[NOWHERE + 1] = &"playstation_4"
	Input.joy_connection_changed.emit(NOWHERE + 1, true)
	await _settle()
	is_equal([Pad.which, Pad.recognized], [NOWHERE + 1, &"xbox"], "another one that's plugged in there is looked at anew")
	ui.set_device(&"keys")
	Input.joy_connection_changed.emit(NOWHERE, true)
	is_equal(Pad.which, NOWHERE, "with nobody playing with one, it's the one that was just plugged in")
	await _next_to_virtual(ui, shown)
	ui.changed.disconnect(count)
	Settings.change({ &"button_icons": was }, false)

# Steam's virtual controller does everything that the real one does next to it, before it or after it
func _next_to_virtual(ui: GameUi, shown: Array) -> void:
	const REAL := NOWHERE
	const VIRTUAL := NOWHERE + 1
	Pad._found[REAL] = &"playstation_5"
	Pad._found[VIRTUAL] = &"xbox"
	Pad._connected[VIRTUAL] = true
	ui.use_pad(VIRTUAL)
	await _settle()
	is_equal(Pad.family, &"playstation_5", "the real one, also if only the virtual one is heard")
	shown[0] = 0
	for order: Array in [[REAL, VIRTUAL], [VIRTUAL, REAL]]:
		for i in 5:
			for one: int in order:
				ui.use_pad(one)
				is_equal(Pad.which, REAL, "the real one in any order")
			await process_frame
	is_equal([Pad.family, shown[0]], [&"playstation_5", 0], "and nothing is drawn anew")
	Pad.tell(VIRTUAL, &"switch")
	ui.use_pad(VIRTUAL)
	is_equal(Pad.family, &"switch", "but Steam knows best")
	Pad.tell(VIRTUAL, &"")
	Input.joy_connection_changed.emit(REAL, false)
	ui.use_pad(VIRTUAL)
	is_equal([Pad.which, Pad.family], [VIRTUAL, &"xbox"], "the virtual one, once it's alone")
	Input.joy_connection_changed.emit(REAL, true)
	is_equal(Pad.which, REAL, "a real one takes over from it as soon as it's there")
	for one: int in [REAL, VIRTUAL]: Input.joy_connection_changed.emit(one, false)
	await _settle()

# Everything is as large as before with another controller
func _shows(ui: GameUi) -> void:
	for slot: Control in [AboveWorld.offer_slot, AboveWorld.neighbor_slot]: slot.show()
	for one: StringName in [&"walk", &"run", &"emotes", &"up", &"throw"]:
		is_true(HintRow.words(one)[0].all(func(part: Dictionary) -> bool: return part.type == PromptIcon), "an icon for " + one)
	var sizes := {}
	for controller in Prompts.CONTROLLERS:
		Settings.change({ &"button_icons": controller }, false)
		ui.set_device(&"pad")
		ui.show_page(&"settings")
		await _settle()
		for tab: UiButton in ui.menu.find_children("*", "UiButton", true, false): if tab.text == "Controls": tab.pressed.emit()
		await _settle()
		var icons := root.find_children("*", "PromptIcon", true, false).filter(func(icon: PromptIcon) -> bool: return icon.is_visible_in_tree())
		is_true(icons.size() > 18 and icons.all(func(icon: PromptIcon) -> bool: return icon.controller == controller and icon.accessibility_name != ""), "%s: %d icons" % [controller, icons.size()])
		var rects := icons.map(func(icon: PromptIcon) -> Rect2: return icon.get_global_rect())
		if not sizes: sizes = { rects = rects }
		is_equal(rects, sizes.rects, "%s: all in the same place" % controller)
	Settings.change({ &"button_icons": &"auto" }, false)
	for controller: StringName in [&"xbox", &"playstation_5"]:
		Settings.change({ &"button_icons": controller }, false)
		var said := str(AudioSettings.rows()).replace(EvenLines.UNBROKEN, " ")
		for which: StringName in [&"l2", &"left"]: is_true("while you hold %s on your controller" % Prompts.CONTROLLERS[controller].buttons[which][0] in said, "%s: what to hold to talk with %s" % [controller, which])
	Settings.change({ &"button_icons": &"auto" }, false)
	ui.menu.close()
	ui.set_device(&"keys")

# Whichever keys they picked, and however narrow the phone is, there's room for what a key does next to it
func _fits(ui: GameUi) -> void:
	var was: Dictionary = Settings.of(&"keys")
	for code: Key in [KEY_KP_0, KEY_KP_MULTIPLY]:
		var keys := Keys.USUAL
		for way: StringName in [&"forward", &"left", &"back", &"right"]: keys = Keys.pick(keys, way, code + [&"forward", &"left", &"back", &"right"].find(way))
		Settings.change({ &"keys": keys }, false)
		for wide: int in [320, 360, 402, 1280]:
			root.size = Vector2i(wide, 720)
			ui.set_device(&"keys")
			ui.show_page(&"settings")
			await _settle()
			for tab: UiButton in ui.menu.find_children("*", "UiButton", true, false): if tab.text == "Controls": tab.pressed.emit()
			await _settle()
			var rows := ui.menu.find_children("*", "KeysRow", true, false)
			is_true(rows.size() > 10, "%d: there are rows" % wide)
			for row: KeysRow in rows:
				var name: Label = row.get_child(0)
				var needed := name.get_theme_font(&"font").get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name.get_theme_font_size(&"font_size")).x
				is_true(name.size.x >= minf(needed, floorf(row.size.x * KeysRow.LEAST)) and name.size.y <= row.size.y, "%d: room for \"%s\", which is %s" % [wide, name.text, name.size])
				is_true(row.size.x <= wide and row.get_children().all(func(one: Control) -> bool: return Rect2(Vector2.ZERO, row.size).encloses(one.get_rect())), "%d: all of \"%s\" is in its row" % [wide, name.text])
				if wide == 1280: is_true(row.get_children().slice(1).all(func(one: Control) -> bool: return absf(one.get_rect().get_center().y - row.size.y / 2) <= 1), "\"%s\" in one line" % name.text)
			ui.menu.close()
	root.size = Vector2i(1280, 720)
	Settings.change({ &"keys": was }, false)
	await _settle()

func _keys() -> void:
	var words := func(cap: Dictionary) -> Array: return [cap.set[&"accessibility_name"], cap.children.children.children.map(func(part: Variant) -> Variant: return null if part == null else part.set.get(&"text", part.set.get(&"which")))]
	is_equal(words.call(KeyCap.key(KEY_SHIFT)), ["Shift", ["arrow-big-up", "Shift" if KeyCap.HAS_WORDS else null]], "a sign and what it's called")
	is_equal(words.call(KeyCap.key(KEY_SHIFT, &"", true)), ["Shift", ["arrow-big-up", null]], "only the sign where it's small")
	is_equal(words.call(KeyCap.key(KEY_PAGEUP)), ["Page up", [null, "PgUp"]], "short, but said in full")
	is_equal(words.call(KeyCap.key("Ö")), ["Ö", [null, "Ö"]], "a letter")
	for code in Keys.SIGNS: is_true(Keys.SIGNS[code] in Prompts.SIGNS, "a sign for " + Keys.name_of(code))

# Browsers only know what's written on a key once it's typed: it's then there wherever that key already was
func _learns(ui: GameUi) -> void:
	const OTHERS := 0x0410
	var was := Keys._written
	var hint: HintRow = ui.hud.find_children("*", "HintRow", true, false)[0]
	# How to get to where these letters are
	var places: Dictionary[String, Callable] = {
		"REFWASDBVT": func() -> void:
			ui.menu.close()
			await _settle()
			Learned._times.erase("walk")
			hint._now = &"walk"
			hint._began = hint._time
			hint.rerender(),
		"M": ui.show_page.bind(&"list"),
		"WASDC": func() -> void:
			ui.show_page(&"settings")
			await _settle()
			for tab: UiButton in ui.menu.find_children("*", "UiButton", true, false): if tab.text == "Controls": tab.pressed.emit(),
		"P": func() -> void:
			ui.menu.close()
			UiState.the.change({ &"is_photo": true }),
	}
	for wanted in places:
		Keys._written = {}
		Settings.the.changed.emit(&"keys")
		await places[wanted].call()
		await _settle()
		var before := _written_on(root)
		var letters := before.filter(func(words: String) -> bool: return words.length() == 1 and Keys.is_letter(words.unicode_at(0)))
		is_true(Array(wanted.split("")).all(func(letter: String) -> bool: return letter in letters), "all of %s are shown: %s" % [wanted, before])
		var drawn: Dictionary[Object, bool] = {}
		for one: HudButton in root.find_children("*", "HudButton", true, false): one.draw.connect(func() -> void: drawn[one] = true, CONNECT_ONE_SHOT)
		for code in range(KEY_A, KEY_Z + 1): Keys._written[code] = char(OTHERS + code - KEY_A)
		Settings.the.changed.emit(&"keys")
		await _settle()
		is_equal(_written_on(root), before.map(func(words: String) -> String: return char(OTHERS + words.unicode_at(0) - KEY_A) if words in letters else words), "what's on the keys now")
		for one: HudButton in root.find_children("*", "HudButton", true, false):
			if one.is_visible_in_tree() and Keys.is_letter(one.key): is_true(one in drawn, "%s is drawn anew" % one.accessibility_name)
	UiState.the.change({ &"is_photo": false })
	Learned.forget_all()
	Keys._written = was
	Settings.the.changed.emit(&"keys")

# Everything that's written on a key which can be seen now
func _written_on(place: Node) -> Array:
	var found := []
	for one: Control in place.find_children("*", "Control", true, false):
		if not one.is_visible_in_tree(): continue
		if one is Label and String(one.theme_type_variation).begins_with("KeyName"): found.append(one.text)
		elif one is HudButton and one.key: found.append(one.words)
	return found

func _settle() -> void: for i in 4: await process_frame
