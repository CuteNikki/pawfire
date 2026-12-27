class_name Takes
extends RefCounted
## Picks a way to do things: any of them, but never the same one twice in a row, and the same one on every screen.

## How long to stay with one way of doing something, in seconds. The others last as long as they're done.
const LENGTHS: Dictionary[StringName, Vector2] = {
	&"idle": Vector2(4, 9),
	&"walk": Vector2(4, 9),
	&"run": Vector2(4, 8),
	&"hover": Vector2(6, 11),
	&"fly": Vector2(5, 9),
	&"soar": Vector2(6, 11),
	&"dance": Vector2(2.8, 4.8),
	&"sit": Vector2(5, 10),
	&"openArms": Vector2(5, 9),
	&"lie": Vector2(6, 12),
	&"lieLeft": Vector2(6, 12),
	&"lieBack": Vector2(6, 12),
	&"lieRight": Vector2(6, 12),
	&"sleep": Vector2(14, 26),
}
## What isn't up to chance: which side a cat lies on is the same for everyone who sees it, and hugs have to fit.
const SIDES: Dictionary[StringName, int] = {&"lieLeft": 1, &"lieRight": -1, &"sleep": 1, &"hug": 1}
## How long a tail stays with one thing, in seconds.
const TAIL_LENGTHS := Vector2(4, 9)

var style := 0
## 1 as described, -1 mirrored.
var side := 1

var _rounds: Dictionary[StringName, Rounds] = {}
var _tails: Dictionary[StringName, Rounds] = {}


## `seed_` is who does it. What goes on for longer changes with the `time`, in seconds, and what doesn't is the same until
## the `count` of how many times they did it changes.
func update(action: StringName, seed_: int, time: float, count: int) -> void:
	var lasts := action in LENGTHS
	var rounds: Rounds = _rounds.get(action)
	if not rounds:
		var lengths := PackedFloat64Array()
		lengths.resize(Poses.POSES[action].size())
		# One way after another
		lengths.fill(0.0 if lasts else 1.0)
		rounds = Rounds.new(lengths, LENGTHS.get(action, Vector2.ZERO))
		_rounds[action] = rounds
	rounds.at(seed_, time if lasts else float(count))
	style = rounds.which
	side = SIDES.get(action, 1 if rounds.chance < 0.5 else -1)


## What a tail does, on its own time, so that it doesn't always go with the same pose. Changes the pose. `beat` is what the
## tail moves to, which are its owner's steps while they walk.
func wag(mood: StringName, pose: Joints, seed_: int, time: float, beat: float, effort := 0.0) -> void:
	var rounds: Rounds = _tails.get(mood)
	if not rounds:
		var lengths := PackedFloat64Array()
		lengths.resize(Poses.TAILS[mood].size())
		rounds = Rounds.new(lengths, TAIL_LENGTHS)
		_tails[mood] = rounds
	rounds.at(seed_, time)
	Poses.TAILS[mood][rounds.which].call(pose, beat, effort)
	if rounds.chance < 0.5: return
	pose.tail_swing = -pose.tail_swing
	pose.tail_tip = -pose.tail_tip
