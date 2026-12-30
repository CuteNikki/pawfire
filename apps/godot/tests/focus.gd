extends "res://tests/checks.gd"
# Where the keys and a controller begin on a page of the menu or in a question, and that they're back there after what came of it

const PAGES: Array[StringName] = [&"list", &"catches", &"camps", &"friends", &"party", &"camp", &"new-camp", &"own-camp", &"settings", &"character", &"account", &"map"]
const LOOKS := 0.1

# Whose camp takes a moment to be read
class Slow extends UiExample:
	signal answers
	func read_own_camp() -> Variant:
		await answers
		return super()

var ui: GameUi
var game := Slow.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	game.fill("signed-in", "playing")
	ui = GameUi.new()
	root.add_child(ui)
	for device: StringName in [&"keys", &"pad"]:
		ui.set_device(device)
		for page in PAGES:
			ui.show_page(page)
			await _settle()
			if page == &"own-camp":
				is_equal(_on(), "Back", "%s: there's nothing else yet" % device)
				game.answers.emit()
				await create_timer(LOOKS * 3).timeout
			# There's nothing to press among the catches
			if page == &"catches": continue
			if page == &"account":
				is_equal(_on(), "Back", "%s: nobody signs out by pressing the same button twice" % device)
				continue
			is_true(_on() not in ["Back", "Close", ""], "%s: %s begins on %s" % [device, page, _on()])
	await _question()
	await _comes_back()
	await _stays()
	ui.queue_free()
	await process_frame

func _question() -> void:
	ui.show_page(&"camp")
	await _settle()
	var picked: UiButton = ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == "Voice chat")[0]
	picked.grab_focus()
	UiState.the.change({ &"asking": { about = "block", id = "someone", name = "Hazel" } })
	await _settle()
	is_true(_on() not in ["Close", "Back", "", "Voice chat"], "a question begins on %s" % _on())
	UiState.the.change({ &"asking": {} })
	await _settle()
	is_equal(_on(), "Voice chat", "and leads back to where they were")

func _comes_back() -> void:
	for page: StringName in [&"party", &"settings", &"camps"]:
		ui.show_page(&"list")
		await _settle()
		ui.show_page(page)
		await _settle()
		ui.show_page(&"list")
		await _settle()
		var at := root.gui_get_focus_owner() as UiButton
		is_equal(at.mark if at else &"", page, "back at what leads to it")

# Somebody was quicker than the page
func _stays() -> void:
	ui.menu.close()
	await _settle()
	ui.show_page(&"own-camp")
	await _settle()
	ui.menu.close()
	await _settle()
	game.answers.emit()
	await create_timer(LOOKS * 3).timeout
	is_equal([_on(), ui.menu.page], ["", &""], "nothing happens to a page that's gone")

# What it's called for those who can't see it
func _on() -> String:
	var one := root.gui_get_focus_owner()
	if not one: return ""
	return one.accessibility_name if one.accessibility_name else String(one.get(&"text")) if one.get(&"text") else String(one.name)

func _settle() -> void: for i in 4: await process_frame
