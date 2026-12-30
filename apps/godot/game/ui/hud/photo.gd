class_name Photo
extends UiView
# Hides everything but the world, and says for a moment how to get everything back. A menu or the chat closes for that, and opening one
# of them ends it, as there's something to read or to type in there. Wheels and questions are only there in the meantime. Props: ui: GameUi

const SAYS := 3.0
# A touch that's no longer than this, in ms, and goes no further, in pixels, isn't meant to walk or to look around
const TAP := 250
const MOVES := 10.0

# What names and the stick for fingers are in, or null without a world
static var labels: CanvasLayer

var _says := false
var _touched := Vector2.ZERO
var _touched_at := 0

func mounted() -> void:
	watch_screen()
	watch_settings(&"keys")
	_follow(UiState.the.changed, func(name: StringName) -> void: if name in [&"is_photo", &"asking"]: _update(name == &"is_photo"))
	props.ui.menu.page_changed.connect(func(page: StringName) -> void: _open(page != &""))
	props.ui.chat.opened.connect(_open)

func _is_hidden() -> bool: return UiState.the.is_photo and not props.ui.is_covered()

func _open(is_open: bool) -> void:
	if is_open: UiState.the.change({ &"is_photo": false })
	_update(false)

func _update(is_new: bool) -> void:
	if UiState.the.is_photo and is_new:
		props.ui.menu.close()
		props.ui.chat.close()
		if UiPopover.opened: UiPopover.opened.close()
	for one: CanvasItem in [props.ui.hud, props.ui.top_left, AboveWorld.prompts, props.ui.chat]: one.visible = not _is_hidden()
	# Names and the stick for fingers, which still works
	if labels: labels.visible = not _is_hidden()
	if is_new and UiState.the.is_photo: _say()
	rerender()

func _say() -> void:
	_says = true
	await get_tree().create_timer(SAYS).timeout
	_says = false
	rerender()

# Without keys, a tap brings everything back
func _input(event: InputEvent) -> void:
	if not _is_hidden() or not event is InputEventScreenTouch or event.device == InputEvent.DEVICE_ID_EMULATION or event.index: return
	if event.pressed:
		_touched = event.position
		_touched_at = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - _touched_at < TAP and event.position.distance_to(_touched) < MOVES: UiState.the.change({ &"is_photo": false })

# Phones and tablets may have a keyboard as well, but a tap is always there
static func can_tap() -> bool: return Ui.device == &"touch" or Ui.device == &"keys" and Ui.is_coarse

func render() -> Variant:
	if not UiState.the.is_photo or not _says: return null
	var how: Array = [H.label("Open the menu to bring everything back", &"Bold")]
	if can_tap(): how = [H.label("Tap the screen to bring everything back", &"Bold")]
	elif Ui.device == &"keys": how = [H.label("Press", &"Bold"), KeyCap.key(Keys.of(&"photo")), H.label("to bring everything back", &"Bold")]
	return H.panel(&"Sign", H.row(how), { &"size_flags_horizontal": H.MIDDLE, &"size_flags_vertical": H.MIDDLE })
