extends "res://tests/checks.gd"
# Whatever numbers a system has for fingers, the first one presses and a second one does things besides it

class Hears:
	extends Node
	var heard: Array = []
	func _input(event: InputEvent) -> void:
		if event.device == InputEvent.DEVICE_ID_EMULATION: return
		if event is InputEventScreenTouch: heard.append([event.index, "down" if event.pressed else "up"])
		elif event is InputEventScreenDrag: heard.append([event.index, "moves"])

var hears := Hears.new()

func run() -> void:
	root.window_input.connect(Fingers.count)
	root.add_child(hears)
	await process_frame
	for ids: Array in [[0, 1], [15, 16], [1234567, 1234570], [1, 0]]:
		await _hear([[ids[0], true], [ids[0], null], [ids[0], false]], [[0, "down"], [0, "moves"], [0, "up"]], "one finger, %d" % ids[0])
		await _hear([[ids[0], true], [ids[1], true], [ids[1], null], [ids[1], false], [ids[0], null], [ids[0], false]], [[0, "down"], [1, "down"], [1, "moves"], [1, "up"], [0, "moves"], [0, "up"]], "a second one, %d" % ids[1])
		# The first one is lifted first, and the next one is a first one again
		await _hear([[ids[0], true], [ids[1], true], [ids[0], false], [ids[1], null], [ids[0] + 100, true], [ids[1], false], [ids[0] + 100, false]],
			[[0, "down"], [1, "down"], [0, "up"], [1, "moves"], [0, "down"], [1, "up"], [0, "up"]], "the first one of %s goes first" % [ids])
	await _taps()

# Each is a number and whether it's down, or null for one that moves
func _hear(fingers: Array, wanted: Array, what: String) -> void:
	hears.heard.clear()
	for one: Array in fingers: _send(one[0], one[1])
	Input.flush_buffered_events()
	await process_frame
	is_equal(hears.heard, wanted, what)

# The three that only know the first finger, or only the others
func _taps() -> void:
	var game := UiExample.new()
	Ui.game = game
	game.fill("signed-in", "playing")
	var ui := GameUi.new()
	root.add_child(ui)
	ui.set_device(&"touch")
	for i in 4: await process_frame
	var button: HudButton = ui.hud.find_children("*", "HudButton", true, false).filter(func(one: HudButton) -> bool: return one.is_visible_in_tree() and not one.is_quick)[0]
	var presses := [0]
	button.pressed.connect(func() -> void: presses[0] += 1)
	var cover := ColorRect.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(cover)
	await process_frame
	for down: bool in [true, false]: _send(77, down, button.get_global_rect().get_center())
	Input.flush_buffered_events()
	is_equal(presses[0], 0, "a button isn't pressed through what's in front of it")
	cover.queue_free()
	UiState.the.change({ &"is_photo": true })
	await process_frame
	for down: bool in [true, false]: _send(78, down)
	Input.flush_buffered_events()
	await process_frame
	is_true(not UiState.the.is_photo, "a tap ends the photo mode")
	ui.queue_free()

func _send(its: int, is_down: Variant, at := Vector2(200, 200)) -> void:
	var event: InputEvent = InputEventScreenDrag.new() if is_down == null else InputEventScreenTouch.new()
	event.index = its
	event.position = at
	if is_down != null: event.pressed = is_down
	Input.parse_input_event(event)
