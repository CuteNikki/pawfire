class_name Frames
extends Control
# How long each of the last frames took, as a line of bars. Those that stand out are what stutters.

# How far back it goes, in seconds
const SPAN := 5.0
# How high a frame is that takes as long as they do on average, and from when on one stands out, in parts of the whole height
const USUAL := 0.25
const SLOW := 2.0
const BAR := 2.0

# How long each of them took, in seconds
static var times := PackedFloat32Array()

static func note(seconds: float) -> void:
	times.append(seconds)
	const MOST := 2000
	if times.size() > MOST: times = times.slice(MOST / 2)

# The last of them, as far back as it goes
static func last() -> PackedFloat32Array:
	var sum := 0.0
	var at := times.size()
	while at > 0 and sum < SPAN:
		at -= 1
		sum += times[at]
	return times.slice(at)

# { slowest: in ms, low: how many frames a second there would be with only the slowest hundredth of them }
static func read() -> Dictionary:
	var there := last()
	if not there: return { slowest = 0.0, low = 0 }
	there.sort()
	var worst := there.slice(-maxi(1, there.size() / 100))
	var sum := 0.0
	for time in worst: sum += time
	return { slowest = there[-1] * 1000, low = roundi(worst.size() / sum) if sum else 0 }

func _init() -> void:
	custom_minimum_size = Vector2(0, 32)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_seconds: float) -> void: queue_redraw()

func _draw() -> void:
	draw_style_box(UiTheme.box(Ui.color(&"muted"), 3), Rect2(Vector2.ZERO, size))
	var count := floori(size.x / BAR)
	var worst := PackedFloat32Array()
	worst.resize(count)
	var ago := 0.0
	var there := last()
	for i in range(there.size() - 1, -1, -1):
		var at := count - 1 - floori(ago / SPAN * count)
		if at >= 0: worst[at] = maxf(worst[at], there[i])
		ago += there[i]
	var usual := 1.0 / maxf(1, Engine.get_frames_per_second())
	for i in count:
		if not worst[i]: continue
		var high := minf(1, worst[i] / usual * USUAL) * size.y
		draw_rect(Rect2(i * BAR, size.y - high, BAR, high), Ui.color(&"primary" if worst[i] > usual * SLOW else &"input"))
