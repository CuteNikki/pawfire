class_name OldSettings
# The settings that players of the first Pawfire have in their browser, for the ones they play with here to begin as those were.
# They mean the same, only their names are written as in JavaScript, and keys are called what browsers call them.

const SAVED := "campfire:settings"
const LEARNED := "campfire:threw-snowball"
# Said that the player picked the graphics, from before that was one of the settings
const CHOSE := "campfire:graphics-chosen"
# What's written on the player's keys, by what browsers call them
const LAYOUT := "campfire:layout"
const KEYS: Dictionary[String, Key] = {
	"ShiftLeft": KEY_SHIFT, "Space": KEY_SPACE, "Tab": KEY_TAB, "Enter": KEY_ENTER, "Backspace": KEY_BACKSPACE, "Insert": KEY_INSERT,
	"Delete": KEY_DELETE, "Home": KEY_HOME, "End": KEY_END, "PageUp": KEY_PAGEUP, "PageDown": KEY_PAGEDOWN, "Backquote": KEY_QUOTELEFT,
	"Minus": KEY_MINUS, "Equal": KEY_EQUAL, "BracketLeft": KEY_BRACKETLEFT, "BracketRight": KEY_BRACKETRIGHT,
	"Semicolon": KEY_SEMICOLON, "Quote": KEY_APOSTROPHE, "Backslash": KEY_BACKSLASH, "Comma": KEY_COMMA, "Period": KEY_PERIOD,
	"Slash": KEY_SLASH, "IntlBackslash": KEY_LESS, "IntlRo": KEY_BACKSLASH, "IntlYen": KEY_YEN, "NumpadAdd": KEY_KP_ADD,
	"NumpadSubtract": KEY_KP_SUBTRACT, "NumpadMultiply": KEY_KP_MULTIPLY, "NumpadDivide": KEY_KP_DIVIDE,
	"NumpadDecimal": KEY_KP_PERIOD, "NumpadEnter": KEY_KP_ENTER,
}

# Null if nothing is saved under that, as for everyone outside of a browser
static func _in_browser(key: String) -> Variant:
	return JavaScriptBridge.get_interface("localStorage").getItem(key) if OS.has_feature("web") else null

# Null if there are none. `item` says what's saved under a key, which tests answer themselves.
static func find(item := _in_browser) -> Variant:
	var saved: Variant = _parse(item.call(SAVED))
	if saved is Dictionary and not saved.has("autoQuality") and item.call(CHOSE) is String: saved["autoQuality"] = false
	return translate(saved)

# Without a word about what can't be read
static func _parse(text: Variant) -> Variant:
	var json := JSON.new()
	return json.data if text is String and json.parse(text) == OK else null

# What the first Pawfire knew of the player's keyboard, for theirs to have the right names from the start
static func written(item := _in_browser) -> Dictionary[int, String]:
	var keys: Dictionary[int, String] = {}
	var saved: Variant = _parse(item.call(LAYOUT))
	if saved is Dictionary: for code: String in saved:
		if key_of(code) and saved[code] is String and saved[code].length() == 1: keys[key_of(code)] = saved[code]
	return keys

# What `Settings.read` can read. It looks at all of it, so nothing has to be right here.
static func translate(saved: Variant) -> Variant:
	if not saved is Dictionary: return null
	var all := {}
	for name: String in saved: all[name.to_snake_case()] = saved[name]
	# How much there was to draw went along with how well the first Pawfire ran, which says nothing about this one
	if all.get("auto_quality", true): for name in Settings.GRAPHICS: all.erase(String(name))
	var keys := {}
	if saved.get("keys") is Dictionary: for action: String in saved["keys"]: keys[action] = key_of(str(saved["keys"][action]))
	all["keys"] = keys
	# There were only the frames before, and one speed for looking around
	if saved.get("showFps") is bool and saved["showFps"] and not saved.has("performance"): all["performance"] = "fps"
	if saved.has("sensitivity") and not saved.has("padSensitivity"): all["pad_sensitivity"] = saved["sensitivity"]
	return all

# 0 for none that the game may use
static func key_of(code: String) -> int:
	if code.length() == 4 and code.begins_with("Key"): return KEY_A + code.unicode_at(3) - "A".unicode_at(0)
	if code.length() == 7 and code.begins_with("Numpad"): return KEY_KP_0 + code.unicode_at(6) - "0".unicode_at(0)
	return KEYS.get(code, 0)

# Whether they have thrown a snowball there, and need nobody to say how
static func has_thrown(item := _in_browser) -> bool: return item.call(LEARNED) is String
