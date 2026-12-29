class_name Pendulum
extends RefCounted
# Something heavy on a line, such as a fish or a lantern: Pendulum in rope.ts. However wildly the other end moves, it stays
# below that.

# How fast it falls, in m/s^2
const GRAVITY := 9.0
# How much of what the other end does gets to it, how the air holds it back, and how soon it's calm
const FOLLOWS := 0.45
const DRAG := 0.5
const CALM := 1.9
# The line gives a little: how hard it pulls back, how soon that's over, and how much of a jump gets to it
const PULL := 170.0
const PULL_CALM := 5.0
const PULL_FOLLOWS := 0.3
# How much a jerk on the line makes it swing, and how fast it gets over that
const JERK := 0.16
const JERK_CALM := 1.6
# How far to the side it gets at most, as a share of the line, and how much longer or shorter that gets
const WIDEST := 0.62
const GIVES := 0.35
# Steps a second, or slow frames would wind the spring up
const STEPS := 120.0

# From 0 to 1, how much it was just shaken
var shaken := 0.0
# How far it is off to the side in the end, in metres
var swung := Vector3.ZERO
# How far it is off to the side, how fast that changes, and the same for the end it hangs from
var _side := Vector2.ZERO
var _speed := Vector2.ZERO
var _is_new := true
var _top := Vector3.ZERO
var _top_speed := Vector3.ZERO
# How much longer the line is, and how fast that changes
var _longer := 0.0
var _stretching := 0.0


# Hangs still, wherever it is next
func reset() -> void: _is_new = true


# Where it is, about `length` metres below `from`
func update(from: Vector3, length: float, seconds: float) -> Vector3:
	if _is_new:
		_side = Vector2.ZERO
		_speed = Vector2.ZERO
		_top_speed = Vector3.ZERO
		_longer = 0.0
		_stretching = 0.0
		shaken = 0.0
	elif seconds > 0.0: _move((from - _top) / seconds, length, seconds)
	_is_new = false
	_top = from
	# Harder and harder to push, the further it is
	var line := length + _at_most(_longer, length * GIVES)
	var shown := _side.normalized() * _at_most(_side.length(), line * WIDEST)
	swung = Vector3(shown.x, 0.0, shown.y)
	return from + swung + Vector3.DOWN * sqrt(line * line - shown.length_squared())


# Closer and closer to `most`, but never there
static func _at_most(value: float, most: float) -> float: return value * most / sqrt(most * most + value * value)


func _move(now: Vector3, length: float, seconds: float) -> void:
	var change := now - _top_speed
	_top_speed = now
	_speed -= Vector2(change.x, change.z) * FOLLOWS + Vector2(now.x, now.z) * DRAG * seconds
	# Pulled up by a jump, or caught by the line after a landing: more of the way it was going already
	var jerk := maxf(0.0, change.y)
	_speed += (_speed.normalized() if _speed.length_squared() > 1e-4 else Vector2(0.6, 0.8)) * jerk * JERK
	shaken = minf(1.0, (shaken + jerk * 0.25) * exp(-JERK_CALM * seconds))
	_stretching += change.y * PULL_FOLLOWS
	var steps := maxi(1, ceili(seconds * STEPS))
	var step := seconds / steps
	var slower := exp(-CALM * step)
	var calmer := exp(-PULL_CALM * step)
	for i in steps:
		_speed = (_speed - _side * GRAVITY / length * step) * slower
		_side += _speed * step
		_stretching = (_stretching - _longer * PULL * step) * calmer
		_longer += _stretching * step
