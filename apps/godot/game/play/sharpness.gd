class_name Sharpness
extends RefCounted
# How sharp the island has to be on a screen with fine pixels for the game to stay smooth. Phones turn their graphics card down after a
# while, whatever a game draws, to less than half of how fast it was (seen on iPhones 20 seconds after they opened it). It takes a few
# pixels less to be smooth again then, which hardly anyone notices, so that goes before anything else that `QualityKeeper` would leave
# out. Names, buttons and everything else on top stay as sharp as the screen.

# Fewer frames than this share of those there could be are seen
const SMOOTH := 0.93
const MOST_FRAMES := 60.0
# How many seconds in a row have to be slow, and how many it takes to settle after a change
const SLOW := 2
const SETTLES := 1
# How much smaller each side gets at least and at most in one go
const LEAST_STEP := 0.94
const MOST_STEP := 0.82
# How many times as many frames there have to be once it can't get any smaller, for that to be worth it, and for how long it leaves it
# at that otherwise, in seconds
const WORTH_IT := 1.1
const RESTS := 120
# How much bigger it gets when it tries more, and how long it has to run smoothly before that, in seconds: twice as long after each time
# that was too much
const RAISE := 1.08
const LEAST_PATIENCE := 45
const MOST_PATIENCE := 1440

const LEAST: float = Settings.SHARPNESS.least
const MOST: float = Settings.SHARPNESS.most

var _slow := 0
var _smooth := 0
var _skips := 0
var _resting := 0
var _patience := LEAST_PATIENCE
var _is_raised := false
# How many frames there were before it got any smaller, or -1
var _before := -1.0

# `frames` is how many there were in the last second, `limit` how many there can be, and `now` how sharp it is, in percent. Returns how
# sharp it should be, which is the same most of the time.
func add(frames: float, limit: float, now: float) -> float:
	if _skips:
		_skips -= 1
		return now
	_resting = maxi(0, _resting - 1)
	var share := frames / minf(limit, MOST_FRAMES)
	if share >= SMOOTH: return _raise(now)
	_smooth = 0
	_slow += 1
	if _slow < SLOW or _resting: return now
	if now <= LEAST: return _give_up(frames, now)
	if _is_raised: _patience = mini(_patience * 2, MOST_PATIENCE)
	_is_raised = false
	if _before < 0.0: _before = frames
	return _go_to(now * clampf(sqrt(share), MOST_STEP, LEAST_STEP))

# Whether there's nothing more to gain here, and something else has to go
func is_done(now: float) -> bool: return now <= LEAST or _resting > 0

func _raise(now: float) -> float:
	_slow = 0
	_before = -1.0
	_smooth += 1
	if _is_raised and _smooth >= LEAST_PATIENCE:
		_is_raised = false
		_patience = LEAST_PATIENCE
	if now >= MOST or _smooth < _patience: return now
	_is_raised = true
	return _go_to(now * RAISE)

# As small as it gets. If that hasn't changed a thing, it isn't the pixels.
func _give_up(frames: float, now: float) -> float:
	if _before < 0.0 or frames >= _before * WORTH_IT: return now
	_before = -1.0
	_resting = RESTS
	return _go_to(MOST)

func _go_to(to: float) -> float:
	_slow = 0
	_smooth = 0
	_skips = SETTLES
	return clampf(roundf(to), LEAST, MOST)
