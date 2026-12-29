class_name Takes
extends RefCounted
## Picks a way to do things: any of them, but never the same one twice in a row, and the same one on every screen.

## How long to stay with one way of doing something, in seconds. The others last as long as they're done.
const LENGTHS: Dictionary[StringName, Vector2] = {
	&"idle late": Vector2(4.5, 9),
	&"idle sun": Vector2(4.5, 9),
	&"idle rain": Vector2(4.5, 8),
	&"idle snow": Vector2(4.5, 9),
	&"idle blizzard": Vector2(4.5, 8),
	&"idle warm": Vector2(4.5, 10),
	&"idle warmLate": Vector2(4.5, 10),
	&"sit late": Vector2(4.5, 10),
	&"sit sun": Vector2(4.5, 10),
	&"sit rain": Vector2(4.5, 9),
	&"sit snow": Vector2(4.5, 10),
	&"sit blizzard": Vector2(4.5, 8),
	&"sit warm": Vector2(4.5, 11),
	&"sit warmLate": Vector2(4.5, 11),
	&"idle storm": Vector2(4.5, 8),
	&"idle hot": Vector2(4.5, 9),
	&"sit storm": Vector2(4.5, 8),
	&"sit hot": Vector2(4.5, 10),
	&"idle spring": Vector2(9, 13),
	&"sit spring": Vector2(9, 13),
	&"idle": Vector2(4.5, 9),
	&"crouch": Vector2(4.5, 9),
	&"fours": Vector2(5.5, 9),
	&"idle lamp": Vector2(4.5, 9),
	&"idle rod": Vector2(4.5, 9),
	&"idle stick": Vector2(4.5, 9),
	&"idle ball": Vector2(4.5, 9),
	&"idle carry": Vector2(4.5, 9),
	&"sit lamp": Vector2(4.5, 9),
	&"sit rod": Vector2(4.5, 9),
	&"sit stick": Vector2(4.5, 9),
	&"sit ball": Vector2(4.5, 9),
	&"sit carry": Vector2(4.5, 9),
	&"doze": Vector2(35, 70),
	&"doze sit": Vector2(35, 70),
	&"doze spring": Vector2(35, 70),
	&"doze springSit": Vector2(35, 70),
	&"hover": Vector2(6, 11),
	&"dance": Vector2(Dances.PHRASE, Dances.PHRASE * 1.6),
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
## For how long it has been doing it this way, in seconds, if it goes on for longer.
var since := 0.0

var _rounds: Dictionary[StringName, Rounds] = {}
var _tails: Dictionary[StringName, Rounds] = {}
## What the last `update` was asked for, and from when to when the answer stays the same.
var _action := &""
var _seed := 0
var _lasts := false
var _count := 0
var _starts := 0.0
var _ends := 0.0
## The same for `wag`, with what the tail does then and whether it does that the other way around.
var _tail_mood := &""
var _tail_seed := 0
var _tail_starts := 0.0
var _tail_ends := 0.0
var _tail_does := Callable()
var _tail_turns := false


## `seed_` is who does it. What goes on for longer changes with the `time`, in seconds, and what doesn't is the same until
## the `count` of how many times they did it changes.
func update(action: StringName, seed_: int, time: float, count: int) -> void:
	if action == _action and seed_ == _seed and (time >= _starts and time < _ends if _lasts else count == _count):
		if _lasts: since = time - _starts
		return
	var lasts := action in LENGTHS
	var rounds: Rounds = _rounds.get(action)
	if not rounds:
		var lengths := PackedFloat64Array()
		lengths.resize(Poses.ways_of(action).size())
		# One way after another
		lengths.fill(0.0 if lasts else 1.0)
		rounds = Rounds.new(lengths, LENGTHS.get(action, Vector2.ZERO))
		_rounds[action] = rounds
	rounds.at(seed_, time if lasts else float(count))
	style = rounds.which
	since = rounds.since if lasts else 0.0
	side = SIDES.get(action, 1 if rounds.chance < 0.5 else -1)
	_action = action
	_seed = seed_
	_lasts = lasts
	_count = count
	_starts = rounds.starts
	_ends = rounds.ends


## The way someone gets along on that walk, which is the same until they stop, and longer than that if they set off again at once.
func go(action: StringName, outing: Outing) -> void:
	style = outing.way(action)
	side = 1
	since = 0.0
	# Otherwise whoever stops soon would go on standing in the way they walked
	_action = &""


## What a tail does, on its own time, so that it doesn't always go with the same pose. Changes the pose. `beat` is what the
## tail moves to, which are its owner's steps while they walk.
func wag(mood: StringName, pose: Joints, seed_: int, time: float, beat: float, effort := 0.0) -> void:
	if mood != _tail_mood or seed_ != _tail_seed or time < _tail_starts or time >= _tail_ends:
		var rounds: Rounds = _tails.get(mood)
		if not rounds:
			var lengths := PackedFloat64Array()
			lengths.resize(Poses.TAILS[mood].size())
			rounds = Rounds.new(lengths, TAIL_LENGTHS)
			_tails[mood] = rounds
		rounds.at(seed_, time)
		_tail_mood = mood
		_tail_seed = seed_
		_tail_starts = rounds.starts
		_tail_ends = rounds.ends
		_tail_does = Poses.TAILS[mood][rounds.which]
		_tail_turns = rounds.chance >= 0.5
	_tail_does.call(pose, beat, effort)
	if not _tail_turns: return
	pose.tail_swing = -pose.tail_swing
	pose.tail_tip = -pose.tail_tip
