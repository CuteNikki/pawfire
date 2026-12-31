class_name Pad
# The controller that is being used, if there is one: its buttons by where they are

const BUTTONS: Dictionary[int, StringName] = {
	JOY_BUTTON_A: &"south", JOY_BUTTON_B: &"east", JOY_BUTTON_X: &"west", JOY_BUTTON_Y: &"north", JOY_BUTTON_LEFT_SHOULDER: &"l1",
	JOY_BUTTON_RIGHT_SHOULDER: &"r1", JOY_BUTTON_BACK: &"view", JOY_BUTTON_START: &"menu", JOY_BUTTON_LEFT_STICK: &"l3",
	JOY_BUTTON_RIGHT_STICK: &"r3", JOY_BUTTON_DPAD_UP: &"up", JOY_BUTTON_DPAD_DOWN: &"down", JOY_BUTTON_DPAD_LEFT: &"left",
	JOY_BUTTON_DPAD_RIGHT: &"right",
}
const WAYS: Dictionary[StringName, Vector2] = { &"up": Vector2.UP, &"down": Vector2.DOWN, &"left": Vector2.LEFT, &"right": Vector2.RIGHT }
# Sticks don't all reach the edge
const EDGE := 0.94
# How far a trigger has to be pulled to count
const PULLED := 0.35

# The stick that walks and goes through menus, and the one that looks around
static var walk := Vector2.ZERO
static var look := Vector2.ZERO
# The controller that was used last, and which of `Prompts.CONTROLLERS` it is as far as the game knows
static var which := -1
static var recognized := FIRST
# Whose buttons are shown: the one that the player picked, or that one
static var family := FIRST
# What's known for sure about some controllers, such as from Steam, and what was found out about the others
static var _told: Dictionary[int, StringName] = {}
static var _found: Dictionary[int, StringName] = {}
# Those that are connected, and whether each is only Steam's virtual one
static var _connected: Dictionary[int, bool] = {}
static var held: Dictionary[StringName, bool] = {}
# Those of them that were pressed for a menu, a wheel or the chat, which nothing else goes by until they are pressed anew
static var taken: Array[StringName] = []
# The directions that were pressed to go over a board, which do nothing else then
static var steers: Array[StringName] = []
# What it does right now: &"play", only &"look" at the cat next to a menu, or go through a &"menu"
static var mode := &"play"

# For all that nobody knows
const FIRST := &"xbox"
const XBOX_360 := &"xbox_360"
# What Steam makes of every controller, which says nothing about what it really is. Where SDL knows that from Steam, it gives the numbers
# of the real one instead.
const VIRTUAL := "28de11ff"

# The one to go by from now on. Who decides: what the player picked, what was told, its numbers, its name, and Xbox for all others.
static func follow(device: int) -> void:
	which = _real(device)
	if not which in _found and which >= 0: _found[which] = family_of(Input.get_joy_name(which), Input.get_joy_info(which))
	recognized = _told.get(which, _found.get(which, FIRST))
	var picked: StringName = Settings.of(&"button_icons")
	family = picked if picked in Prompts.CONTROLLERS else recognized

# Steam's virtual one does the same as a real one next to it, as browsers see both. Then it's the real one that counts, unless it's told
# what the virtual one is.
static func _real(device: int) -> int:
	if not _connected.get(device, false) or device in _told: return device
	var real := _connected.keys().filter(func(one: int) -> bool: return not _connected[one])
	return device if not real else which if which in real else real[0]

# Notes one that's connected
static func meet(device: int) -> void:
	if not device in _connected: _connected[device] = _numbers(Input.get_joy_name(device).to_lower(), Input.get_joy_info(device)) == VIRTUAL

# Some keyboards say that they are one as well, such as Wooting's. Those only count once they do something.
static func is_one(device: int) -> bool: return Input.is_joy_known(device) or not Input.get_joy_name(device)

static func is_connected_now() -> bool: return which in _connected

# Which way they go over a board: x to the right, y towards the player
static func way_on_board() -> Vector2: return steers.reduce(func(way: Vector2, button: StringName) -> Vector2: return way + WAYS[button], Vector2.ZERO)

# Whether a button is held for playing
static func plays(button: StringName) -> bool: return held.get(button, false) and not button in taken

# What one of its buttons is called
static func name_of(button: StringName) -> String: return Prompts.CONTROLLERS[family].buttons[button][0]

# For whoever knows better which one it is, &"" for not anymore. `Ui.root.look_at_pad()` shows it right away.
static func tell(device: int, controller: StringName) -> void:
	if controller: _told[device] = controller
	else: _told.erase(device)

# Another one may be at its place from now on. What was told about one that's gone doesn't count for the next.
static func forget(device: int, is_there: bool) -> void:
	_connected.erase(device)
	if is_there: _found.erase(device)
	else: _told.erase(device)

# What Steam calls it, one of its ESteamInputType: &"" if that says nothing
static func family_of_steam(type: int) -> StringName:
	for one in Prompts.CONTROLLERS: if type in Prompts.CONTROLLERS[one].steam: return one
	return &""

# Vendor and product as eight letters, or nothing. Programs are given them, and browsers have them in the name: Chrome at its end, Firefox
# in front of it, and Safari as well for some, without zeros at the start.
static func _numbers(name: String, info: Dictionary) -> String:
	if int(info.get("vendor_id", 0)): return "%04x%04x" % [int(info.vendor_id), int(info.get("product_id", 0))]
	var found := RegEx.create_from_string("vendor: ([0-9a-f]{4}) product: ([0-9a-f]{4})|^([0-9a-f]{1,4})-([0-9a-f]{1,4})-").search(name)
	if not found: return ""
	var numbers := Array(found.strings.slice(1)).filter(func(one: String) -> bool: return one != "")
	return numbers[0].lpad(4, "0") + numbers[1].lpad(4, "0")

# Which one it is by what `Input` says about it
static func family_of(its_name: String, info := {}) -> StringName:
	var name := its_name.to_lower()
	var numbers := _numbers(name, info)
	var is_virtual := numbers == VIRTUAL
	if numbers and not is_virtual:
		for one in Prompts.CONTROLLERS: if numbers in Prompts.CONTROLLERS[one].numbers.split(" "): return one
	var names := [RegEx.create_from_string("^[0-9a-f]{1,4}-[0-9a-f]{1,4}-").sub(name, ""), str(info.get("raw_name", "")).to_lower()]
	for one in Prompts.CONTROLLERS:
		if not Prompts.CONTROLLERS[one].names or is_virtual and one == XBOX_360: continue
		var test := RegEx.create_from_string(Prompts.CONTROLLERS[one].names)
		if names.any(func(called: String) -> bool: return test.search(called) != null): return one
	for one in Prompts.CONTROLLERS: if numbers and Prompts.CONTROLLERS[one].vendor == numbers.left(4): return one
	return FIRST

# How far a stick is pushed, from nothing at all up to 1. Up to `rest` it counts as let go of.
static func stick(at: Vector2, rest: float) -> Vector2:
	var length := at.length()
	if length <= rest: return Vector2.ZERO
	return at / length * minf(1, (length - rest) / (EDGE - rest))
