extends "res://tests/checks.gd"
# Two fingers zoom, wherever they come down, and one thumb walks while the other one looks around, whichever comes first

# How long a picture takes, in seconds
const PICTURE := 1.0 / 60
const SLOW := 1.0 / 20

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
	for screen: Vector2i in [Vector2i(320, 568), Vector2i(360, 640), Vector2i(390, 844), Vector2i(640, 360), Vector2i(844, 390)]:
		root.size = screen
		root.content_scale_size = screen
		await process_frame
		is_equal(stick.size, Vector2(screen), "the stick knows the screen")
		_pinches(Vector2(screen))
		_walks(Vector2(screen))
		_pairs(Vector2(screen))
	_comes_back()
	await _under_others()

# Each finger is where it lands and how far it goes, and how many pictures later than the other one it lands and goes
func _pinches(screen: Vector2) -> void:
	var at := "%d x %d" % [screen.x, screen.y]
	var low := Vector2(90, screen.y * 0.75)
	for order: Array in [[0, 0], [0, 4], [4, 0]]:
		var how := "%s, %s" % [at, order]
		_is_pinch([[low, Vector2(-40, 40), order[0], 6], [low + Vector2(60, -60), Vector2(50, -50), order[1], 6]], "close to each other, " + how)
		_is_pinch([[low, Vector2(50, -40), order[0], 6], [low + Vector2(160, -140), Vector2(-50, 45), order[1], 6]], "far from each other, " + how)
		_is_pinch([[low, Vector2(18, -15), order[0], 6], [low + Vector2(160, -140), Vector2(-60, 50), order[1], 6]], "one goes less, " + how)
		# On a wide screen, both of them fit on the side of the stick, where only one thumb is
		if screen.x > screen.y: _is_pinch([[Vector2(50, low.y), Vector2(50, -5), order[0], 6], [Vector2(230, low.y - 40), Vector2(-50, 5), order[1], 6]], "next to each other, " + how)
	# With only two pictures of it, as on a phone that's slow
	_is_pinch([[low, Vector2(90, -70), 0, 0], [low + Vector2(200, -160), Vector2(-90, 75), 0, 0]], "all at once, " + at, 2)

func _walks(screen: Vector2) -> void:
	var at := "%d x %d" % [screen.x, screen.y]
	var left := Vector2(80, screen.y * 0.7)
	var right := Vector2(screen.x - 80, screen.y * 0.65)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		for order: Array in [[0, 0], [0, 3], [3, 0]]:
			var how := "%s to %s, %s" % [at, way, order]
			_is_walk([[left, way * 75, order[0], 6], [right, Vector2(2, -3), order[1], 6]], "the other thumb rests, " + how)
			_is_walk([[left, way * 75, order[0], 6], [right, Vector2(0, -70), order[1], 6]], "it looks up, " + how)
			_is_walk([[left, way * 75, order[0], 6], [right, Vector2(way.x if way.x else 1.0, 0) * 70, order[1], 6]], "it looks along, " + how)
		# It turns the other way, a moment later or earlier
		_is_walk([[left, way * 75, 0, 6], [right, Vector2(-way.x, 0) * 70, 0, 9]], "it looks against that later, %s to %s" % [at, way])
		_is_walk([[left, way * 75, 0, 9], [right, Vector2(-way.x, 0) * 70, 0, 6]], "it looks against that before, %s to %s" % [at, way])
		# The same on a phone that's slow, which has only a few pictures of it
		_is_walk([[left, way * 75, 0, 1], [right, Vector2(-way.x, 0) * 100, 0, 0]], "it looks against that before, in a few pictures, %s to %s" % [at, way], 4)
	# Whoever walks already never stops for it
	_is_walk([[left, Vector2(75, 0), 0, 0], [left + Vector2(90, 0), Vector2(20, 0), 12, 12]], "a finger comes down next to one that walks, " + at)

# Every way to walk with every way to look, the thumbs one after the other and at once, and a look long after a walk that goes on
func _pairs(screen: Vector2) -> void:
	var stopped: Dictionary[String, int] = {}
	var count := 0
	for ahead: Array in [[0, 0], [1, 0], [3, 0], [6, 0], [12, 0], [0, 1], [0, 3], [0, 6], [0, 12]]:
		for height: float in [0.0, 60.0]:
			for i in 64:
				var walk := [Vector2(80, screen.y * 0.7), Vector2.from_angle(i / 8 * PI / 4) * (28 if i % 2 else 75), ahead[0], ahead[0]]
				var look := [Vector2(screen.x - 80, screen.y * 0.7 - height), Vector2.from_angle(i % 8 * PI / 4) * 70, ahead[1], ahead[1]]
				for picture: float in [PICTURE, SLOW]:
					count += 1
					if not (_play([walk, look], 6, picture)).walks: _add(stopped, "%s pictures apart" % (ahead[0] - ahead[1]))
	for way in 8:
		for by: float in [28.0, 38.0, 60.0]:
			for later: float in [0.3, 1.5, 10.0]:
				# Slowly, or all of it in one picture
				for steps: int in [1, 6]:
					count += 1
					if not _looks_later(screen, Vector2.from_angle(way * PI / 4) * by, later, steps): _add(stopped, "a look %s s later" % later)
			# The other thumb is higher, and slips a little as the first one begins to walk
			for later: float in [0.5, 1.5, 10.0]:
				for slip: Vector2 in [Vector2(4, 0), Vector2(-3, 3), Vector2(0, -5)]:
					count += 1
					if not _looks_later(screen, Vector2.from_angle(way * PI / 4) * by, later, 6, slip): _add(stopped, "a slip, and a look %s s later" % later)
	is_equal(stopped, {}, "%d x %d: nobody stops walking, of %d" % [screen.x, screen.y, count])

static func _add(to: Dictionary[String, int], what: String) -> void: to[what] = to.get(what, 0) + 1

# Both thumbs come down at once, one walks and stays there, and the other one looks the other way after that. Returns whether it still walks.
func _looks_later(screen: Vector2, by: Vector2, later: float, steps: int, slip := Vector2.ZERO) -> bool:
	var walk := Vector2(80, screen.y * 0.7)
	var look := Vector2(screen.x - 80, screen.y * 0.7 - (160 if slip else 100))
	_send(0, true, walk)
	_send(1, true, look)
	_pass()
	for step in steps:
		_send(0, null, walk + by * (step + 1) / steps)
		if slip and step == 0: _send(1, null, look + slip)
		_pass()
	_pass(later)
	for step in 6:
		_send(1, null, look - by * (step + 1) / 6)
		_pass()
	var walks := stick.pushed.length() > 0.4
	_send(0, false, walk + by)
	_send(1, false, look - by)
	Input.flush_buffered_events()
	return walks

func _pass(seconds := PICTURE) -> void:
	Input.flush_buffered_events()
	stick._process(seconds)

# One above the other, two thumbs that go against each other at the very same moment are a pinch. The one that walks goes on once the other
# one is gone and it stirs, and the camera has no finger too many then. One that's only left lying there after a pinch stands still.
func _comes_back() -> void:
	var low := Vector2(80, 420)
	var high := Vector2(240, 260)
	for i in 2: _send(i, true, [low, high][i])
	_pass()
	for i in 2: _send(i, null, [low + Vector2(40, -40), high + Vector2(-40, 40)][i])
	_pass()
	_pass(1.0)
	is_equal(stick.pushed, Vector2.ZERO, "two fingers never walk")
	_send(1, false, high)
	_pass()
	_pass(1.0)
	is_equal(stick.pushed, Vector2.ZERO, "nor does the one that's lifted a moment later, not even after a pause of the game")
	for i in 60:
		_send(0, null, low + Vector2(40, -40) + Vector2.from_angle(i) * 2.0)
		_pass()
	is_equal(stick.pushed, Vector2.ZERO, "nor one that's left lying there")
	_send(0, null, low + Vector2(46, -46))
	_pass()
	is_true(stick.pushed.dot(Vector2(1, -1).normalized()) > 0.9, "the one that stays walks on")
	var yaw := orbit.yaw
	_send(0, null, low + Vector2(0, -60))
	_send(1, true, high)
	_send(1, null, high + Vector2(30, 0))
	_pass()
	is_near(stick.pushed.y, -1.0, "it steers", 0.01)
	is_true(orbit.yaw != yaw and orbit._fingers.size() == 1, "and the other thumb looks around")
	for i in 2: _send(i, false, low)
	_pass()
	is_true(not stick.pushed and orbit._fingers.is_empty() and TouchStick.taken == -1, "all fingers are gone after that")
	# Lifted in another window, where nobody hears of it
	for i in 2: _send(i, true, [low, low + Vector2(50, -50)][i])
	_pass()
	is_equal(TouchStick.given, 0, "a pinch")
	_send(1, false, high)
	stick.let_go()
	is_true(TouchStick.given == -1 and stick._landed.is_empty(), "no finger is waited for that is gone without a word")
	_send(0, false, low)
	_pass()

func _is_pinch(fingers: Array, what: String, steps := 10) -> void:
	var got := _play(fingers, steps)
	is_true(got.zoomed, "%s: zooms" % what)
	is_true(got.walked < 0.6, "%s: hardly leans, was pushed by %s" % [what, got.walked])
	is_true(not got.walks, "%s: the stick is let go of" % what)

func _is_walk(fingers: Array, what: String, steps := 10) -> void:
	var got := _play(fingers, steps)
	is_true(got.walks, "%s: walks" % what)
	is_true(not got.zoomed, "%s: doesn't zoom" % what)

# Returns whether that zoomed, how far the stick was pushed at most, and whether it still is with both of them down
func _play(fingers: Array, steps := 10, picture := PICTURE) -> Dictionary:
	orbit.distance = 5.0
	var walked := 0.0
	var last := 0
	for one: Array in fingers: last = maxi(last, one[3] + steps)
	for frame in last + 1:
		for i in fingers.size():
			var one: Array = fingers[i]
			if frame == one[2]: _send(i, true, one[0])
			if frame > one[3]: _send(i, null, one[0] + one[1] * minf(1.0, float(frame - one[3]) / steps))
		_pass(picture)
		walked = maxf(walked, stick.pushed.length())
	var got := { zoomed = absf(orbit.distance - 5.0) > 0.2, walked = walked, walks = stick.pushed.length() > 0.4 }
	for i in fingers.size(): _send(i, false, fingers[i][0] + fingers[i][1])
	Input.flush_buffered_events()
	is_true(not stick.pushed and orbit._fingers.is_empty() and TouchStick.given == -1, "all fingers are gone after that")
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
