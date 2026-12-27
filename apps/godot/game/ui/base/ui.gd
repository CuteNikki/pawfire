class_name Ui
# What everything in the interface goes by: how large the screen is, what the player plays with, light or dark. In pixels of the
# page, as in CSS: a screen with small pixels has several for each of them.

const REM := 16.0
# One step of Tailwind's spacing
const STEP := 4.0
# How long most transitions take, in seconds, and how they go
const TRANSITION := 0.15

static var size := Vector2(1280, 720)
# How many pixels of the screen there are to one of the page
static var density := 1.0
# What a phone has at its edges: left, top, right, bottom
static var safe := Vector4.ZERO
static var is_dark := false
# &"keys", &"pad" or &"touch": what the player used last
static var device := &"keys"
# Whether the screen is made for fingers
static var is_coarse := false
static var text_scale := 1.0
# Whether everything that comes and goes is there and gone at once
static var is_calm := false
# Whether the focus is to be seen, as the player goes through things with keys or a controller
static var shows_focus := false
# Counts up with every change of the above, for styles to be worked out anew
static var version := 0
static var root: UiRoot
# What's going on somewhere that changes how other things look, for "is-..." before a class: see `set_flag`
static var flags: Dictionary[StringName, bool] = {}

static func set_flag(name: StringName, is_so: bool) -> void:
	if (name in flags) == is_so: return
	if is_so: flags[name] = true
	else: flags.erase(name)
	if root: root.renew()

static func colors() -> Dictionary[StringName, Color]: return UiColors.dark if is_dark else UiColors.light

static func color(name: StringName, alpha := 1.0) -> Color:
	var found := colors()[name]
	return Color(found, found.a * alpha)

# Whether a condition of a class holds that only the screen decides about
static func holds(condition: String) -> bool:
	match condition:
		"dark": return is_dark
		"touch": return device == &"touch"
		"pointer-coarse": return is_coarse
		"low": return size.y < 54 * REM
		"short": return size.y < 47.5 * REM
		"small": return size.x < 48 * REM or size.y < 36 * REM
		"sm": return size.x >= 40 * REM
		"md": return size.x >= 48 * REM
		"lg": return size.x >= 64 * REM
		"xl": return size.x >= 80 * REM
		"max-sm": return size.x < 40 * REM
		"max-md": return size.x < 48 * REM
		"max-lg": return size.x < 64 * REM
		"max-[22rem]": return size.x < 22 * REM
		"landscape": return size.x >= size.y
	push_error("No condition called " + condition)
	return false
