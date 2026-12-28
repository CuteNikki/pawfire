class_name Change
extends RefCounted
## A pose turning into another one.

const LYING: Array[StringName] = [&"lie", &"lieLeft", &"lieBack", &"lieRight"]
const IN_THE_AIR: Array[StringName] = [&"hover", &"fly", &"soar", &"fall"]
const ROLL_SECONDS := 0.95
## How long paws take from behind the back or to there, in seconds, and from where on they are: how far arms are folded and back, in radians.
const AROUND_SECONDS := 0.75
const BEHIND_FOLD := 1.4
const BEHIND_SWING := 0.8

## Paws on the ground ahead and knees under the belly, halfway between standing or sitting and lying.
const ON_ALL_FOURS: Dictionary[StringName, float] = {
	&"left_arm": 0.35, &"right_arm": 0.35, &"left_arm_swing": -1.45, &"right_arm_swing": -1.45,
	&"left_leg": -0.95, &"right_leg": -0.95,
}
## Feeling for the ground behind it.
const DOWN_TO_SIT: Dictionary[StringName, float] = {&"lean": 0.3, &"left_arm_swing": 0.7, &"right_arm_swing": 0.7, &"nod": -0.15}
## The same right after a pat, when there's still a head ahead of it.
const DOWN_BESIDE_A_HEAD: Dictionary[StringName, float] = {&"lean": -0.1, &"left_arm_swing": 0.7, &"right_arm_swing": 0.7, &"nod": 0.1}
## Leaning ahead to get its weight over its feet.
const UP_FROM_SITTING: Dictionary[StringName, float] = {&"lean": 0.55, &"left_arm_swing": -1.0, &"right_arm_swing": -1.0, &"nod": -0.35}
## Getting from one posture into another: how long it takes, in seconds, and what the limbs do on the way.
static var WAYS := {
	"up sit": [0.6, DOWN_TO_SIT],
	"sit up": [0.6, UP_FROM_SITTING],
	"up down": [0.95, ON_ALL_FOURS],
	"down up": [0.95, ON_ALL_FOURS],
	"sit down": [0.9, ON_ALL_FOURS],
	"down sit": [0.95, ON_ALL_FOURS],
}

## The same onto its left side, whether it sleeps there or not: pushing off the ground with the right paws.
const LEFT_SWING: Dictionary[StringName, float] = {&"right_arm": 0.35, &"right_arm_swing": -1.35, &"right_leg": -0.75, &"left_arm": 0.3, &"left_arm_swing": -1.9}
const LEFT_TUCK: Dictionary[StringName, float] = {&"right_arm": 0.7, &"right_arm_swing": -0.9, &"left_leg": -0.7, &"right_leg": -1.05}
## Falling open, once the tail is out from under it.
const BACK_SWING: Dictionary[StringName, float] = {&"right_arm": 1.5, &"right_arm_swing": -0.5, &"right_leg": -0.2, &"left_leg": -0.8, &"tail_lift": -1.45}
const BACK_TUCK: Dictionary[StringName, float] = {&"left_arm": 0.5, &"left_arm_swing": -1.2, &"left_leg": -1.25, &"right_leg": -1.05, &"leg_spread": 0.45, &"tail_lift": -1.45}
## Reaching across the chest.
const RIGHT_SWING: Dictionary[StringName, float] = {&"left_arm": -0.55, &"left_arm_swing": -1.5, &"left_leg": -1.35, &"right_arm": 0.3, &"right_arm_swing": -1.9}
const RIGHT_TUCK: Dictionary[StringName, float] = {&"left_arm": -0.3, &"left_arm_swing": -1.7, &"left_leg": -1.2, &"right_leg": -0.7}
## Putting the paws down on the other side.
const BELLY_SWING: Dictionary[StringName, float] = {&"left_arm": 0.5, &"left_arm_swing": -1.5, &"left_leg": -1.1, &"right_arm": 0.5, &"right_arm_swing": -1.6}
const BELLY_TUCK: Dictionary[StringName, float] = {&"left_arm": 0.9, &"left_arm_swing": -1.5, &"left_leg": -0.5, &"right_leg": -0.4}
## What the limbs do on the way onto each side. Cats roll over their left shoulder: the lower arm gets out of the way, and
## the upper arm and leg swing over and pull the body along. First that swing, and then everything pulled in halfway.
static var ROLLS := {
	&"lieLeft": [LEFT_SWING, LEFT_TUCK],
	&"lieBack": [BACK_SWING, BACK_TUCK],
	&"lieRight": [RIGHT_SWING, RIGHT_TUCK],
	&"sleep": [LEFT_SWING, LEFT_TUCK],
	&"lie": [BELLY_SWING, BELLY_TUCK],
}

## The side it's rolling over onto, if that's what it does.
var onto := &""
## How far it is, from 0 to 1.
var progress := 0.0

var _time := 0.0
var _seconds := 0.0
var _halfway: Dictionary[StringName, float] = {}
var _from: Joints
var _after: StringName
var _pose := Joints.new()
var _takes_its_time := false
var _steps_home := false


## How far a paw has to reach for something for that to take longer to end, and how long that takes whoever jumps then, in seconds.
const IS_OUT := 0.3
const JUMPS_WITH_PAW_OUT := 0.3

## How long it takes at the end of a walk until both feet are next to each other, in seconds, until when the first one is there and from
## when the other one follows, as shares of that, and how high they're lifted for it, in metres, and how far their knees fold, in radians.
const HOME_SECONDS := 0.42
const FIRST_FOOT := 0.55
const OTHER_FOOT := 0.4
const HOME_LIFT := 0.025
const HOME_KNEE := 0.3
## How far a foot is away to be lifted that high, in radians, and how much of a lift, in metres, a radian behind its owner counts for.
const FAR_STEP := 0.4
const BEHIND_LIFTS := 0.05


## Whether a paw is behind its back, from where it takes a while to get around the body.
static func _is_behind(joints: Joints) -> bool:
	return (joints.left_elbow > BEHIND_FOLD and joints.left_arm_swing > BEHIND_SWING) or (joints.right_elbow > BEHIND_FOLD and joints.right_arm_swing > BEHIND_SWING)


static func posture_of(action: StringName) -> String:
	if action == &"sit": return "sit"
	return "down" if action in LYING or action == &"sleep" else "up"


func _init(from: Joints, before: StringName, after: StringName) -> void:
	_from = Joints.new().copy(from)
	_after = after
	var was := posture_of(before)
	var is_now := posture_of(after)
	var way: Array = WAYS.get(was + " " + is_now, [])
	# A paw that's far out has a long way back
	var is_out := maxf(from.left_reach, from.right_reach) > IS_OUT
	if was == "down" and is_now == "down" and before != after:
		onto = after
		_seconds = ROLL_SECONDS
	elif after == &"jump": _seconds = 0.4 if before == &"jump" else (JUMPS_WITH_PAW_OUT if is_out else 0.17)
	# Air is soft
	elif after in IN_THE_AIR: _seconds = 0.5
	# Whoever walks off doesn't take their time
	elif after == &"walk" or after == &"run": _seconds = 0.28 if was == "up" and not is_out else 0.4
	elif way:
		_seconds = way[0]
		_halfway = way[1] if before != &"pat" or is_now != "sit" else DOWN_BESIDE_A_HEAD
	else: _seconds = 0.55 if before == after or is_out else 0.32
	_steps_home = (before == &"walk" or before == &"run") and is_now == "up" and after not in IN_THE_AIR and after not in [&"jump", &"walk", &"run"]
	if _steps_home: _seconds = HOME_SECONDS
	_takes_its_time = was != "down" and is_now != "down" and after not in IN_THE_AIR and after not in [&"jump", &"walk", &"run"]


## The pose `seconds` later, on the way to `to`.
func update(to: Joints, seconds: float) -> Joints:
	if not _time and _takes_its_time and _is_behind(_from) != _is_behind(to): _seconds = maxf(_seconds, AROUND_SECONDS)
	_time += seconds
	progress = minf(1.0, _time / _seconds)
	_pose.copy(_from)
	if onto: return _roll_over(to)
	var gone := Poses.smooth(0.0, 1.0, progress)
	_pose.blend(to, gone, gone)
	if _steps_home: _step_home(to)
	if _halfway: _pose.lean_to(_halfway, Poses.during(0.0, 1.0, progress) * 0.9)
	# From its back or side it turns onto its belly first, and half around always the same way
	_pose.roll = _from.roll + RemoteMotion.turn(_from.roll, to.roll) * Poses.smooth(0.0, 0.65, progress)
	if _from.rest > 0.5 and posture_of(_after) != "down":
		_pose.lean += (_from.lean - to.lean) * (gone - Poses.smooth(0.2, 1.0, progress))
	# On the ground all the way, wherever its weight is
	if to.rest > _from.rest:
		var down := Poses.smooth(0.0, 0.2, progress)
		_pose.rest = down * to.rest + _from.rest * (1.0 - down)
	else: _pose.rest = _from.rest + (to.rest - _from.rest) * Poses.smooth(0.8, 1.0, progress)
	return _pose


## Feet don't slide to where they stand, but step there: first the one that's in the air or behind, and then the other one.
func _step_home(to: Joints) -> void:
	var left_first := _from.left_lift + _from.left_leg * BEHIND_LIFTS > _from.right_lift + _from.right_leg * BEHIND_LIFTS
	for is_left: bool in [true, false]:
		var is_first := is_left == left_first
		var gone := Poses.smooth(0.0, FIRST_FOOT, progress) if is_first else Poses.smooth(OTHER_FOOT, 1.0, progress)
		var up := sin(gone * PI) * minf(1.0, absf(_from.left_leg if is_left else _from.right_leg) / FAR_STEP)
		_pose.leg_between(is_left, _from, to, gone)
		if is_left:
			_pose.left_lift += up * HOME_LIFT
			_pose.left_knee += up * HOME_KNEE
		else:
			_pose.right_lift += up * HOME_LIFT
			_pose.right_knee += up * HOME_KNEE


## Rolling over from one pose into the next.
func _roll_over(to: Joints) -> Joints:
	var time := progress
	var settle := Poses.smooth(0.3, 0.95, time)
	_pose.blend(to, settle, settle)
	_pose.lean_to(ROLLS[onto][0], Poses.during(0.0, 0.62, time))
	_pose.lean_to(ROLLS[onto][1], Poses.during(0.3, 0.9, time))
	# Always the same way around. First a little back to get going, and at the end a little too far.
	var around := fposmod(_from.roll - to.roll, TAU)
	# Not all the way around when it's on that side already
	var way := 0.0 if around > PI * 1.9 else around
	_pose.roll = _from.roll - way * Poses.smooth(0.12, 0.8, time) + Poses.during(0.0, 0.3, time) * 0.13 - Poses.during(0.68, 1.0, time) * 0.12
	# The head goes first, and the tail keeps the balance, on the side where there's no ground
	_pose.look_turn -= Poses.during(0.0, 0.6, time) * 0.5
	_pose.tail_roll += Poses.during(0.1, 0.55, time) * (-0.7 if onto == &"lie" else 0.7)
	_pose.squash += Poses.during(0.72, 1.0, time) * -0.05
	return _pose
