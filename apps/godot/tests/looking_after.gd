extends "res://tests/checks.gd"
# The pages and windows for looking after a camp or the whole game, with example data: what they read and when, and what they say
# before something happens

class Asked extends UiExample:
	var said: Array[String] = []
	func read_camp_history(camp: String, before: String) -> Dictionary:
		said.append("read history")
		return super(camp, before)

const Scene := preload("res://tests/scenes/ui.gd")
var there: UiRoot
var asked: Asked

func run() -> void:
	Ui.is_calm = true
	await read_what_is_shown()
	await tell_players_apart()
	there.free()
	Ui.game = UiGame.new()

# Shows something, as if it were a page of the menu
func show(what: Variant) -> void:
	if there: there.free()
	there = UiRoot.new()
	root.add_child(there)
	asked = Asked.new()
	Ui.game = asked
	asked.fill("signed-in", "playing")
	H.fill(there, what)
	await settle()

func settle() -> void: for i in 4: await process_frame

func press(words: String) -> void:
	var button: UiButton = Scene._find(there, words)
	is_true(button != null, "there is '%s'" % words)
	if button: button.pressed.emit()
	await settle()

# Everything that is written there
func words() -> Array: return there.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)

func read_what_is_shown() -> void:
	for page: Dictionary in [H.view(CampPage), H.view(OwnCamp, { &"join": func(_to: Dictionary) -> void: pass })]:
		await show(page)
		is_equal(asked.said, [], "nobody reads a history that isn't shown")
		await press("History")
		is_equal(asked.said, ["read history"], "and it's read right when it is")
		await press("Camp")
		is_equal(there.find_children("*", "UiEvery", true, false).size(), 0, "and not anymore after that")
		await press("History")
		is_equal(asked.said.size(), 2, "but again when it's shown again")

func tell_players_apart() -> void:
	await show([H.view(ModerationPage, { &"go": func() -> void: pass }), H.view(AskingDialog)])
	await press("Tools")
	await press("Add a game moderator")
	var apart: Array = asked.read_moderation().playing.filter(func(one: Dictionary) -> bool: return one.name.to_lower() == "biscuit")
	var since := apart.map(func(one: Dictionary) -> String: return ModerationCalls.describe_since(one.since))
	is_equal(words().filter(func(text: String) -> bool: return text.begins_with("Account since")).size(), 2, "since when they have an account is there for the two with one name")
	await press("Make biscuit a game moderator")
	is_equal(UiState.the.asking.id, "p8", "asks about the one who was chosen")
	var window: Node = there.find_children("*", "AskingDialog", true, false)[0]
	var said := window.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)
	is_true("At Mochi's camp" in said and since[1] in said and since[0] not in said, "and says which of them: %s" % [said])
	is_equal(window.find_children("*", "LookPicture", true, false).map(func(one: LookPicture) -> Dictionary: return one.props.look), [UiExample.bun], "with a picture")
	UiState.the.change({ &"asking": {} })
