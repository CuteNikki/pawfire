extends "res://tests/checks.gd"
# What someone asks for in the chat that takes many lines is read from its beginning, and isn't left over the world once it's closed

# Says things as the session does
class Game extends UiExample:
	var key := 100
	func add_line(title: String, text: String, tone := "") -> void:
		key += 1
		UiState.the.change({ &"chat": UiState.the.chat + [say_line(key, "", title, text, tone)] })

var ui: GameUi
var game := Game.new()

func run() -> void:
	Ui.game = game
	game.fill("signed-in", "playing")
	for device: StringName in [&"keys", &"touch"]:
		for wide: Vector2i in [Vector2i(1280, 720), Vector2i(320, 568)]: await _at(device, wide)

func _at(device: StringName, wide: Vector2i) -> void:
	var where := "%s, %d" % [device, wide.x]
	root.min_size = Vector2i(200, 200)
	root.size = wide
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(device)
	UiState.the.change({ &"chat": range(10).map(func(i: int) -> Dictionary: return game.say_line(i, "Mochi", "", "Something that was said before").merged({ at = -ChatBox.STAYS }, true)) })
	await _settle()
	ui.chat.open()
	for command: String in ["help", "gamerules", "friend list"]:
		var before: int = UiState.the.chat.size()
		await _send("/" + command)
		var first: Dictionary = UiState.the.chat[before]
		var words: String = first.title if first.title else first.parts[0].text
		var label := _label(words)
		is_true(label != null and _panel().encloses(label.get_global_rect()), "%s: /%s is read from '%s' on" % [where, command, words])
	# One line that comes after it is seen, as ever
	await _send("/season")
	is_true(_panel().encloses(_label(UiState.the.chat[-1].parts[0].text).get_global_rect()), where + ": an answer after a list is in sight")
	# So is what comes of a mistake right after one, also for those who have scrolled through it
	for command: String in ["help", "gamerules", "friend list", "help"]:
		await _send("/" + command)
		if command == "gamerules":
			var scroll: UiScroll = ui.chat.find_children("*", "UiScroll", true, false)[0]
			scroll.scroll_vertical += 30
			await _settle()
		await _send("/tme")
		var told: Dictionary = UiState.the.chat[-1]
		is_true(_panel().encloses(_label(told.parts[0].text).get_global_rect()), "%s: what's wrong right after /%s is in sight" % [where, command])
	await _send("/help")
	ui.chat.close()
	UiState.the.change({ &"chat": UiState.the.chat + [game.say_line(999, "Mochi", "", "Hello you")] })
	await _settle()
	var there := ui.chat.find_children("*", "RichTextLabel", true, false).map(func(one: RichTextLabel) -> String: return one.get_parsed_text())
	is_equal(there.filter(func(words: String) -> bool: return not "/tme" in words and not SeasonWords.WORDS.values().any(func(season: Dictionary) -> bool: return season.now in words)), ["Hello you"], where + ": only what others say is over the world")
	ui.queue_free()
	await process_frame

func _send(line: String) -> void:
	ui.chat._type(line)
	ui.chat._submit()
	await _settle()

# Where lines are seen
func _panel() -> Rect2: return ui.chat.find_children("*", "UiScroll", true, false)[0].get_global_rect().grow(1)

# The last one that says that
func _label(words: String) -> Control:
	var found: Control = null
	for one: Control in ui.chat.find_children("*", "Control", true, false):
		if one is Label and one.text == words or one is RichTextLabel and words in one.get_parsed_text(): found = one
	return found

func _settle() -> void: for i in 8: await process_frame
