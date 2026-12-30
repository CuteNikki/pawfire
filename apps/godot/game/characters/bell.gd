class_name Bell
extends RefCounted
## The bell on a collar. It trails behind the body like a little pendulum.

## Where it hangs, and the middle of its shape, seen from there.
const AT := Vector3(0, 0.475, 0.158)
const MIDDLE := Vector3(0, -0.042, 0.016)
## The longest a step may be, in seconds.
const STEP := 1.0 / 60
## How firmly it follows, and how soon it stops swinging, also in water. How far it gets to the sides, ahead and back, in radians, and how
## much of its speed is left when something stops it. How hard a landing kicks it back, and someone who gets faster or slower, for each m/s.
const FIRM := 160.0
const SLOWS := 5.0
const SLOWS_WET := 24.0
const ASIDE := 0.8
const AHEAD := 0.7
const BACK := 0.05
const BOUNCES := 0.35
const LANDS := 1.1
const STOPS := 0.1
## How far it gives way to the ground when its owner lies on it, in metres.
const TUCK := 0.01
## How hard a new look nudges it, in radians per second.
const NUDGE := 4.0

## How fast it really swings, in radians per second, which is what's heard of it.
var speed := 0.0
## How far it hangs back, or ahead below 0, and to the side, in radians.
var back := 0.0
var aside := 0.0
var _back_speed := 0.0
var _aside_speed := 0.0


func nudge() -> void: _aside_speed += NUDGE


## Someone lands on their feet, that fast.
func land(drops: float, in_water: float) -> void: _back_speed -= drops * LANDS * (1.0 - in_water)


## `moves` is how fast its owner goes, `faster` by how much that's more than a moment ago, both in m/s, and `stride` how far their legs are.
func update(pose: Joints, stride: float, moves: float, faster: float, in_water: float, seconds: float) -> void:
	var to_aside := (pose.sway + pose.chest_sway) * -2.5 + (pose.twist + pose.chest_twist) * -0.8 + sin(stride) * minf(1.0, moves) * 0.25
	var to_back := pose.hop * -4.0 + (pose.lean + pose.chest_lean) * -0.5 * (1.0 - pose.bell_tuck) + faster * STOPS
	var before := Vector2(back, aside)
	var slows := lerpf(SLOWS, SLOWS_WET, in_water)
	# Those who can't be seen move seldom, and with steps that long it would swing more and more, and ring, all by itself
	var steps := ceili(seconds / STEP)
	var step := seconds / maxi(1, steps)
	for i in steps:
		_aside_speed += ((to_aside - aside) * FIRM - _aside_speed * slows) * step
		_back_speed += ((to_back - back) * FIRM - _back_speed * slows) * step
		aside += _aside_speed * step
		back += _back_speed * step
		# Backwards there is a chest in the way. Whatever stops it, it comes back from there.
		if absf(aside) > ASIDE:
			aside = signf(aside) * ASIDE
			_aside_speed *= -BOUNCES
		if back > BACK or back < -AHEAD:
			back = clampf(back, -AHEAD, BACK)
			_back_speed *= -BOUNCES
	speed = before.distance_to(Vector2(back, aside)) / seconds if seconds else 0.0
