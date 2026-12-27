class_name KeyCap
# What to press for something, as it looks on the keyboard, on the controller, or with a finger

const CAP := "flex width-fit h-6 items-center rounded-md border border-input bg-muted px-2 font-bold text-foreground"
const NAMES := {
	&"xbox": { &"south": "A", &"east": "B", &"west": "X", &"north": "Y", &"l1": "LB", &"r1": "RB", &"l2": "LT", &"r2": "RT", &"view": "View", &"menu": "Menu" },
	&"playstation": { &"l1": "L1", &"r1": "R1", &"l2": "L2", &"r2": "R2", &"view": "Create", &"menu": "Options" },
	&"nintendo": { &"south": "B", &"east": "A", &"west": "Y", &"north": "X", &"l1": "L", &"r1": "R", &"l2": "ZL", &"r2": "ZR", &"view": "-", &"menu": "+" },
}
# PlayStation has shapes instead of letters
const SHAPES := { &"south": &"x", &"east": &"circle", &"west": &"square", &"north": &"triangle" }
# For what begins with a key: it fills that end, as far from every side, and as round. One for pills, one for small buttons.
const IN_PILL := "min-w-6 justify-center rounded-full"
const IN_BUTTON := "min-w-6 justify-center rounded-sm"
# Something small in the corner of a round button
const CORNER := "pointer-events-none absolute -right-1 -bottom-1.5 rounded-sm border border-input bg-muted px-1 text-xs leading-tight font-bold text-muted-foreground tabular-nums"

static func key(name: String, classes := "") -> Dictionary: return H.box(CAP + " " + classes, [name])

static func button(which: StringName, classes := "") -> Dictionary:
	if Pad.family == &"playstation" and which in SHAPES: return H.box(CAP + " " + classes, [H.icon(SHAPES[which], "size-3.5 stroke-3")])
	return key(NAMES[Pad.family].get(which, String(which).capitalize()), classes)

# The key for a button that can be clicked as well, unless there are none, or the player knows them all
static func shown(action: StringName) -> String:
	return Keys.name_for(action) if Ui.device == &"keys" and Settings.of(&"show_keys") else ""

# It next to what the button says
static func menu(action: StringName) -> Variant: return key(shown(action)) if shown(action) else null

# It in the corner of a round button
static func corner(action: StringName) -> Variant: return H.text(CORNER, shown(action)) if shown(action) else null

# What to press for something that can be tapped as well, with whatever the player uses
static func action(name: StringName, which: StringName, classes := "") -> Variant:
	if Ui.device == &"touch": return null
	return button(which, classes) if Ui.device == &"pad" else key(Keys.name_for(name), classes)
