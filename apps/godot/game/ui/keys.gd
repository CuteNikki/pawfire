class_name Keys
# What there's a key for, and which one until the player picks another. They go by their place on the keyboard.

const USUAL: Dictionary[StringName, Key] = {
	&"forward": KEY_W,
	&"left": KEY_A,
	&"back": KEY_S,
	&"right": KEY_D,
	&"run": KEY_SHIFT,
	&"jump": KEY_SPACE,
	&"emotes": KEY_Q,
	&"interact": KEY_E,
	&"offer": KEY_F,
	&"accept": KEY_R,
	&"light": KEY_T,
	&"snowball": KEY_X,
	&"chat": KEY_ENTER,
	&"talk": KEY_V,
	&"party": KEY_B,
	&"players": KEY_TAB,
	&"map": KEY_M,
	&"photo": KEY_P,
	&"fly": KEY_G,
	&"sink": KEY_C,
	&"hide": KEY_H,
}

# The keys that the game may use, next to letters and those of the number pad: not those that always do the same
const FREE: Array[Key] = [
	KEY_SHIFT, KEY_SPACE, KEY_TAB, KEY_ENTER, KEY_BACKSPACE, KEY_INSERT, KEY_DELETE, KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN,
	KEY_QUOTELEFT, KEY_MINUS, KEY_EQUAL, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BACKSLASH, KEY_COMMA,
	KEY_PERIOD, KEY_SLASH, KEY_LESS, KEY_YEN, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_KP_MULTIPLY, KEY_KP_DIVIDE, KEY_KP_PERIOD, KEY_KP_ENTER,
]

const NAMES: Dictionary[Key, String] = {
	KEY_SHIFT: "Shift",
	KEY_SPACE: "Space",
	KEY_TAB: "Tab",
	KEY_ENTER: "Enter",
	KEY_BACKSPACE: "Backspace",
	KEY_INSERT: "Insert",
	KEY_DELETE: "Delete",
	KEY_HOME: "Home",
	KEY_END: "End",
	KEY_PAGEUP: "Page up",
	KEY_PAGEDOWN: "Page down",
	KEY_QUOTELEFT: "`",
	KEY_MINUS: "-",
	KEY_EQUAL: "=",
	KEY_BRACKETLEFT: "[",
	KEY_BRACKETRIGHT: "]",
	KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'",
	KEY_BACKSLASH: "\\",
	KEY_COMMA: ",",
	KEY_PERIOD: ".",
	KEY_SLASH: "/",
	KEY_LESS: "<",
	KEY_YEN: "¥",
	KEY_KP_ADD: "Num +",
	KEY_KP_SUBTRACT: "Num -",
	KEY_KP_MULTIPLY: "Num *",
	KEY_KP_DIVIDE: "Num /",
	KEY_KP_PERIOD: "Num .",
	KEY_KP_ENTER: "Num Enter",
	KEY_ESCAPE: "Escape",
}
# As it's on most keyboards, where the whole name is long
const SHORT: Dictionary[Key, String] = { KEY_ESCAPE: "Esc", KEY_INSERT: "Ins", KEY_DELETE: "Del", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn" }
# What's drawn on them on most keyboards: see `Prompts.SIGNS`
const SIGNS: Dictionary[Key, StringName] = { KEY_SHIFT: &"arrow-big-up", KEY_SPACE: &"space", KEY_TAB: &"arrow-right-to-line", KEY_ENTER: &"corner-down-left", KEY_BACKSPACE: &"delete" }

static func is_letter(code: int) -> bool: return code >= KEY_A and code <= KEY_Z
static func is_pad_number(code: int) -> bool: return code >= KEY_KP_0 and code <= KEY_KP_9
static func is_free(code: int) -> bool: return is_letter(code) or is_pad_number(code) or code in FREE

# Which key it is, by its place. Both Shift keys are the same one.
static func code_of(event: InputEventKey) -> Key:
	return (event.physical_keycode if event.physical_keycode else event.keycode) as Key

# The keys after picking one. Whatever had it before gets the old one, so there's always one for everything.
static func pick(keys: Dictionary, action: StringName, code: int) -> Dictionary:
	var next := keys.duplicate()
	for other: StringName in keys:
		if keys[other] == code: next[other] = keys[action]
	next[action] = code
	return next

# Makes keys of whatever was saved, each of them for one thing only
static func read(saved: Variant) -> Dictionary:
	var keys: Dictionary = USUAL.duplicate()
	if not saved is Dictionary: return keys
	for action: StringName in USUAL:
		var code: Variant = saved.get(String(action))
		if (code is int or code is float) and is_free(int(code)): keys = pick(keys, action, int(code))
	return keys

# What is written on a key, on the player's own keyboard as far as that's known
static func name_of(code: int) -> String:
	if is_pad_number(code): return "Num %d" % (code - KEY_KP_0)
	if is_letter(code) or code in [KEY_QUOTELEFT, KEY_MINUS, KEY_EQUAL, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BACKSLASH, KEY_COMMA, KEY_PERIOD, KEY_SLASH]:
		if code in _written: return _written[code]
		var is_known := not OS.has_feature("web") and DisplayServer.get_name() != "headless"
		var label := DisplayServer.keyboard_get_label_from_physical(code as Key) if is_known else code as Key
		var letter := OS.get_keycode_string(label) if label else ""
		if letter.length() == 1: return letter.to_upper()
	return NAMES.get(code, OS.get_keycode_string(code as Key))

static func short_of(code: int) -> String: return SHORT.get(code, name_of(code))

static func of(action: StringName) -> int: return Settings.of(&"keys")[action]
static func name_for(action: StringName) -> String: return name_of(of(action))

# What's on the keys as far as the player's typing has told, for browsers, which don't always say
static var _written := OldSettings.written()

static func learn(event: InputEventKey) -> void:
	if event.shift_pressed or event.ctrl_pressed or event.meta_pressed or event.alt_pressed or event.echo or not event.unicode: return
	var code := code_of(event)
	var letter := char(event.unicode)
	# An ß would become two letters
	letter = letter.to_upper() if letter.to_upper().length() == 1 else letter
	if letter.strip_edges() == "" or not is_free(code) or is_pad_number(code) or code in [KEY_SPACE, KEY_ENTER, KEY_TAB]: return
	if _written.get(code) == letter: return
	_written[code] = letter
	Settings.the.changed.emit(&"keys")
