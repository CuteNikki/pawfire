class_name Frames
extends Control
# How long each of the last frames took, as a line of bars. Those that stand out are what stutters. While it's there, it also finds
# out what they take that long for.

# How far back it goes, in seconds
const SPAN := 5.0
# How high a frame is that takes as long as they do on average, and from when on one stands out, in parts of the whole height
const USUAL := 0.25
const SLOW := 2.0
const BAR := 2.0
# How often it's drawn again, in microseconds: about as often as it moves on by one bar
const EVERY := 33000
# What a frame takes is the average of this long, in microseconds
const AVERAGE := 500000
const MILLISECOND := 1000.0

# How long each of them took, in seconds
static var times := PackedFloat32Array()
static var _last_at := 0
# How many of them there are before old ones go
static var _enough := 1000

# What a frame takes on average, in ms: the scripts, telling the graphics card what to draw, and the card for that, or 0 where
# nobody can say
static var costs := { game = 0.0, drawing = 0.0, card = 0.0 }

var _began := 0
var _drawing_from := 0
var _since := 0
var _count := 0
var _sums := Vector3.ZERO
var _drawn_at := 0

# Once in every frame. What Godot says about how long they take is smoothed.
static func note() -> void:
	var at := Time.get_ticks_usec()
	if _last_at: add((at - _last_at) / 1000000.0)
	_last_at = at

# The time in another tab or window, where there are hardly any frames or none, isn't one that took as long as that
static func forget() -> void:
	times.clear()
	_last_at = 0

# Another one that took this long, in seconds
static func add(took: float) -> void:
	times.append(took)
	# Only what's out of sight goes. That's done now and then, as it copies all of the others.
	if times.size() < _enough: return
	times = last()
	_enough = maxi(1000, times.size() * 2)

# The last of them, as far back as it goes
static func last() -> PackedFloat32Array:
	var sum := 0.0
	var at := times.size()
	while at > 0 and sum < SPAN:
		at -= 1
		sum += times[at]
	return times.slice(at)

# { usual: how long they take on average, and slowest, in ms, low: how many frames a second there would be with only the slowest hundredth of them }
static func read() -> Dictionary:
	var there := last()
	if not there: return { usual = 0.0, slowest = 0.0, low = 0 }
	var all := 0.0
	for time in there: all += time
	there.sort()
	var worst := there.slice(-maxi(1, there.size() / 100))
	var sum := 0.0
	for time in worst: sum += time
	return { usual = all / there.size() * 1000, slowest = there[-1] * 1000, low = roundi(worst.size() / sum) if sum else 0 }

func _init() -> void:
	custom_minimum_size = Vector2(0, 32)
	mouse_filter = MOUSE_FILTER_IGNORE

func _enter_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_tree().process_frame.connect(_begin)
	RenderingServer.frame_pre_draw.connect(_begin_drawing)
	RenderingServer.frame_post_draw.connect(_end_drawing)

func _exit_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)
	get_tree().process_frame.disconnect(_begin)
	RenderingServer.frame_pre_draw.disconnect(_begin_drawing)
	RenderingServer.frame_post_draw.disconnect(_end_drawing)

func _begin() -> void: _began = Time.get_ticks_usec()
func _begin_drawing() -> void: _drawing_from = Time.get_ticks_usec()

func _end_drawing() -> void:
	if not _began: return
	var now := Time.get_ticks_usec()
	var screen := get_viewport().get_viewport_rid()
	# A program also waits for the screen before it's done. Browsers do that by themselves, but can't tell this.
	var told := RenderingServer.viewport_get_measured_render_time_cpu(screen)
	var drawing := told + RenderingServer.get_frame_setup_time_cpu() if told else (now - _drawing_from) / MILLISECOND
	_sums += Vector3((_drawing_from - _began) / MILLISECOND, drawing, RenderingServer.viewport_get_measured_render_time_gpu(screen))
	_count += 1
	if now - _since < AVERAGE: return
	costs = { game = _sums.x / _count, drawing = _sums.y / _count, card = _sums.z / _count }
	_since = now
	_count = 0
	_sums = Vector3.ZERO

func _process(_seconds: float) -> void:
	var now := Time.get_ticks_usec()
	if now - _drawn_at < EVERY: return
	_drawn_at = now
	queue_redraw()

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
