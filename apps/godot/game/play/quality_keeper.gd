class_name QualityKeeper
extends Timer
# Goes down through the levels of quality while the game doesn't run smoothly, as others come along or a phone gets hot, and up
# again once it does (quality.ts). If less to draw doesn't help, something else is slow, and it goes back to how it was.

# Fewer frames than this in a second don't feel smooth, and with a limit there are never quite as many as that
const SMOOTH := 50.0
const OF_LIMIT := 0.85
# How many seconds it takes to settle after a change, and how many tell how it's going
const SETTLES := 3
const LOOKS := 5
# How many levels down it tries, and how many more frames there have to be then for that to be worth it
const TRIES := 3
const WORTH_IT := 1.15
# How long it has to run smoothly before it tries more, in seconds: twice as long after each time that was too much
const LEAST_PATIENCE := 20
const MOST_PATIENCE := 640
# How long it waits when less to draw doesn't help, in seconds, and twice as long the next time
const LEAST_REST := 60
const MOST_REST := 960

# The level it never goes above, which has the lowest number
var best := 0
var level := 0
var _counts: Array[float] = []
var _skips := SETTLES
# Where it wasn't smooth and how many frames there were, or -1
var _before_level := -1
var _before_frames := 0.0
var _smooth := 0
var _patience := LEAST_PATIENCE
# Whether the last change was more to draw, and it hasn't been fine for long yet
var _is_raised := false
var _resting := 0
var _rest := LEAST_REST
var _was_auto := false

func _init() -> void:
	autostart = true
	timeout.connect(_look)

static func frames_wanted() -> float:
	var limit: StringName = Settings.of(&"frames")
	return SMOOTH if limit == &"all" else minf(SMOOTH, float(String(limit)) * OF_LIMIT)

func _look() -> void:
	var is_auto: bool = Settings.of(&"auto_quality")
	if is_auto and not _was_auto:
		best = maxi(0, _level_of(Settings.usual))
		var now := Settings.level()
		level = now if now >= 0 else best
	_was_auto = is_auto
	if not is_auto: return
	if UiState.the.phase != &"playing" or not get_window().has_focus():
		_counts.clear()
		_skips = SETTLES
		return
	var next := add(Engine.get_frames_per_second(), frames_wanted())
	if next >= 0: Settings.change(Settings.levels[next])

static func _level_of(values: Dictionary) -> int:
	for i in Settings.levels.size():
		if Settings.levels[i].keys().all(func(part: StringName) -> bool: return Settings.levels[i][part] == values[part]): return i
	return -1

# `frames` is how many there were in the last second, and `wanted` how many there should be. Returns the level to go on with, or -1.
func add(frames: float, wanted: float) -> int:
	if _skips > 0:
		_skips -= 1
		return -1
	_counts.append(frames)
	if _counts.size() < LOOKS: return -1
	_counts.sort()
	@warning_ignore("integer_division")
	var usual := _counts[LOOKS / 2]
	_counts.clear()
	_resting = maxi(0, _resting - LOOKS)
	return _lower(usual) if usual < wanted else _raise()

func _raise() -> int:
	_before_level = -1
	_smooth += LOOKS
	if _is_raised and _smooth >= LEAST_PATIENCE:
		_is_raised = false
		_patience = LEAST_PATIENCE
	if level <= best or _smooth < _patience: return -1
	_is_raised = true
	return _go_to(level - 1)

func _lower(frames: float) -> int:
	if _is_raised:
		_is_raised = false
		_patience = mini(_patience * 2, MOST_PATIENCE)
		return _go_to(level + 1)
	_smooth = 0
	if _resting: return -1
	if _before_level < 0:
		_before_level = level
		_before_frames = frames
	var before := _before_level
	var is_last := level == Settings.levels.size() - 1
	if level > before and (is_last or level - before == TRIES):
		_before_level = -1
		if frames < _before_frames * WORTH_IT:
			_resting = _rest
			_rest = mini(_rest * 2, MOST_REST)
			return _go_to(before)
	return -1 if is_last else _go_to(level + 1)

func _go_to(to: int) -> int:
	level = to
	_smooth = 0
	_skips = SETTLES
	return to
