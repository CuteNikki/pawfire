extends "res://tests/checks.gd"
# The pages and windows for looking after a camp or the whole game, with example data: what they read and when, and what they say
# before something happens

class Asked extends UiExample:
	var said: Array[String] = []
	func read_camp_history(camp: String, before: String) -> Dictionary:
		said.append("read history")
		return super(camp, before)
	func drop_camp_moderator(id: String, _name: String, camp: String) -> void:
		await Engine.get_main_loop().process_frame
		said.append("drop %s of %s" % [id, camp])
	func read_camp_moderators(camp: String) -> Variant:
		said.append("read camp moderators")
		return super(camp)
	func stop_helping(camp: String) -> bool:
		said.append("stop helping " + camp)
		return true

const Scene := preload("res://tests/scenes/ui.gd")
var there: UiRoot
var asked: Asked

func run() -> void:
	Ui.is_calm = true
	await read_what_is_shown()
	await tell_players_apart()
	await ask_before_removing()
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

func press(words: String, within: Node = there) -> void:
	var button: UiButton = Scene._find(within, words)
	is_true(button != null, "there is '%s'" % words)
	if button: button.pressed.emit()
	await settle()

# What asks once more
func window() -> Node: return there.find_children("*", "AskingDialog", true, false)[0]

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
	var said := window().find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)
	is_true("At Mochi's camp" in said and since[1] in said and since[0] not in said, "and says which of them: %s" % [said])
	is_equal(window().find_children("*", "LookPicture", true, false).map(func(one: LookPicture) -> Dictionary: return one.props.look), [UiExample.bun], "with a picture")
	UiState.the.change({ &"asking": {} })

# Someone can only be picked again while they are there
func ask_before_removing() -> void:
	await show([H.view(CampModerators, { &"camp": CampTeamCalls.OWN, &"name": "Quiet corner", &"is_here": false }), H.view(AskingDialog)])
	await press("Remove Clover as a camp moderator")
	is_equal(asked.said, ["read camp moderators"], "one click removes nobody")
	is_true(words().any(func(text: String) -> bool: return text.begins_with("Remove Clover as a camp moderator of Quiet corner?")), "it asks, about the right camp")
	await press("Cancel")
	await press("Remove Clover as a camp moderator")
	await press("Remove", window())
	await settle()
	is_equal(asked.said, ["read camp moderators", "read camp moderators", "drop c2 of Quiet corner", "read camp moderators"], "and only then it does, and reads the list again")
	# The others ask the same, from the list of players and the wheel
	await show([H.view(PlayerRow, { &"id": "p2", &"whisper": func(_id: String, _name: String) -> void: pass }), H.view(AskingDialog)])
	await press("More about Biscuit")
	await press("Remove as camp moderator")
	is_equal([UiState.the.asking.about, UiState.the.asking.id], ["drop-camp-moderator", "p2"], "on the list of players")
	UiState.the.change({ &"asking": {} })
	Wheels.pick_interaction("drop-camp-moderator", "p2", "Biscuit")
	is_equal(UiState.the.asking.about, "drop-camp-moderator", "and on the wheel")
	is_equal(asked.said, [], "without doing it")
	UiState.the.change({ &"asking": { about = "stop-helping", id = "BCDFGH", name = "Mochi's camp" } })
	await settle()
	is_true("Stop being a camp moderator of Mochi's camp? Only its owner can pick you again." in words(), "those who help are asked as well")
	await press("Stop", window())
	is_equal([asked.said, UiState.the.asking], [["stop helping BCDFGH"], {}], "before they stop")
