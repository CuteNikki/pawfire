class_name Pause
extends RefCounted
# Lets work that takes long be done over many frames: `if pause.is_due(): await pause.over()`
#
# `Pause.new(8)` works for 8 milliseconds in each frame, `Pause.new(INF)` does everything at once, and `Pause.new(Pause.SPARE)` is for
# while someone plays: only as long as frames have time left for it, which is less on a slow device, or one that shows more of them.

const SPARE := 0.0
# With how much that starts, and how much it is at least and at most, in milliseconds
const BEGINS := 2.5
const LEAST := 1.0
const MOST := 5.0
# But at least this share of a frame, or it would never be done where all of them are late
const LEAST_SHARE := 0.12
# A frame that took this many times as long as the screen shows it is late. Then it works for this much less, and for so many
# milliseconds more after each one that isn't.
const LATE := 1.25
const LESS := 0.75
const MORE := 0.02
# What a screen shows if it doesn't say, in frames per second
const USUAL := 60.0

# How long to work in a frame, in milliseconds
var most := 8.0
var until := 0
# Whether to do everything at once instead
var never := false
var _is_spare := false
# When this frame began, in microseconds
var _began := 0

func _init(milliseconds := 8.0) -> void:
	never = milliseconds == INF
	_is_spare = milliseconds == SPARE
	most = BEGINS if _is_spare else milliseconds
	_start()

func is_due() -> bool: return not never and Time.get_ticks_usec() > until

func over() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	if _is_spare: _adapt((Time.get_ticks_usec() - _began) / 1000.0, _frame_time())
	_start()

func _start() -> void:
	_began = Time.get_ticks_usec()
	until = _began + (0 if never else int(most * 1000))

# `took` is how long the last frame was, with this work, and `should` how long it is if it's on time, in milliseconds
func _adapt(took: float, should: float) -> void:
	most = most * LESS if took > should * LATE else most + MORE
	most = clampf(most, maxf(LEAST, minf(took * LEAST_SHARE, MOST)), MOST)

static func _frame_time() -> float:
	var rate := DisplayServer.screen_get_refresh_rate()
	if rate <= 0: rate = USUAL
	if Engine.max_fps > 0: rate = minf(rate, Engine.max_fps)
	return 1000 / rate
