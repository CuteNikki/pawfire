class_name Scoots
extends RefCounted
## Turning around while sitting or lying, which nobody does like a hand on a clock: they push themselves around with their paws, a bit at a
## time. Everyone else only sees how fast they turn, so that alone says what their body does, and it looks the same on every screen.

## How far one push takes someone at most, in radians, and how long a push of so far takes, for those who sit and those who lie.
const SITS := Vector2(PI / 3.0, 0.36)
const LIES := Vector2(PI / 4.0, 0.42)
## A push that isn't as far takes this share of the time at least, and between two of them it takes a moment, in seconds.
const SHORTEST := 0.5
const BETWEEN := 0.06
## From this far on, in radians, it's worth a push of its own.
const WORTH := 0.02
## How fast someone turns in the middle of a push, in radians a second, and how much slower they can be for it to count as nothing.
const FASTEST := 4.4
const SLOWEST := 0.25
## How far up it gets what someone sits on, in metres.
const LIFTS := 0.03
## An arm counts as being up between these, in radians.
const UP := Vector2(1.0, 1.7)

## The push that's on: from where and by how much it goes, in radians, how long it takes and for how long it has been on, in seconds.
var _from := 0.0
var _by := 0.0
var _lasts := 0.0
var _time := 0.0


## Whether someone is in the middle of a push.
func is_on() -> bool: return _lasts > 0.0


func stop() -> void: _lasts = 0.0


## Where someone faces `seconds` later, on their way from `yaw` to `to`.
func turn(yaw: float, to: float, seconds: float, lies: bool) -> float:
	if not is_on():
		var left := angle_difference(yaw, to)
		if absf(left) < WORTH: return to
		var most := LIES if lies else SITS
		# In as many pushes as it takes, all of them just as far
		_by = left / maxf(1.0, ceilf(absf(left) / most.x - WORTH))
		_from = yaw
		_lasts = most.y * lerpf(SHORTEST, 1.0, minf(1.0, absf(_by) / most.x))
		_time = 0.0
	_time += seconds
	var now := _from + _by * smoothstep(0.0, 1.0, minf(1.0, _time / _lasts))
	if _time >= _lasts + BETWEEN: _lasts = 0.0
	return now


## How much someone pushes who turns that fast, from 0 to 1.
static func push(turning: float) -> float: return smoothstep(SLOWEST, FASTEST, absf(turning))


## Whoever sits leans onto one paw behind them, on the side they turn to, and swings what they sit on, their feet and the other arm around to
## it. `turning` is how fast they turn, to their left above 0. Changes the pose.
static func sit(pose: Joints, turning: float, much: float) -> void:
	var way := signf(turning)
	var left := maxf(0.0, way)
	var right := maxf(0.0, -way)
	pose.look_turn += way * 0.62 * much
	pose.chest_twist += way * 0.3 * much
	pose.sway -= way * 0.24 * much
	pose.tilt += way * 0.12 * much
	pose.lean -= 0.12 * much
	# The foot on that side goes first
	pose.left_leg -= (0.12 + 0.2 * left) * much
	pose.right_leg -= (0.12 + 0.2 * right) * much
	pose.left_leg_out += way * 0.24 * much
	pose.right_leg_out -= way * 0.24 * much
	pose.squash += 0.04 * much
	_arm(pose, true, lerpf(0.75, 0.42, left), lerpf(-0.55, 0.62, left), much)
	_arm(pose, false, lerpf(0.75, 0.42, right), lerpf(-0.55, 0.62, right), much)


## Whoever lies crawls around their belly, or wriggles around on their back or side. `yaw` is where they face. Changes the pose.
static func lie(pose: Joints, turning: float, yaw: float, much: float) -> void:
	var way := signf(turning)
	# Paws and feet by turns, one round for each push
	var step := yaw * TAU / LIES.x
	var on_belly := maxf(0.0, cos(pose.roll))
	pose.chest_twist += way * 0.12 * much
	pose.chest_sway -= way * 0.24 * much
	pose.look_turn += way * 0.3 * much * on_belly
	pose.left_arm_swing += sin(step) * 0.35 * much * on_belly
	pose.right_arm_swing -= sin(step) * 0.35 * much * on_belly
	pose.left_leg += (0.12 + 0.2 * sin(step + PI / 2.0)) * much
	pose.right_leg += (0.12 - 0.2 * sin(step + PI / 2.0)) * much
	pose.left_knee += 0.4 * maxf(0.0, sin(step)) * much
	pose.right_knee += 0.4 * maxf(0.0, -sin(step)) * much


# A paw at its own head or up in the air stays there
static func _arm(pose: Joints, is_left: bool, out: float, back: float, much: float) -> void:
	if is_left:
		much *= (1.0 - pose.left_head) * (1.0 - smoothstep(UP.x, UP.y, pose.left_arm))
		pose.left_arm = lerpf(pose.left_arm, out, much)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, back, much)
		pose.left_elbow = lerpf(pose.left_elbow, 0.0, much)
	else:
		much *= (1.0 - pose.right_head) * (1.0 - smoothstep(UP.x, UP.y, pose.right_arm))
		pose.right_arm = lerpf(pose.right_arm, out, much)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, back, much)
		pose.right_elbow = lerpf(pose.right_elbow, 0.0, much)
