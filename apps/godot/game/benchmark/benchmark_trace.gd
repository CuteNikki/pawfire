class_name BenchmarkTrace
extends RefCounted
# How the whole run went: what is shown while it goes on, and what the graphs and the table about all of it are made of

# For how long a point is, and a bar of what's shown meanwhile, in ms, and how many of those there are
const EVERY := 1000.0
const BAR_EVERY := 100.0
const BARS := 120

# One for every second: { at: when it ended, in seconds, not counting what nothing is told about, scene, fps, worst: how long the
# slowest frame took, in ms, memory: what Godot has put on the graphics card, in MB, computer: see Computer.now }
var points: Array[Dictionary] = []
# How long the slowest frame of each of the last moments took, in ms
var bars := PackedFloat32Array()
# Which scene it is
var scene := ""
# While the benchmark does something that isn't playing the game, frames say nothing about it
var is_aside := true

var _skips := true
var _sum := 0.0
var _count := 0
var _worst := 0.0
var _bar_sum := 0.0
var _bar := 0.0
var _all := 0.0

# Another frame that took this long, in ms
func add(gap: float) -> void:
	# The first one after something else is still part of that
	if is_aside or _skips:
		_skips = is_aside
		return
	_sum += gap
	_count += 1
	_worst = maxf(_worst, gap)
	_bar_sum += gap
	_bar = maxf(_bar, gap)
	if _bar_sum >= BAR_EVERY:
		bars.append(_bar)
		# Not every time, as it copies all of them
		if bars.size() > BARS * 2: bars = bars.slice(-BARS)
		_bar_sum = 0.0
		_bar = 0.0
	if _sum < EVERY: return
	_all += _sum
	points.append({ at = _all / EVERY, scene = scene, fps = _count * EVERY / _sum, worst = _worst, memory = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / FrameSums.MEGABYTE, computer = Computer.now })
	_sum = 0.0
	_count = 0
	_worst = 0.0

# Nothing to show anymore, or not yet
func forget() -> void: bars.clear()

# One number of each point, given the names on the way to it, with NAN where nobody knew
static func line(of: Array, way: Array) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for point: Dictionary in of:
		var value: Variant = point
		for part: String in way: value = value.get(part) if value is Dictionary else null
		found.append(value if value != null else NAN)
	return found

static func is_known(line_: PackedFloat32Array) -> bool:
	for value in line_: if not is_nan(value): return true
	return false

static func most(line_: PackedFloat32Array) -> float:
	var found := 0.0
	for value in line_: if value > found: found = value
	return found
