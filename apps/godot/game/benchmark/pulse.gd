class_name Pulse
extends Node
# How fast the device itself is, from second to second, whatever the game does. Some phones get slower along the way, and this is for
# finding out what does: only the game's own thread, all of them, memory, the graphics card, or the way to it. There is one of these
# while the benchmark runs. `latest` has:
#   main, other: how fast the game's own thread is, and another one, in millions of steps a second. Pages and programs count differently.
#   copy: how fast the other one copies memory, in GB a second
#   card: how fast the graphics card counts, in thousand million steps a second. Pages only.
#   asks: how long an answer from where the pictures are made takes, behind: how long until all that was asked for before is drawn
#   waits: how much later than the browser meant to a picture is begun, late: how much later its clock comes to the other thread, all in ms
#   pressure: what the browser says of the processor, battery: how full it is, from 0 to 1. Whatever nobody can say is left out.

const PAGE := "res://game/benchmark/pulse.js"
# How often, in ms, and how long it works at a time in a program, in microseconds
const EVERY := 1000
const LONG := 3000
const STEPS := 2000
const BOTH: Array[String] = ["main", "other", "card"]

var latest := {}
var probe: FrameProbe
# What else happened meanwhile: { at, scene, what }
var events: Array[Dictionary] = []

var _page: JavaScriptObject
var _at := 0
var _turn := 0
var _other := 0
var _is_busy := false

func _init(its_probe: FrameProbe) -> void:
	probe = its_probe
	process_mode = PROCESS_MODE_ALWAYS
	# Before anything else has begun in this frame
	process_priority = FrameProbe.BEFORE_ALL - 1

func _enter_tree() -> void:
	_at = Time.get_ticks_msec()
	if not OS.has_feature("web"): return
	JavaScriptBridge.eval(FileAccess.get_file_as_string(PAGE), true)
	_page = JavaScriptBridge.get_interface("window").pawfirePulse

func _exit_tree() -> void:
	_is_busy = false
	if _page: _page.stop()
	_page = null
	if _other: WorkerThreadPool.wait_for_task_completion(_other)
	_other = 0

func _process(_seconds: float) -> void:
	if Time.get_ticks_msec() - _at < EVERY or probe.trace.is_aside: return
	_at = Time.get_ticks_msec()
	# This one takes longer, and that isn't the game's
	probe.leave_out()
	look()

func look() -> void:
	_turn += 1
	if _page:
		_hear(JSON.parse_string(str(_page.news())))
		# One each time, to be done sooner
		match _turn % 3:
			0: latest.main = float(_page.main())
			1: _set_card(float(_page.card()))
			_: latest.merge(JSON.parse_string(str(_page.asks())), true)
		return
	latest.main = _speed(LONG)
	if _other and WorkerThreadPool.is_task_completed(_other): _join()
	if not _other: _other = WorkerThreadPool.add_task(_work)

# Only those that can do it at all
func _set_card(speed: float) -> void: if speed: latest.card = speed

func _hear(news: Dictionary) -> void:
	for what: String in news.events: events.append({ at = probe.trace.time(), scene = probe.trace.scene, what = what })
	news.erase("events")
	for part: String in ["pressure", "battery"]: if not news[part] or news[part] is float and news[part] < 0: news.erase(part)
	latest.merge(news, true)

func _join() -> void:
	WorkerThreadPool.wait_for_task_completion(_other)
	_other = 0

# On another thread
func _work() -> void:
	var found := _speed(LONG)
	(func() -> void: latest.other = found).call_deferred()
	while _is_busy: _speed(LONG)

# In millions of steps a second
static func _speed(least: int) -> float:
	var from := Time.get_ticks_usec()
	var steps := 0
	var value := 1.0
	while Time.get_ticks_usec() - from < least:
		for step in STEPS: value = fmod(sqrt(value * 1.0001 + step), 1000.0)
		steps += STEPS
	return float(steps) / (Time.get_ticks_usec() - from)

# Whether another thread never rests. Some phones slow down for a game whose threads often wait for each other.
func keep_busy(on: bool) -> void:
	_is_busy = on
	if _page: _page.keepBusy(on)

# The same for the graphics card, with a little more for it to do in every frame, which only pages can
func can_keep_card_busy() -> bool: return _page != null and bool(_page.canKeepCardBusy())
func keep_card_busy(on: bool) -> void: if _page: _page.keepCardBusy(on)

# How long a small picture that's always the same takes, in ms, or 0 if nobody can say
func picture() -> float: return float(_page.picture()) if _page else 0.0

func can_leave_out_draws() -> bool: return _page != null
# Without telling the graphics card to draw anything, for what the rest of a frame takes
func leave_out_draws(on: bool) -> void: if _page: _page.leaveOutDraws(on)

# { clock, isolated, awake, ... }, see pulse.js, or empty for a program
func about() -> Dictionary: return JSON.parse_string(str(_page.about())) if _page else {}

# What a few points of BenchmarkTrace have of it, on average
static func average(points: Array) -> Dictionary:
	return Computer.average(points.map(func(point: Dictionary) -> Dictionary:
		var numbers: Dictionary = point.pulse.duplicate()
		numbers.erase("pressure")
		return numbers))

# How much less there was of something at the worst than at the best, for both threads and the graphics card: { main, other, card }, from 0 to 1. Single
# seconds don't count, as anything may have come in between.
static func drops(points: Array) -> Dictionary:
	var found := {}
	for thread in BOTH:
		var line := Array(BenchmarkTrace.line(points, ["pulse", thread])).filter(func(value: float) -> bool: return not is_nan(value))
		if line.size() < 10: continue
		line.sort()
		found[thread] = 1.0 - line[roundi(line.size() * 0.1)] / line[roundi(line.size() * 0.9)]
	return found
