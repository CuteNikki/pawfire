extends "res://tests/checks.gd"
# Two fingers zoom, wherever they come down, and one thumb walks while the other one looks around, whichever comes first

var stick := TouchStick.new()
var orbit := OrbitCamera.new()

# Hears of fingers as the world does, after the interface
class Below extends Control:
	var hear: Callable
	func _unhandled_input(event: InputEvent) -> void: hear.call(event)

# All of the interface, with a menu open
class Covers extends UiRoot:
	func has_keys() -> bool: return true

func run() -> void:
	var below := Below.new()
	below.hear = func(event: InputEvent) -> void: if not stick.input(event): orbit.input(event)
	below.set_anchors_preset(Control.PRESET_FULL_RECT)
	below.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(below)
	below.add_child(stick)
	root.add_child(orbit)
	Ui.device = &"touch"
	stick.is_on = true
	for screen: Vector2i in [Vector2i(360, 640), Vector2i(390, 844), Vector2i(844, 390)]:
		root.size = screen
		root.content_scale_size = screen
		await process_frame
		is_equal(stick.size, Vector2(screen), "the stick knows the screen")
		await _pinches(Vector2(screen))
		await _walks(Vector2(screen))
	await _under_others()

# Each finger is where it lands and how far it goes, and how many frames later than the other one it lands and goes
func _pinches(screen: Vector2) -> void:
	var at := "%d x %d" % [screen.x, screen.y]
	var low := Vector2(90, screen.y * 0.75)
	for order: Array in [[0, 0], [0, 4], [4, 0]]:
		var how := "%s, %s" % [at, order]
		await _is_pinch([[low, Vector2(-40, 40), order[0], 6], [low + Vector2(60, -60), Vector2(50, -50), order[1], 6]], "close to each other, " + how)
		await _is_pinch([[low, Vector2(50, -40), order[0], 6], [low + Vector2(160, -140), Vector2(-50, 45), order[1], 6]], "far from each other, " + how)
		await _is_pinch([[low, Vector2(18, -15), order[0], 6], [low + Vector2(160, -140), Vector2(-60, 50), order[1], 6]], "one goes less, " + how)
		await _is_pinch([[Vector2(60, low.y), Vector2(70, 4), order[0], 6], [Vector2(300, low.y - 20), Vector2(-70, 4), order[1], 6]], "next to each other, " + how)
	# With only two pictures of it, as on a phone that's slow
	await _is_pinch([[low, Vector2(90, -70), 0, 0], [low + Vector2(200, -160), Vector2(-90, 75), 0, 0]], "all at once, " + at, 2)

func _walks(screen: Vector2) -> void:
	var at := "%d x %d" % [screen.x, screen.y]
	var left := Vector2(80, screen.y * 0.7)
	var right := Vector2(screen.x - 80, screen.y * 0.65)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		for order: Array in [[0, 0], [0, 3], [3, 0]]:
			var how := "%s to %s, %s" % [at, way, order]
			await _is_walk([[left, way * 75, order[0], 6], [right, Vector2(2, -3), order[1], 6]], "the other thumb rests, " + how)
			await _is_walk([[left, way * 75, order[0], 6], [right, Vector2(0, -70), order[1], 6]], "it looks up, " + how)
			await _is_walk([[left, way * 75, order[0], 6], [right, Vector2(way.x if way.x else 1.0, 0) * 70, order[1], 6]], "it looks along, " + how)
		# It turns the other way, a moment later or earlier
		await _is_walk([[left, way * 75, 0, 6], [right, Vector2(-way.x, 0) * 70, 0, 9]], "it looks against that later, %s to %s" % [at, way])
		await _is_walk([[left, way * 75, 0, 9], [right, Vector2(-way.x, 0) * 70, 0, 6]], "it looks against that before, %s to %s" % [at, way])
		# The same on a phone that's slow, which has only a few pictures of it
		await _is_walk([[left, way * 75, 0, 1], [right, Vector2(-way.x, 0) * 100, 0, 0]], "it looks against that before, in a few pictures, %s to %s" % [at, way], 4)
	# Whoever walks already never stops for it
	await _is_walk([[left, Vector2(75, 0), 0, 0], [left + Vector2(90, 0), Vector2(20, 0), 12, 12]], "a finger comes down next to one that walks, " + at)

func _is_pinch(fingers: Array, what: String, steps := 10) -> void:
	var got := await _play(fingers, steps)
	is_true(got.zoomed, "%s: zooms" % what)
	is_true(got.walked < 0.6, "%s: hardly leans, was pushed by %s" % [what, got.walked])
	is_true(not got.walks, "%s: the stick is let go of" % what)

func _is_walk(fingers: Array, what: String, steps := 10) -> void:
	var got := await _play(fingers, steps)
	is_true(got.walks, "%s: walks" % what)
	is_true(not got.zoomed, "%s: doesn't zoom" % what)

# Returns whether that zoomed, how far the stick was pushed at most, and whether it still is with both of them down
func _play(fingers: Array, steps := 10) -> Dictionary:
	orbit.distance = 5.0
	var walked := 0.0
	var last := 0
	for one: Array in fingers: last = maxi(last, one[3] + steps)
	for frame in last + 1:
		for i in fingers.size():
			var one: Array = fingers[i]
			if frame == one[2]: _send(i, true, one[0])
			if frame > one[3]: _send(i, null, one[0] + one[1] * minf(1.0, float(frame - one[3]) / steps))
		Input.flush_buffered_events()
		walked = maxf(walked, stick.pushed.length())
	var got := { zoomed = absf(orbit.distance - 5.0) > 0.2, walked = walked, walks = stick.pushed.length() > 0.8 }
	for i in fingers.size(): _send(i, false, fingers[i][0] + fingers[i][1])
	Input.flush_buffered_events()
	is_true(not stick.pushed and orbit._fingers.is_empty() and TouchStick.given == -1, "all fingers are gone after that")
	await process_frame
	return got

# What's in front of the world only has the fingers that came down on it
func _under_others() -> void:
	var menu := Covers.new()
	root.add_child(menu)
	await process_frame
	await process_frame
	is_true(not stick.visible, "no stick beside a menu")
	menu.free()
	await process_frame
	await process_frame
	is_true(stick.visible, "but after it")
	var start := Vector2(120, 300)
	var over := ColorRect.new()
	over.position = start + Vector2(-60, -60)
	over.size = Vector2(120, 40)
	root.add_child(over)
	await process_frame
	_send(0, true, start)
	_send(0, null, start + Vector2(0, -40))
	Input.flush_buffered_events()
	is_near(stick.pushed.y, -40.0 / TouchStick.REACH, "a thumb goes on walking over a button", 0.01)
	over.queue_free()
	var wheel := Wheel.new()
	wheel.entries = [{ id = "a", label = "A", icon = &"smile" }, { id = "b", label = "B", icon = &"smile" }]
	var ui := UiRoot.new()
	root.add_child(ui)
	ui.add_child(wheel)
	await process_frame
	_send(0, null, start + Vector2(40, 0))
	Input.flush_buffered_events()
	is_near(stick.pushed.x, 40.0 / TouchStick.REACH, "and over a wheel", 0.01)
	var yaw := orbit.yaw
	_send(1, true, start)
	_send(1, null, start + Vector2(60, 0))
	_send(1, false, start + Vector2(60, 0))
	Input.flush_buffered_events()
	is_equal(orbit.yaw, yaw, "a finger on a wheel doesn't look around")
	_send(0, false, start)
	Input.flush_buffered_events()
	is_true(not stick.pushed, "and stops once it's lifted there")
	ui.queue_free()

func _send(its: int, is_down: Variant, at: Vector2) -> void:
	var event: InputEvent = InputEventScreenDrag.new() if is_down == null else InputEventScreenTouch.new()
	event.index = its
	event.position = at
	if is_down != null: event.pressed = is_down
	Input.parse_input_event(event)
