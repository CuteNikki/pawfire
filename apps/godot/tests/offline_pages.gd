extends "res://tests/checks.gd"
# What the pages of the menu say while the connection is lost: that, once, and not on top of it what didn't work because of it

const PAGES: Array[StringName] = [&"camps", &"own-camp", &"camp", &"friends", &"party"]
# Those of the camp's page that ask the server for something
const TABS: Array[String] = ["People", "History"]

class Offline extends UiExample:
	var answers := false
	var asked := 0
	func read_camps() -> void:
		asked += 1
		UiState.the.change({ &"is_camps_unreachable": not answers })
	func read_own_camp() -> Variant: return super() if answers else false
	func read_camp_moderators(camp: String) -> Variant: return super(camp) if answers else null
	func read_kept_out(camp: String) -> Variant: return super(camp) if answers else null
	func read_camp_history(camp: String, before: String) -> Dictionary: return super(camp, before) if answers else {}

var ui: GameUi
var game := Offline.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	game.fill("signed-in", "playing")
	ui = GameUi.new()
	root.add_child(ui)
	# As someone who has just arrived, which closes what was open
	UiState.the.change({ &"phase": &"reconnecting" })
	await _settle()
	for page in PAGES:
		await _shows(page, String(page))
		if page == &"camp" or page == &"own-camp": for tab in TABS:
			ui.menu.close()
			await _settle()
			await _shows(page, "%s, %s" % [page, tab], tab)
	await _comes_back()
	ui.queue_free()
	await process_frame

# Without an answer at first, then without a connection, and with one again
func _shows(page: StringName, what: String, tab := "") -> void:
	UiState.the.change({ &"phase": &"playing", &"error": "", &"is_camps_unreachable": false })
	# The own camp needs an answer to have any tabs
	game.answers = page == &"own-camp" and tab != ""
	ui.show_page(page)
	await _settle()
	game.answers = false
	if tab:
		for button: UiButton in ui.menu.find_children("*", "UiButton", true, false): if button.is_visible_in_tree() and tab in [button.text, button.accessibility_name]: button.pressed.emit()
		await _settle()
		is_true(_problems().size() > 0, "%s: says that it didn't work" % what)
	UiState.the.change({ &"phase": &"reconnecting" })
	await _settle()
	is_equal(_problems(), [Hud.LOST], "%s: once that the connection is lost" % what)
	if page == &"camps":
		UiState.the.change({ &"error": "Can't reach the camp." })
		await _settle()
		is_equal(_problems(), [Hud.LOST], "%s: also after trying to go to another one" % what)

func _comes_back() -> void:
	UiState.the.change({ &"phase": &"playing", &"error": "" })
	ui.show_page(&"camps")
	await _settle()
	is_equal(_problems(), ["Can't reach the camps. Check your connection."], "with a connection, it says what doesn't work")
	UiState.the.change({ &"phase": &"reconnecting" })
	await _settle()
	game.answers = true
	var before := game.asked
	UiState.the.change({ &"phase": &"playing" })
	await _settle()
	is_true(game.asked > before, "it reads the camps again once it's back")
	is_equal(_problems(), [], "and there's nothing left to say")

func _problems() -> Array: return ui.menu.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree() and label.theme_type_variation == &"Problem").map(func(label: Label) -> String: return label.text.replace("\u00a0", " "))
func _settle() -> void: for i in 6: await process_frame
