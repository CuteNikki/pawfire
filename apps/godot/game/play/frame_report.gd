class_name FrameReport
extends Node
# Says how long frames take, for tools/play.ts: -- --frames

const ARGUMENT := "--frames"
const EVERY := 2.0

# How long it took until there was an island, in ms since the program began
static var arrived_after := 0

var _times: Array[float] = []
var _work := 0.0
var _since := 0.0

static var _is_on := is_wanted()
static var _spent: Dictionary[StringName, int] = {}
static var _at := 0

# What everything since the last mark was for. `start` begins a row of them.
static func start() -> void: if _is_on: _at = Time.get_ticks_usec()
static func mark(what: StringName) -> void:
	if not _is_on: return
	var now := Time.get_ticks_usec()
	_spent[what] = _spent.get(what, 0) + now - _at
	_at = now

# For whoever reads them instead, such as the benchmark: once that listens, `take` has how long each took since the last time, in
# microseconds
static func listen(on: bool) -> void:
	_is_on = on or is_wanted()
	_spent = {}
static func take() -> Dictionary[StringName, int]:
	var spent := _spent
	_spent = {}
	return spent

static func is_wanted() -> bool: return ARGUMENT in OS.get_cmdline_user_args()

func _process(seconds: float) -> void:
	_times.append(seconds * 1000)
	_work += Performance.get_monitor(Performance.TIME_PROCESS) * 1000
	_since += seconds
	if _since < EVERY: return
	_times.sort()
	var count := _times.size()
	print("FRAMES %d fps, middle %.1f ms, worst %.1f ms, scripts %.2f ms, %d calls, %dk triangles" % [
		roundi(count / _since), _times[count >> 1], _times[-1], _work / count, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
	])
	var parts: Array = _spent.keys()
	parts.sort_custom(func(a: StringName, b: StringName) -> bool: return _spent[a] > _spent[b])
	print("SPENT ", ", ".join(parts.map(func(part: StringName) -> String: return "%s %.2f" % [part, _spent[part] / 1000.0 / count])))
	_spent.clear()
	_times.clear()
	_work = 0
	_since = 0
