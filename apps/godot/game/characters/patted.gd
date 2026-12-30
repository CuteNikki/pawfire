class_name Patted
extends RefCounted
## What a paw does to whoever it pats: they lean into it, and still enjoy it for a moment once it's gone. How far that goes is in `Pats`.

## How long someone still enjoys a paw on their head once it's gone, in seconds.
const LASTS := 0.25
## From how far apart on two paws come from different sides, in radians.
const ANOTHER_WAY := 0.3

## How far it bows for that, from 0 to 1.
var bowed := 0.0
## And how much of that to one side, which is nothing between two.
var aside := 1.0
## Seconds since there was a paw on its head, one on its way, and two from different sides. And where the last one came from, to its left.
var _touched := INF
var _offered := INF
var _between := INF
var _from := 0.0


## Someone who is that far to its left, in radians, reaches for its head, and `touches` it.
func offer(way: float, touches: bool) -> void:
	if is_offered() and absf(angle_difference(way, _from)) > ANOTHER_WAY: _between = 0.0
	_offered = 0.0
	if touches: _touched = 0.0
	_from = way


func go_on(seconds: float) -> void:
	_touched += seconds
	_offered += seconds
	_between += seconds


func is_touched() -> bool: return _touched < LASTS
func is_offered() -> bool: return _offered < LASTS
## Whether two pat it from different sides. Then it leans to neither of them, as everyone would see something else.
func is_between_two() -> bool: return _between < LASTS


## Gets closer to bowing so far, from 0 to 1.
func go_down(to: float, seconds: float) -> void:
	bowed = move_toward(bowed, to, seconds / Pats.BOWS_FOR)
	aside = move_toward(aside, float(not is_between_two()), seconds / Pats.BOWS_FOR)


## On its feet or its seat. Changes the pose.
func bow(pose: Joints, time: float, sits: bool) -> void: Pats.bow(pose, _from, time, sits, smoothstep(0.0, 1.0, bowed), smoothstep(0.0, 1.0, aside))
## And while it lies there. Changes the pose.
func enjoy(pose: Joints, time: float) -> void: Poses.enjoy(pose, time, _from, smoothstep(0.0, 1.0, bowed))
