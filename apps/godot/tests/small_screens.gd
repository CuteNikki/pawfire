extends "res://tests/checks.gd"
# What's shown on phones is as it's meant to be there: nothing stands outside of its panel or a few pixels further in than all the rest,
# nothing is said twice, and an empty middle of a wheel closes it

var ui := GameUi.new()
var game := UiExample.new()

func run() -> void:
	Ui.game = game
	Ui.is_calm = true
	game.fill("signed-in", "playing")
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": {}, &"offer": {}, &"snowball": &"", &"chat": [] })
	root.min_size = Vector2i(200, 200)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(ui)
	await _switches()

func _start(wide: Vector2i, device := &"touch") -> void:
	root.size = wide
	ui.set_device(device)
	await _settle()

func _settle() -> void: for i in 8: await process_frame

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

func _said(one: Control) -> String:
	var words: String = one.text if one is Label else one.get_parsed_text() if one is RichTextLabel else ""
	return words.replace(EvenLines.UNBROKEN, " ")
