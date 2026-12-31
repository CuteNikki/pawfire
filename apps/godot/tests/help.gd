extends "res://tests/checks.gd"
# /help: groups of commands where the suggestions are, one list leading to the next. Nothing of it is written into the chat or sent, and
# only what someone can use where they are is in there.

const WAIT := 4

var game := UiExample.new()
var ui: GameUi
var chat: ChatBox

func run() -> void:
	Ui.game = game
	game.fill("signed-in", "playing")
	root.size = Vector2i(1280, 720)
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	await _settle()
	chat = ui.chat
	await _with_keys()
	await _with_a_mouse()
	await _by_words()
	await _where_they_are()
	await _every_command()
	await _while_someone_is_picked()
	ui.queue_free()
	await process_frame

# What everyone would read is still there to look up, and says itself that it can't be sent now
func _while_someone_is_picked() -> void:
	UiState.the.change({ &"phase": &"playing" })
	for is_party: bool in [false, true]:
		await _types("/help fun")
		var all := _titles()
		is_true("/flip" in all and "/me" in all, "they are in there")
		ChatTalk.pick({} if is_party else { id = "p2", name = "Biscuit" }, is_party)
		await _types("")
		await _types("/help fun")
		is_equal(_titles(), all, "and stay there")
		await _types("/help flip")
		is_equal(_titles(), ["/flip"], "also by their names")
		await _press(KEY_ENTER)
		is_equal([chat._text.strip_edges(), chat._suggested(), chat._hint().get("about")], ["/flip", [], Commands.EVERYONE_READS], "where it says why not")
		await _types("")
		ChatTalk.write_to_everyone()

func _settle() -> void: for i in WAIT: await process_frame

func _types(text: String) -> void:
	if not chat.is_open: chat.open()
	await _settle()
	chat._field.text = text
	chat._field.caret_column = text.length()
	chat._field.text_changed.emit(text)
	await _settle()

func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		root.push_input(event)
	await _settle()

func _titles() -> Array: return chat._suggested().map(func(one: Dictionary) -> String: return one.title)
func _picked() -> String:
	var found := chat._suggested()
	return found[chat._highlighted(found)].title if found else ""

func _goes_down_to(title: String) -> void:
	for i in _titles().size(): if _picked() != title: await _press(KEY_DOWN)

# Into a group, on to a command with parts, and back out of all of them
func _with_keys() -> void:
	var before := UiState.the.chat.size()
	await _types("/hel")
	is_equal(_titles(), ["/help"], "the command itself")
	await _press(KEY_ENTER)
	is_equal(chat._text, "/help ", "leads to what there is")
	var groups := _titles()
	is_equal(groups, Commands.groups().map(func(group: Dictionary) -> String: return group.name), "all groups")
	is_equal(_picked(), "People", "the first one")
	await _types("/help")
	is_equal(_titles(), groups, "the same without a space")
	await _press(KEY_ENTER)
	is_equal([chat._text, _titles()], ["/help ", groups], "sent at once, all of them stay in sight")
	await _press(KEY_ENTER)
	is_equal([chat._text, _titles().slice(0, 2), chat._heading().title], ["/help people", ["/whisper", "/reply"], "People"], "into a group")
	await _goes_down_to("/party")
	await _press(KEY_ENTER)
	is_equal([chat._text, chat._heading().title, chat._heading().also, "invite" in _titles()], ["/help party", "/party", "also /p", true], "on to what a command has")
	await _press(KEY_ESCAPE)
	is_equal([chat._text, chat._heading().title], ["/help people", "People"], "back to its group")
	await _press(KEY_ESCAPE)
	is_equal([chat._text, _titles()], ["/help", groups], "back to all groups")
	await _press(KEY_ESCAPE)
	is_equal([chat._text, chat.is_open, chat._suggested()], ["", true, []], "back to the messages")
	await _press(KEY_ESCAPE)
	is_equal(chat.is_open, false, "and out of the chat")
	await _types("/help party")
	await _goes_down_to("invite")
	await _press(KEY_TAB)
	is_equal(chat._text, "/party invite @", "what is picked is written, and there's still someone to name")
	is_equal([UiState.the.chat.size(), chat._sent._lines.any(func(line: Dictionary) -> bool: return "/help" in line.text)], [before, false], "nothing of it is in the chat, or among what was sent")

func _click(control: Control) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = is_down
		# Like a real one, which the window hears of first
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _settle()

# The button around some words
func _button(words: String) -> Button:
	for one: Button in chat.find_children("*", "Button", true, false):
		if one.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == words): return one
	return null

func _with_a_mouse() -> void:
	await _types("/help")
	await _click(_button("Your camp"))
	is_equal(chat._text, "/help your camp", "a click leads on")
	await _click(_button("Your camp"))
	is_equal(chat._text, "/help", "and one on the title back")
	await _click(_button("Getting around"))
	await _click(_button("/map"))
	is_equal([chat._text, chat.is_open], ["/map ", true], "it's written, and not done")

# By what they do, not only by what they're called
func _by_words() -> void:
	await _types("/help snow")
	is_true("/weather" in _titles() and "/snowball" in _titles(), "whatever has to do with snow: %s" % [_titles()])
	is_equal(_titles()[0], "/snowball", "what's called like that first")
	is_true(not "/help" in _titles(), "without /help itself")
	is_equal(chat._heading().title, "About \"snow\"", "what for")
	await _types("/help /w")
	is_equal(_titles()[0], "/whisper", "with a slash, and by another name")
	await _types("/help fu")
	is_equal(_titles()[0], "Fun", "a group that begins like that")
	await _types("/help  PEOPLE ")
	is_equal(chat._heading().title, "People", "however it's typed")
	await _types("/help xyzzy")
	is_equal([chat._suggested(), chat._hint().get("about")], [[], HelpOption.NOTHING], "nothing")
	await _press(KEY_ENTER)
	is_equal([chat._text, chat._hint().get("about")], ["/help xyzzy", HelpOption.NOTHING], "which stays")
	await _press(KEY_ESCAPE)
	is_equal(chat._text, "/help", "and is left as any other")
	# As it's called elsewhere
	for typed: String in ["/?", "/commands"]:
		await _types(typed)
		is_equal([_titles()[0], chat._highlighted(chat._suggested())], ["People", 0], typed)
		await _press(KEY_ENTER)
		is_equal([chat._text, _titles()[0]], [typed + " ", "People"], typed + " and Enter")
		await _press(KEY_ENTER)
		is_equal(chat._text, "/help people", typed + " leads on")

func _where_they_are() -> void:
	var names := func(who: Dictionary) -> Array: return HelpOption._groups(who).map(func(group: Dictionary) -> String: return group.name)
	var menu := Circle.NOBODY.merged({ inMenu = true }, true)
	var staff := Circle.NOBODY.merged({ staff = "moderator" }, true)
	is_equal(["Game moderators" in names.call(Circle.NOBODY), "Game moderators" in names.call(staff)], [false, true], "what's for the staff is only there for them")
	for group: Dictionary in HelpOption._groups(menu): for command: Command in group.commands: is_true(command.in_menu, "%s works in the menu" % command.path)
	UiState.the.change({ &"phase": &"menu", &"players": {} })
	await _types("/help")
	is_true(chat._suggested().size() > 0 and not "Your camp" in _titles(), "there's help in the menu: %s" % [_titles()])
	game.fill("signed-in", "playing")
	await _settle()

# Whatever is in there can be found, and leads to a line that begins with it
func _every_command() -> void:
	for who: Dictionary in [Circle.NOBODY, Circle.NOBODY.merged({ inMenu = true }, true), Circle.NOBODY.merged({ staff = "developer", role = "leader" }, true)]:
		var there: Array[String] = []
		for group in Commands.suggest("/help", who):
			for one in Commands.suggest(group.line, who):
				there.append(one.title)
				var command := Commands.in_line(one.title, who)
				is_equal([one.leads_on, one.about], [not command.subs.is_empty(), command.about], one.title)
				if not one.leads_on: is_equal([one.line.begins_with(one.title), one.runs], [true, false], one.title + " is written")
				else: for part in Commands.suggest(one.line, who):
					var asked := Commands.in_line(part.line, who)
					is_true((asked == command and part.line.begins_with(command.path) or asked in command.subs) and not part.runs, "'%s' is one of its parts" % part.line)
		is_equal(there, Commands.usable(who).map(func(command: Command) -> String: return command.path).filter(func(title: String) -> bool: return title != "/help"), "all of them, and nothing else")
