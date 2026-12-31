extends "res://tests/checks.gd"
# What's shown on phones is as it's meant to be there: nothing stands outside of its panel or a few pixels further in than all the rest,
# nothing is said twice, and an empty middle of a wheel closes it

class Near:
	extends UiExample
	var there := {}
	func whereabouts() -> Dictionary: return there if there else super()

var ui := GameUi.new()
var game := Near.new()

func run() -> void:
	Ui.game = game
	Ui.is_calm = true
	game.fill("signed-in", "playing")
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": {}, &"offer": {}, &"snowball": &"", &"chat": [] })
	root.min_size = Vector2i(200, 200)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(ui)
	await _suggestions()
	await _long_names()
	await _descriptions()
	await _same_names()
	await _switches()
	await _lost()
	await _middle()
	_words()

func _start(wide: Vector2i, device := &"touch") -> void:
	root.size = wide
	ui.set_device(device)
	await _settle()

func _settle() -> void: for i in 8: await process_frame

# However few there are, all of them may not fit above a keyboard
func _suggestions() -> void:
	for wide: Vector2i in [Vector2i(320, 568), Vector2i(568, 320), Vector2i(844, 390)]:
		await _start(wide)
		for text: String in ["/", "/w", "/wa"]:
			ui.chat.open()
			ui.chat._write({ text = text, closes = false })
			await _settle()
			var scroll: UiScroll = ui.chat._panel.find_children("*", "UiScroll", true, false)[0]
			var bar := scroll.get_v_scroll_bar()
			is_true(not bar.visible or ui.chat._panel.get_global_rect().encloses(bar.get_global_rect()), "%s, %s: the bar beside what to finish it with is in the panel" % [wide, text])
			ui.chat.close()

# Whom something is for never takes the room for what's written, nor the button's
func _long_names() -> void:
	var before := UiState.the.players
	var usual: Dictionary = before.values()[0]
	var someone := func(id: String, name: String) -> Dictionary: return usual.merged({ id = id, name = name }, true)
	UiState.the.change({ &"you": "me", &"players": { me = someone.call("me", "Ada"), b = someone.call("b", "Juniper the old bear"), c = someone.call("c", "Juniper the old bear"), w = someone.call("w", "W".repeat(Protocol.MAX_NAME_LENGTH)) } })
	for wide: Vector2i in [Vector2i(320, 568), Vector2i(360, 640), Vector2i(1280, 720)]:
		await _start(wide, &"touch" if wide.x < 500 else &"keys")
		for id: String in ["b", "w", ""]:
			ui.chat.open()
			if id: ChatTalk.pick({ id = id, name = UiState.the.players[id].name })
			else: ChatTalk.write_to_everyone()
			await _settle()
			var panel := ui.chat._panel.get_global_rect()
			var button: Control = ui.chat._panel.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == "Send")[0]
			is_true(Rect2(Vector2.ZERO, wide).encloses(panel) and panel.encloses(button.get_global_rect()), "%s: the chat is on the screen for '%s'" % [wide, id])
			is_true(ui.chat._field.size.x >= ChatBox.FIELD, "%s: with room to write to '%s': %s of %s" % [wide, id, ui.chat._field.size.x, panel.size.x])
	ChatTalk.write_to_everyone()
	ui.chat.close()
	UiState.the.change({ &"players": before })

func _is_whole(label: Label) -> bool: return label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x <= label.size.x + 1

func _rows() -> Array[Node]: return ui.chat._rows.find_children("*", "Label", true, false)

# What a command does is there to read as a whole, also if that takes two lines, and with a party at the side
func _descriptions() -> void:
	var member := { name = "Bee", look = {}, isOnline = true, inMenu = true, camp = null, player = null }
	UiState.the.change({ &"party": { id = "p", you = "m1", leader = "m1", isPublic = false, comesAlong = false, waiting = [], members = [member.merged({ id = "m1" }), member.merged({ id = "m2" })] } })
	await _start(Vector2i(320, 568))
	for text: String in ["/", "/help", "/help people", "/help fun", "/help your camp", "/help party", "/season ", "/dance "]:
		ui.chat.open()
		ui.chat._write({ text = text, closes = false })
		await _settle()
		for label: Label in _rows(): if label.theme_type_variation == &"Small": is_true(_is_whole(label), "%s: '%s' isn't cut off" % [text, label.text])
		is_true(ui.chat._panel.size.x > 300, "%s: as wide as there's room" % text)
	# Nor what's wrong with it, or comes next
	ChatTalk.pick({}, true)
	ui.chat._write({ text = "/me waves", closes = false })
	await _settle()
	var said := ui.chat._panel.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.text.replace("\u00a0", " ") == Commands.EVERYONE_READS)
	is_true(said and _is_whole(said[0]), "why it can't be sent isn't cut off")
	ChatTalk.write_to_everyone()
	ui.chat._write({ text = "", closes = false })
	ui.chat.close()
	UiState.the.change({ &"party": {} })

# Those with the same name are told apart by how far away they are, when there's nothing else
func _same_names() -> void:
	var before := UiState.the.players
	var usual: Dictionary = before.values()[0]
	var bear := usual.merged({ name = "Juniper the old bear", role = "moderator", isCampModerator = true }, true)
	UiState.the.change({ &"you": "me", &"players": { me = usual.merged({ id = "me", name = "Ada" }, true), b = bear.merged({ id = "b" }, true), c = bear.merged({ id = "c" }, true) } })
	game.there = { you = { x = 0.0, z = 0.0 }, others = { b = { x = 60.0, z = 0.0 }, c = { x = 30.0, z = 0.0 } } }
	await _start(Vector2i(320, 568))
	ui.chat.open()
	ui.chat._write({ text = "/mute @J", closes = false })
	await _settle()
	for words: String in ["80 steps away", "40 steps away"]: is_true(_rows().any(func(label: Label) -> bool: return label.text == words and _is_whole(label)), "'%s' is there to read" % words)
	is_true(_rows().all(func(label: Label) -> bool: return _is_whole(label) or label.text.begins_with("@")), "and all else but their names")
	ui.chat._write({ text = "", closes = false })
	ui.chat.close()
	UiState.the.change({ &"players": before })
	game.there = {}

# Also once the window got that narrow, as browsers have it at first
func _switches() -> void:
	await _start(Vector2i(844, 390))
	for wide: Vector2i in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(320, 568)]:
		root.size = wide
		await _settle()
		ui.show_page(&"settings")
		# The first page is made over a few frames
		var pages: Array = []
		while not pages:
			await process_frame
			pages = ui.menu.find_children("*", "Control", true, false).filter(func(one: Control) -> bool: return one is SettingsPage)
		pages[0].open("Controls")
		await _settle()
		var starts := {}
		for words: Control in ui.menu.find_children("*", "Control", true, false): if _said(words) in ["Sensitivity", "Always run"]: starts[_said(words)] = words.global_position.x
		is_equal(starts.size(), 2, "%s: both rows are there" % wide)
		is_equal(starts.get("Always run"), starts.get("Sensitivity"), "%s: rows with a switch begin where all others do" % wide)
		ui.menu.close()

func _lost() -> void:
	await _start(Vector2i(1280, 720), &"keys")
	UiState.the.change({ &"phase": &"reconnecting" })
	await _settle()
	is_equal(_told(), 1, "it says once that the connection is gone")
	ui.show_page(&"list")
	await _settle()
	is_equal(_told(), 1, "and once with a menu open")
	ui.menu.close()
	await _settle()
	is_equal(_told(), 1, "and after it")
	UiState.the.change({ &"phase": &"playing" })

func _told() -> int:
	return ui.find_children("*", "Control", true, false).filter(func(one: Control) -> bool: return one.is_visible_in_tree() and _said(one) == Hud.LOST).size()

func _said(one: Control) -> String:
	var words: String = one.text if one is Label else one.get_parsed_text() if one is RichTextLabel else ""
	return words.replace(EvenLines.UNBROKEN, " ")

func _middle() -> void:
	await _start(Vector2i(390, 844))
	ui.hud.open_wheel(&"emotes")
	await _settle()
	_tap(ui.hud.wheel()._center)
	await _settle()
	is_true(not ui.hud.has_wheel(), "a tap on the empty middle closes the wheel")
	ui.hud.open_wheel(&"emotes")
	await _settle()
	_tap(ui.hud.wheel()._center - Vector2(0, Wheel.LABELS))
	await _settle()
	is_true(ui.hud.has_wheel(), "one on a group opens that")
	_tap(ui.hud.wheel()._center)
	await _settle()
	is_true(ui.hud.has_wheel() and not ui.hud.wheel()._group, "and the arrow there goes back")
	ui.hud.wheel().close()
	ui.set_device(&"keys")
	ui.hud.open_wheel(&"emotes")
	await _settle()
	_tap(ui.hud.wheel()._center)
	await _settle()
	is_true(ui.hud.has_wheel(), "a click there does nothing, as the wheel opens around the mouse")
	ui.hud.wheel().close()

# As a finger gets to it, which Godot makes clicks of
func _tap(at: Vector2) -> void:
	for is_down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = is_down
		ui.hud.wheel()._hear_mouse(event)

func _words() -> void:
	for is_coarse: bool in [true, false]:
		Ui.is_coarse = is_coarse
		var said := JSON.stringify(GraphicsSettings._limits_in_browser().map(func(row: Dictionary) -> String: return var_to_str(row)))
		is_equal(said.contains("computer") or said.contains("window."), not is_coarse, "only computers are told about computers and windows")
