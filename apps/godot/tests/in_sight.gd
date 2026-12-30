extends "res://tests/checks.gd"
# What everyone has to know of is in sight on a laptop and a Steam Deck, without scrolling

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1920, 1080)]
const BANNED := "You can't play until Dec 31, 2026, 12:11 AM. Reason: Insults"

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	root.min_size = Vector2i(200, 200)
	for size in SIZES:
		root.size = size
		await _home(size)
		await _playing(size)
		await _measures(size)

func _start(phase: StringName) -> void:
	game.fill("signed-in", phase)
	UiState.the.change({ &"phase": phase, &"error": "", &"has_pad": false, &"account_role": null })
	ui = GameUi.new()
	root.add_child(ui)
	await _settle()

# Who they are signed in as and the way out, however much there is above them
func _home(size: Vector2i) -> void:
	await _start(&"menu")
	for has_pad: bool in [false, true]: for role: Variant in [null, "developer"]: for error: String in ["", BANNED]:
		ui.set_device(&"pad" if has_pad else &"keys")
		UiState.the.change({ &"has_pad": has_pad, &"account_role": role, &"error": error })
		await _settle()
		var what := "%s, controller %s, %s, %s" % [size, has_pad, role, "banned" if error else "as usual"]
		for words: String in ["Play now", "nikki", "Quit"]: is_true(_is_seen(_button(words)), "%s: %s is in sight" % [what, words])
		# With more above it, the list may scroll
		if not has_pad and not role and not error: is_true(_is_seen(_button("Settings")), "%s: so is the last entry" % what)
	ui.free()

# The same for the menu while playing
func _playing(size: Vector2i) -> void:
	await _start(&"playing")
	for has_pad: bool in [false, true]: for role: Variant in [null, "developer"]:
		ui.set_device(&"pad" if has_pad else &"keys")
		UiState.the.change({ &"has_pad": has_pad, &"account_role": role, &"players": UiState.the.players.merged({ UiState.the.you: UiState.the.players[UiState.the.you].merged({ role = role }, true) }, true) })
		ui.show_page(&"list")
		await _settle()
		for words: String in ["Keep playing", "Settings", "nikki", "Back to the fire", "Leave the camp", "Quit the game"]: is_true(_is_seen(_button(words)), "%s, playing, controller %s, %s: %s is in sight" % [size, has_pad, role, words])
	ui.free()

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

func _settle() -> void: for i in 6: await process_frame
