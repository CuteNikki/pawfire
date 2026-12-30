class_name KeyCap
# What to press for something: a key as it is on the player's keyboard, or a button as it is on their controller. All of them are filled
# with the color of the words next to them, and as high as each other.

const HEIGHT := 24
# Whether keys that have a sign say what they are called as well, where there's room for it
const HAS_WORDS := true
const SIGN := 14.0
# What they are filled with, and what's behind them, which is the color of what's written on a key. The names go after those of the theme.
const COLORS: Dictionary[StringName, Array] = { &"": [&"foreground", &"card"], &"Calm": [&"muted-foreground", &"card"], &"On": [&"primary-foreground", &"primary"], &"Danger": [&"white", &"destructive-fill"] }

# A key by its code, or what's written on it. `on` is one of `COLORS`, for what it's on. A small one has only its sign, if there is one.
static func key(what: Variant, on := &"", is_small := false) -> Dictionary:
	var code: int = what if what is int else 0
	var sign: StringName = Keys.SIGNS.get(code, &"")
	var words: String = Keys.short_of(code) if code else what
	return H.panel(StringName("KeyCap" + on), H.of(CenterContainer, {}, H.row([
		H.of(PromptIcon, { &"controller": &"sign", &"which": sign, &"side": SIGN, &"ink": COLORS[on][1] }) if sign else null,
		H.label(words, StringName("KeyName" + on)) if not sign or HAS_WORDS and not is_small else null,
	], 4)), {
		&"custom_minimum_size": Vector2(HEIGHT, HEIGHT), &"size_flags_vertical": H.MIDDLE, &"size_flags_horizontal": H.MIDDLE,
		&"accessibility_name": Keys.name_of(code) if code else words,
	})

# One of `Prompts.OTHERS`, such as the mouse
static func icon(which: StringName, on := &"") -> Dictionary: return H.of(PromptIcon, { &"which": which, &"side": float(HEIGHT), &"ink": COLORS[on][0] })

# A button of the controller that the player has, by where it is
static func button(which: StringName, on := &"") -> Dictionary:
	return H.of(PromptIcon, { &"controller": Pad.family, &"which": which, &"side": float(HEIGHT), &"ink": COLORS[on][0] })

# The key for a button that can be clicked as well, unless there are none, or the player knows them all: 0 then
static func shown(action: StringName) -> int: return Keys.of(action) if Ui.device == &"keys" and Settings.of(&"show_keys") else 0

# It in a row of the menu, where it's not what someone looks for first
static func menu(action: StringName) -> Variant: return key(shown(action), &"Calm", true) if shown(action) else null

# What to press for something that can be tapped as well, with whatever the player uses. With `shows_finger` there's one for those who
# tap: out in the world a pill looks like a name otherwise.
static func action(name: StringName, which: StringName, on := &"", shows_finger := false) -> Variant:
	if Ui.device == &"touch": return touch(on) if shows_finger else null
	return button(which, on) if Ui.device == &"pad" else key(Keys.of(name), on, Ui.is_tiny())

static func touch(on := &"") -> Dictionary: return icon(&"tap", on)
