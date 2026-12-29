class_name FrameProbe
extends Node
# Measures how long frames take and what they are made of, while the benchmark runs (benchmark/probe.ts). It only exists then.
#
#   probe.record()        # from now on
#   probe.read()          # a list of what came since, see `_finish`
#   await probe.flat()    # what drawing a frame costs when nothing waits for the screen

# Before all others, once what the server said is done, once the interface is, and after the world
const BEFORE_ALL := -1000
const AFTER_MESSAGES := -99
const AFTER_INTERFACE := 9
const AFTER_WORLD := 1000
# How many frames are drawn right after each other, and how many times
const AT_ONCE := 6
const TIMES := 4
const MILLISECOND := 1000.0

class Marker extends Node:
	var does: Callable
	func _init(at: int, its_does: Callable) -> void:
		process_priority = at
		process_mode = PROCESS_MODE_ALWAYS
		does = its_does
	func _process(_seconds: float) -> void: does.call()

# When there was a frame the last time, on this device's clock
var last_at := 0.0
# Hears about every frame
var trace := BenchmarkTrace.new()

var _frames: Array[Dictionary] = []
var _is_on := false
# Whether something else than the game goes on in this frame
var _is_left_out := false
var _start := 0
var _began := 0
var _drawing_from := 0
var _done := 0
var _counts := {}
# A tiny picture, which can only be read once everything before it is drawn
var _pixel := SubViewport.new()

func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for one: Array in [[BEFORE_ALL, &"steps"], [AFTER_MESSAGES, &"messages"], [AFTER_INTERFACE, &"interface"], [AFTER_WORLD, &"after the world"]]:
		add_child(Marker.new(one[0], FrameReport.mark.bind(one[1])))
	_pixel.size = Vector2i(2, 2)
	_pixel.disable_3d = true
	_pixel.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_pixel)

func _enter_tree() -> void:
	FrameReport.listen(true)
	# Before any `_process`, and before whatever goes on over several frames, which waits for this too. That's what "steps" are.
	get_tree().process_frame.connect(_begin)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	RenderingServer.frame_pre_draw.connect(_begin_drawing)
	RenderingServer.frame_post_draw.connect(_end_drawing)

func _exit_tree() -> void:
	FrameReport.listen(false)
	get_tree().process_frame.disconnect(_begin)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)
	RenderingServer.frame_pre_draw.disconnect(_begin_drawing)
	RenderingServer.frame_post_draw.disconnect(_end_drawing)

# Counts what's left of this frame too, as that's when things change
func record() -> void:
	_frames = []
	_is_on = true
	_done = 0
	_start = Time.get_ticks_usec()
	_start_frame(_start)

func read() -> Array[Dictionary]:
	_is_on = false
	return _frames

# This frame doesn't count
func leave_out() -> void: _is_left_out = true

func _begin() -> void:
	var now := Time.get_ticks_usec()
	last_at = ServerClock.here()
	if not _is_left_out:
		if _began: trace.add((now - _began) / MILLISECOND)
		if _is_on and _done > _began: _finish(now)
	_is_left_out = false
	_start_frame(now)

func _start_frame(now: int) -> void:
	_began = now
	FrameReport.take()
	FrameReport.start()

# What's done after everyone had their turn, such as finding out how large text is
func _begin_drawing() -> void:
	FrameReport.mark(&"layout")
	_drawing_from = Time.get_ticks_usec()

func _end_drawing() -> void:
	if not _is_on: return
	_done = Time.get_ticks_usec()
	var screen := get_viewport().get_viewport_rid()
	var shadows := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var canvas := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS
	_counts = {
		parts = FrameReport.take(),
		calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		triangles = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		shadow_triangles = RenderingServer.viewport_get_render_info(screen, shadows, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		interface_calls = RenderingServer.viewport_get_render_info(screen, canvas, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		memory = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED), nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		card = RenderingServer.viewport_get_measured_render_time_gpu(screen),
	}

# A frame lasts until the next one begins. All times are in ms: `at` is since `record`, `gap` how long it was, `scripts` how much
# of that the scripts worked and `parts` for what, `drawing` how long it took to tell the graphics card what to draw, `card` how
# long that took for it, or 0 where nobody can say, and `shaders` whether the page had it make new shaders meanwhile.
func _finish(now: int) -> void:
	_frames.append(_counts.merged({
		at = (_began - _start) / MILLISECOND, gap = (now - _began) / MILLISECOND, scripts = (_drawing_from - _began) / MILLISECOND,
		drawing = (_done - _drawing_from) / MILLISECOND, shaders = BrowserPage.makes_shaders(),
	}))
	_counts = {}

# Draws some frames right after each other, and waits until the last one is done. { all, busy }, in ms for each: how long that
# took, and how much of it the processor was busy.
func burst(count: int) -> Dictionary:
	var from := Time.get_ticks_usec()
	for i in count: RenderingServer.force_draw(false)
	var busy := Time.get_ticks_usec() - from
	_pixel.get_texture().get_image()
	return { all = (Time.get_ticks_usec() - from) / MILLISECOND / count, busy = busy / MILLISECOND / count }

# The middle of a few tries
func flat() -> Dictionary:
	var tries: Array[Dictionary] = []
	for i in TIMES:
		tries.append(burst(AT_ONCE))
		await get_tree().process_frame
	return { all = FrameSums.middle(tries.map(func(one: Dictionary) -> float: return one.all)), busy = FrameSums.middle(tries.map(func(one: Dictionary) -> float: return one.busy)) }
