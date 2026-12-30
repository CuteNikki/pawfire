class_name ControlsSettings
# How the player looks around, and what every key and button does

# What everything does that can't be changed: [what to press for it, which are words and `KeyCap`s, what it does]
static func _pad_controls() -> Array:
	var sticks := [&"right_stick", &"left_stick"] if Settings.of(&"swap_sticks") else [&"left_stick", &"right_stick"]
	return [
		[[sticks[0]], "Walk"], [[sticks[1]], "Look around"], [[&"r2"], "Run"], [[&"south"], "Jump"], [[&"east"], "Crouch, or down while flying"], [["Hold or press again", &"east"], "Crawl"],
		[[&"l1"], "Emotes"], [[&"north"], "Interact"], [[&"west"], "Use what is in front of you"], [[&"menu"], "Menu"], [["Push a little", sticks[0]], "Turn on the spot"],
		[["Press", sticks[0]], "Keep running"], [[&"up_down"], "Zoom"], [[&"east"], "Accept a hug, go back"], [[&"r1"], "Lantern or torch"], [[&"l2"], "Talk, while held"],
		[[&"left"], "Talk to your party"], [[&"right"], "Make or throw a snowball"], [[&"view"], "See who is here"],
	].map(func(one: Array) -> Array: return [one[0].map(func(part: Variant) -> Variant: return KeyCap.button(part) if part is StringName else part), one[1]])

# Which controller they have, or whose buttons they want to see
static func _button_icons() -> Dictionary:
	var sets := Prompts.CONTROLLERS.keys().map(func(one: StringName) -> Dictionary: return { id = one, name = Prompts.CONTROLLERS[one].name })
	return H.view(DeviceRow, {
		&"label": "Button icons", &"setting": &"button_icons", &"found": sets, &"about": "Pick yours if the game shows the wrong buttons.", &"is_off": false,
		&"usual": { id = &"auto", name = "Automatic (%s)" % Prompts.CONTROLLERS[Pad.recognized].name },
	})

static func _touch_controls() -> Array:
	var thumbs := ["Left thumb", "Right thumb"] if Settings.of(&"walk_side") == &"left" else ["Right thumb", "Left thumb"]
	return [
		[[thumbs[0]], "Walk"], [["Push all the way" if Settings.of(&"always_run") else "Push further"], "Run"], [[thumbs[1]], "Look around"], [["Two fingers"], "Zoom"],
		[["Push a little"], "Turn on the spot"], [["Tap a name"], "Interact"], [["Arrow down"], "Crouch"], [["Hold it or tap it again"], "Crawl"],
	]

static func list(controls: Array) -> Array:
	return controls.map(func(one: Array) -> Dictionary: return Rows.inset(H.of(KeysRow, { &"custom_minimum_size": Vector2(0, 32) }, [
		H.text(one[1], &"Bold", { &"size_flags_vertical": H.MIDDLE }), one[0].map(func(part: Variant) -> Dictionary: return H.label(part, &"Muted") if part is String else part),
	]), 10))

static func _vibration() -> Dictionary:
	var turn := func(on: bool) -> void:
		Settings.change({ &"vibration": on })
		# What it feels like, which is nothing once it's off
		Ui.game.buzz()
	return Rows.switch_row("Vibration", Settings.of(&"vibration"), turn, "When a fish bites, someone offers you food, or it's your turn in a game.")

static func rows() -> Array:
	var is_touch := Ui.device == &"touch"
	var has_pad := UiState.the.has_pad
	return [
		Rows.group("", [
			SettingsPage.slide("Sensitivity" if is_touch else "Mouse sensitivity", &"sensitivity", Settings.SPEED, "%"),
			SettingsPage.slide("Zoom speed", &"zoom_speed", Settings.SPEED, "%"),
			SettingsPage.slide("Field of view", &"field_of_view", Settings.FIELD_OF_VIEW, "°", "How much you see around you. More of it makes everything smaller."),
			SettingsPage.pick("Run", &"run", { &"hold": "Hold", &"toggle": "Press once" }, "Hold the key all the time, or press it once to start and again to stop.") if not is_touch or has_pad else null,
			SettingsPage.switch("Reverse up and down", &"reverse_look", "Moving up looks down, and moving down looks up."),
		]),
		Rows.group("Controller", [
			_button_icons(),
			SettingsPage.slide("Sensitivity", &"pad_sensitivity", Settings.SPEED, "%"),
			SettingsPage.slide("Dead zone", &"dead_zone", Settings.DEAD_ZONE, "%", "Ignores small movements of the sticks. More of it helps if you walk or turn without touching them."),
			SettingsPage.switch("Swap sticks", &"swap_sticks", "Walk with the right one, and look around with the left one."),
			_vibration(),
			list(_pad_controls()),
		]) if has_pad else null,
		Rows.group("Stick and buttons", [
			SettingsPage.pick("Walk with", &"walk_side", { &"left": "Left thumb", &"right": "Right thumb" }, "The other thumb looks around and jumps."),
			SettingsPage.pick("Stick position", &"stick_place", { &"thumb": "At my thumb", &"corner": "In the corner" }, "It shows up where your thumb lands, or always stays in its corner."),
			SettingsPage.pick("Button size", &"touch_size", { &"small": "Small", &"usual": "Normal", &"large": "Large" }, "Also for the stick."),
			SettingsPage.slide("Button visibility", &"touch_visibility", Settings.VISIBILITY, "%", "Lower lets you see more of the game through them."),
			SettingsPage.switch("Always run", &"always_run", "You run as soon as the stick is pushed all the way. Push it less to walk."),
			_vibration() if Ui.game.can_vibrate() else null,
			list(_touch_controls()),
		]) if is_touch else null,
		# At the end, as it goes when they pick up something else
		H.view(KeySettings) if Ui.device == &"keys" else null,
		ResetRow.of_page(&"controls", "Controls"),
	]
