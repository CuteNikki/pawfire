class_name BenchmarkTrace
extends RefCounted
# How the whole run went: what is shown while it goes on, and what the graphs and the table about all of it are made of

# For how long a point is, and a bar of what's shown meanwhile, in ms, and how many of those there are
const EVERY := 1000.0
const BAR_EVERY := 100.0
const BARS := 120
# After how many ms of a new second it can tell how many frames there will be
const SOON := 250.0

# One for every second, and one for what's left of a scene: { at: when it ended, in seconds, not counting what nothing is told about, scene, fps, worst: how long the
# slowest frame took, in ms, memory: what Godot has put on the graphics card, in MB, computer: see Computer.now, pulse: see Pulse.latest }
var points: Array[Dictionary] = []
# How long the slowest frame of each of the last moments took, in ms
var bars := PackedFloat32Array()
# Which scene it is. What's left of the one before belongs to that one.
var scene := "":
	set(value):
		if value != scene: _keep()
		scene = value
# Whether it's about a scene now, for there to be points about it
var is_told := false:
	set(value):
		_keep()
		is_told = value
# While the benchmark does something else than letting the game run, how long frames take says nothing
var is_aside := false
# What it does then: which part it leaves out, and how long a frame took with that, in ms
var tries := ""
var tried := 0.0
# How fast the device is, which goes on by itself
var pulse: Pulse

var _skips := true
var _fps := 0.0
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
	if _sum >= EVERY: _keep()

func _keep() -> void:
	if not _count: return
	_fps = _count * EVERY / _sum
	if is_told:
		_all += _sum
		# Too little to say how many frames there are
		if _sum < SOON and points and points[-1].scene == scene:
			points[-1].at = _all / EVERY
			points[-1].worst = maxf(points[-1].worst, _worst)
		else: points.append({ at = _all / EVERY, scene = scene, fps = _fps, worst = _worst, memory = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / FrameSums.MEGABYTE, computer = Computer.now, pulse = pulse.latest.duplicate() if pulse else {} })
	_sum = 0.0
	_count = 0
	_worst = 0.0

# How long all of it went on so far, in seconds, as in `points`
func time() -> float: return (_all + (_sum if is_told else 0.0)) / EVERY

# How many frames there are in a second, or 0 if it's too soon to say
func fps() -> float: return _count * EVERY / _sum if _sum >= SOON else _fps

# From now on it's about something else
func forget() -> void:
	bars.clear()
	_fps = 0.0
	_sum = 0.0
	_count = 0
	_worst = 0.0

# A frame took this long without a part of the game, in ms
func try_without(part: String, time: float) -> void:
	tries = part
	tried = time
	bars.append(time)

# Which scenes there were, and where in the whole run, from 0 to 1: { scene, from, to }
static func spans(of: Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var before := 0.0
	for point: Dictionary in of:
		if not found or found[-1].scene != point.scene: found.append({ scene = point.scene, from = before, to = before })
		before = point.at / of[-1].at
		found[-1].to = before
	return found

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
