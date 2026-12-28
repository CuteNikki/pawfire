class_name FirstPress
extends Node
# Browsers keep a page silent until the player has done something on it. So the page's loading screen waits for that, for the
# menu to begin with its music. Nothing else hears about what's pressed until then, or it would do something in the menu as well.
#   await FirstPress.come(self)

signal came

# Tools that play the game in a browser begin with this, as nobody is there to press anything
const BY_ITSELF := "--begins"

static func is_needed() -> bool: return OS.has_feature("web") and not BY_ITSELF in OS.get_cmdline_user_args()

static func come(parent: Node) -> void:
	if not is_needed(): return
	BrowserPage.show_wait()
	var press := FirstPress.new()
	parent.add_child(press)
	await press.came
	press.queue_free()

func _init() -> void: process_mode = PROCESS_MODE_ALWAYS

func _input(event: InputEvent) -> void:
	# These are for the window, such as F11
	if event is InputEventKey and event.keycode >= KEY_F1 and event.keycode <= KEY_F35: return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadButton and event.pressed:
		if BrowserPage.wake_sounds(): Sounds.the().wake()
	elif Sounds.can_wake(event) and not is_for_browser(event): Sounds.the().wake()
	else: return
	came.emit()

# Whether it's about the browser or the computer: Alt and Tab, or how loud it is
static func is_for_browser(event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	return event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.keycode in [KEY_CTRL, KEY_ALT, KEY_META, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE]
