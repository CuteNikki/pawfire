class_name Pad
# The controller that is being used, if there is one: its buttons by where they are

const BUTTONS: Dictionary[int, StringName] = {
	JOY_BUTTON_A: &"south", JOY_BUTTON_B: &"east", JOY_BUTTON_X: &"west", JOY_BUTTON_Y: &"north", JOY_BUTTON_LEFT_SHOULDER: &"l1",
	JOY_BUTTON_RIGHT_SHOULDER: &"r1", JOY_BUTTON_BACK: &"view", JOY_BUTTON_START: &"menu", JOY_BUTTON_LEFT_STICK: &"l3",
	JOY_BUTTON_RIGHT_STICK: &"r3", JOY_BUTTON_DPAD_UP: &"up", JOY_BUTTON_DPAD_DOWN: &"down", JOY_BUTTON_DPAD_LEFT: &"left",
	JOY_BUTTON_DPAD_RIGHT: &"right",
}
# Sticks don't all reach the edge
const EDGE := 0.94
# How far a trigger has to be pulled to count
const PULLED := 0.35

# The stick that walks and goes through menus, and the one that looks around
static var walk := Vector2.ZERO
static var look := Vector2.ZERO
# Whose names the buttons go by: &"xbox", &"playstation" or &"nintendo"
static var family := &"xbox"
static var held: Dictionary[StringName, bool] = {}
# What it does right now: &"play", only &"look" at the cat next to a menu, or go through a &"menu"
static var mode := &"play"

static func family_of(name: String) -> StringName:
	var test := name.to_lower()
	for one: String in ["054c", "dualsense", "dualshock", "playstation", "ps4", "ps5"]:
		if one in test: return &"playstation"
	if test.begins_with("wireless controller"): return &"playstation"
	for one: String in ["057e", "nintendo", "switch", "joy-con"]:
		if one in test: return &"nintendo"
	return &"xbox"

# How far a stick is pushed, from nothing at all up to 1. Up to `rest` it counts as let go of.
static func stick(at: Vector2, rest: float) -> Vector2:
	var length := at.length()
	if length <= rest: return Vector2.ZERO
	return at / length * minf(1, (length - rest) / (EDGE - rest))
