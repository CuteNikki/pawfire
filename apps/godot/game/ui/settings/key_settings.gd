class_name KeySettings
extends UiView
# The key for everything, to change with a click and a press of another one

const NAMES := {
	&"forward": "Walk forward", &"left": "Walk left", &"back": "Walk back", &"right": "Walk right", &"run": "Run", &"jump": "Jump", &"emotes": "Emotes",
	&"interact": "Interact", &"offer": "Use what is in front of you", &"accept": "Accept a hug or food", &"light": "Lantern or torch",
	&"snowball": "Make or throw a snowball", &"chat": "Chat", &"talk": "Talk to those nearby", &"party": "Talk to your party", &"players": "See who is here",
	&"map": "Map", &"photo": "Hide everything for a screenshot", &"fly": "Fly", &"sink": "Crouch, or down while flying", &"hide": "Be invisible",
}
# Only those who look after the game can do these
const FOR_STAFF := [&"fly", &"hide"]
const HOW := "Pick one to change it. The arrow keys always walk, too."

var _picking := &""
var _news := HOW

func mounted() -> void:
	watch(&"players", &"account_role")
	watch_screen()
	watch_settings(&"keys", &"show_keys")

func put_away() -> void: _pick(&"", HOW)

func _shown() -> Array: return NAMES.keys().filter(func(action: StringName) -> bool: return UiState.the.my_role() != "" or not action in FOR_STAFF)

func _pick(action: StringName, news: String) -> void:
	_picking = action
	_news = news
	rerender()

# Before anything else hears about it, such as the menu, which Escape closes
func _input(event: InputEvent) -> void:
	if not _picking: return
	if event is InputEventMouseButton and event.pressed:
		_pick(&"", HOW)
		if event.button_index == MOUSE_BUTTON_RIGHT: get_viewport().set_input_as_handled()
	if not event is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	var code := Keys.code_of(event)
	if code == KEY_ESCAPE:
		_pick(&"", HOW)
		return
	# The slash starts a command in the chat, on whichever key it is
	if not Keys.is_free(code) or event.unicode == 0x2f:
		_pick(_picking, "That one can't be used here. Press another one, or Esc to leave it as it was.")
		return
	var keys: Dictionary = Settings.of(&"keys")
	var news := HOW
	for other: StringName in _shown(): if other != _picking and keys[other] == code: news = "%s was for \"%s\", which is on %s now." % [Keys.name_of(code), NAMES[other], Keys.name_of(keys[_picking])]
	Settings.change({ &"keys": Keys.pick(keys, _picking, code) })
	_pick(&"", news)

# What always does the same: see `ControlsSettings`
static func _others() -> Array:
	var to := func(last: String) -> Array: return [KeyCap.key("1"), "to", KeyCap.key(last)]
	return [
		[[KeyCap.icon(&"mouse")], "Look around"], [[KeyCap.icon(&"mouse_wheel")], "Zoom"], [["Press", KeyCap.icon(&"mouse_middle")], "Show your cursor"],
		[["Tap"] + [&"forward", &"left", &"back", &"right"].map(func(way: StringName) -> Dictionary: return KeyCap.key(Keys.of(way), &"", true)), "Turn on the spot"],
		[["Hold or press again", KeyCap.key(Keys.of(&"sink"), &"", true)], "Crawl"], [to.call("6"), "Quick emotes"], [to.call("9"), "Pick from an open wheel"], [[KeyCap.icon(&"mouse_right")], "Go back"],
		[[KeyCap.key("/")], "Write a command"], [[KeyCap.key(KEY_TAB)], "Fill in a name or command in the chat"], [[KeyCap.key(KEY_BACKSPACE)], "Write to everyone again"],
		[[KeyCap.icon(&"arrows"), KeyCap.key("+"), KeyCap.key("-")], "Move and zoom the map"], [[KeyCap.key(KEY_ESCAPE)], "Menu, or go back"],
	] + ([[Array(WindowMode.key_name().split(" + ")).map(KeyCap.key), "Fullscreen on and off"]] if WindowMode.can_change() else [])

func render() -> Variant:
	var keys: Dictionary = Settings.of(&"keys")
	var rows := _shown().map(func(action: StringName) -> Dictionary:
		var words := "Press a key" if _picking == action else Keys.name_of(keys[action])
		return Rows.row(NAMES[action], H.button(words, &"Primary" if _picking == action else &"Outline", _pick.bind(action, "Press the key for \"%s\", or Esc to leave it as it was." % NAMES[action]), { &"least": Vector2(104, 32), &"accessibility_name": "%s: %s" % [NAMES[action], words] })))
	var reset := func() -> void:
		Settings.change({ &"keys": Keys.USUAL.duplicate() })
		_pick(&"", HOW)
	return Rows.group("Keys", [
		SettingsPage.switch("Show keys on buttons", &"show_keys", "Small reminders of which key does the same as a button."),
		rows,
		ControlsSettings.list(_others()),
	], {
		# Room for as many lines as it takes, so nothing moves when it says something else
		&"about": H.text(_news, &"Muted", { &"custom_minimum_size": Vector2(0, 20 if Rows.is_wide() else 40), &"vertical_alignment": VERTICAL_ALIGNMENT_TOP }),
		&"button": SettingsPage.small_button(&"rotate-ccw", "Reset", reset, { &"is_off": Keys.USUAL.keys().all(func(action: StringName) -> bool: return keys[action] == Keys.USUAL[action]) }),
	})
