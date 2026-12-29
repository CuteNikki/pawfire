class_name KeyCap
# What to press for something, as it looks on the keyboard or on the controller

const NAMES := {
	&"xbox": { &"south": "A", &"east": "B", &"west": "X", &"north": "Y", &"l1": "LB", &"r1": "RB", &"l2": "LT", &"r2": "RT", &"view": "View", &"menu": "Menu" },
	&"playstation": { &"l1": "L1", &"r1": "R1", &"l2": "L2", &"r2": "R2", &"view": "Create", &"menu": "Options" },
	&"nintendo": { &"south": "B", &"east": "A", &"west": "Y", &"north": "X", &"l1": "L", &"r1": "R", &"l2": "ZL", &"r2": "ZR", &"view": "-", &"menu": "+" },
}
# PlayStation has shapes instead of letters
const SHAPES := { &"south": &"x", &"east": &"circle", &"west": &"square", &"north": &"triangle" }
const HEIGHT := 24

static func _cap(inner: Dictionary, kind := &"KeyCap") -> Dictionary:
	return H.panel(kind, H.of(CenterContainer, {}, inner), { &"custom_minimum_size": Vector2(HEIGHT, HEIGHT), &"size_flags_vertical": H.MIDDLE, &"size_flags_horizontal": H.MIDDLE })

static func key(name: String, kind := &"KeyCap") -> Dictionary: return _cap(H.label(name, &"Bold"), kind)

static func button(which: StringName, kind := &"KeyCap") -> Dictionary:
	if Pad.family == &"playstation" and which in SHAPES: return _cap(H.icon(SHAPES[which], 14), kind)
	return key(NAMES[Pad.family].get(which, String(which).capitalize()), kind)

# The key for a button that can be clicked as well, unless there are none, or the player knows them all
static func shown(action: StringName) -> String:
	return Keys.name_for(action) if Ui.device == &"keys" and Settings.of(&"show_keys") else ""

# It next to what the button says
static func menu(action: StringName) -> Variant: return key(shown(action)) if shown(action) else null

# What to press for something that can be tapped as well, with whatever the player uses. At the end of a pill it's a &"KeyCapRound",
# and a finger for those who tap: out in the world a pill looks like a name otherwise.
static func action(name: StringName, which: StringName, kind := &"KeyCap") -> Variant:
	if Ui.device == &"touch": return touch() if kind == &"KeyCapRound" else null
	return button(which, kind) if Ui.device == &"pad" else key(Keys.name_for(name), kind)

static func touch() -> Dictionary: return _cap(H.icon(&"pointer", 14), &"KeyCapRound")
