extends "res://tests/checks.gd"
# What everyone has to know of is in sight without scrolling wherever all of it fits, and nothing that was is out of it for that

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1920, 1080)]
const WIDE: Array[int] = [320, 480, 640, 800, 1024, 1280, 1366, 1920]
const HIGH: Array[int] = [480, 540, 600, 650, 700, 768, 800, 900, 1080]
const BANNED := "You can't play until Dec 31, 2026, 12:11 AM. Reason: Insults"

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	root.min_size = Vector2i(200, 200)
	for size in SIZES:
		root.size = size
		await _measures(size)
	for phase: StringName in [&"menu", &"playing"]:
		await _start(phase)
		if phase == &"playing": ui.show_page(&"list")
		await _laptop(phase)
		await _large(phase)
		await _all_sizes(phase)
		ui.free()

func _start(phase: StringName) -> void:
	game.fill("signed-in", phase)
	UiState.the.change({ &"phase": phase, &"error": "", &"has_pad": false, &"account_role": null })
	ui = GameUi.new()
	root.add_child(ui)
	await _settle()

# With a controller there are more entries, and more for whoever looks after the game
func _show(has_pad: bool, role: Variant, error: String) -> void:
	ui.set_device(&"pad" if has_pad else &"keys")
	UiState.the.change({ &"has_pad": has_pad, &"account_role": role, &"error": error })
	if UiState.the.players: UiState.the.change({ &"players": UiState.the.players.merged({ UiState.the.you: UiState.the.players[UiState.the.you].merged({ role = role }, true) }, true) })

# With a ban, there's one thing more to read above the entries, and still all of them and the way out below
func _laptop(phase: StringName) -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768)]:
		root.size = size
		_show(false, null, BANNED if phase == &"menu" else "")
		await _settle()
		is_equal(_seen().size(), _buttons().size(), "%s, %s: all of the menu is in sight" % [phase, size])

# Where there's room, a message or a controller makes no entry smaller
func _large(phase: StringName) -> void:
	root.size = Vector2i(1920, 1080)
	_show(false, null, "")
	await _settle()
	var usual := _button("Settings").size
	for has_pad: bool in [false, true]: for role: Variant in [null, "developer"]: for error: String in ["", BANNED] if phase == &"menu" else [""]:
		_show(has_pad, role, error)
		await _settle()
		is_equal(_button("Settings").size, usual, "%s, controller %s, %s, %s: entries are as large as ever" % [phase, has_pad, role, error])
		is_equal(_seen().size(), _buttons().size(), "%s, controller %s, %s, %s: all of them are in sight" % [phase, has_pad, role, error])

# Nothing is out of sight that would be in it if the menu never got any closer together
func _all_sizes(phase: StringName) -> void:
	for wide in WIDE: for high in HIGH:
		root.size = Vector2i(wide, high)
		for how: Array in [[false, null, ""], [true, null, ""], [false, "developer", ""], [false, null, BANNED]]:
			if phase == &"playing" and how[2]: continue
			_show(how[0], how[1], how[2])
			var sheet := _sheet()
			sheet.gets_tighter = false
			_list().tighten(false)
			sheet.queue_sort()
			await _settle(3)
			var before := _seen()
			var is_enough := not (sheet.find_children("*", "UiScroll", true, false)[0] as UiScroll)._room() > 0
			sheet.gets_tighter = true
			sheet.queue_sort()
			await _settle(3)
			var lost := before.filter(func(one: String) -> bool: return not one in _seen())
			var what := "%s, %dx%d, controller %s, %s, %s" % [phase, wide, high, how[0], how[1], "banned" if how[2] else "as usual"]
			is_equal(lost, [], "%s: nothing went out of sight" % what)
			if _list().is_tight: is_equal(_seen().size(), _buttons().size(), "%s: it's only closer together if all of it fits then" % what)
			if is_enough: is_true(not _list().is_tight, "%s: where all of it fits anyway, it's as it always is" % what)
			# Looking whether it fits is nothing that has it look again
			var sorts := [0]
			var count := func() -> void: sorts[0] += 1
			sheet.sort_children.connect(count)
			await _settle(3)
			sheet.sort_children.disconnect(count)
			is_equal(sorts[0], 0, "%s: it comes to rest" % what)

func _sheet() -> UiSheet:
	for one: UiSheet in ui.menu.find_children("*", "UiSheet", true, false): if one.is_visible_in_tree(): return one
	return null
func _list() -> MenuList: return UiSheet._list_in(_sheet())
func _buttons() -> Array: return _sheet().find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.is_visible_in_tree())
func _seen() -> Array: return _buttons().filter(_is_seen).map(func(one: UiButton) -> String: return one.accessibility_name)

func _measures(size: Vector2i) -> void:
	await _start(&"playing")
	for measure: String in Moderation.MEASURES:
		UiState.the.change({ &"asking": { about = "measure", target = { player = "p2" }, name = "Biscuit", measure = measure } })
		await _settle()
		var notes := ui.asking.find_children("*", "Label", true, false).filter(func(one: Label) -> bool: return "not who did it" in one.text.replace(EvenLines.UNBROKEN, " "))
		is_true(notes.size() == 1 and _is_seen(notes[0]), "%s, %s: what they get to read is said in sight" % [size, measure])
		is_true(_is_seen(ui.asking.find_children("*", "LineEdit", true, false)[0]), "%s, %s: right above what to write" % [size, measure])
		UiState.the.change({ &"asking": {} })
		await _settle()
	ui.free()

func _button(words: String) -> UiButton:
	for one: UiButton in ui.menu.find_children("*", "UiButton", true, false): if one.is_visible_in_tree() and one.accessibility_name == words: return one
	return null

# All of it, and not behind the fade
func _is_seen(one: Control) -> bool:
	if not one or not one.is_visible_in_tree() or not Rect2(Vector2.ZERO, Ui.size).encloses(one.get_global_rect()): return false
	var list := PadInput._list_of(one)
	const FAINT := 8.0
	return not list or list.get_global_rect().grow(FAINT).encloses(one.get_global_rect())

func _settle(frames := 6) -> void: for i in frames: await process_frame
