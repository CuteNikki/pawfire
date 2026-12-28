class_name Thinking
extends RefCounted
## What someone does while they type: they think about what to say. There are several ways to, and whoever takes long goes on to
## another one. Which one it is only depends on who it is and on the clock, as in `Rounds`, so everyone sees the same.

## How long it takes to begin and to stop, in seconds, so that a single second of typing is no start either.
const BEGINS := 0.8
const ENDS := 0.42
## How long it takes to get from one way to the next, in seconds, which share of that the last one takes to end and the next one to
## begin, and for how long someone does the same, in seconds.
const CHANGES := 1.1
const LETS_GO := 0.7
const STAYS := 13.0
const LONGER := Vector2(0.0, 4.0)
## Whoever goes on typing within so many seconds goes on with the same.
const AGAIN := 8.0

## The ways to for each place and for the paws that are free. Those with only one of them use that one for what the right paw does, and
## those that say `still` have none. Lying down goes by the name of the emote.
static var WAYS: Dictionary[StringName, Array] = {
	&"idle": [_ponders, _rocks, _scratches, _wonders, _waits, _counts, _draws, _looks_forward, _hums],
	&"idle right": [_ponders, _scratches, _wonders, _waits_with_paw, _draws_with_paw],
	&"idle left": [_ponders, _scratches, _wonders, _waits_with_paw, _draws_with_paw],
	&"idle still": [_taps_foot, _sways, _draws_with_foot, _tiptoes],
	&"sit": [_props, _swings, _rests, _hugs_knees, _doodles, _counts_seated, _scratches_seated],
	&"sit right": [_rests, _doodles, _scratches_seated],
	&"sit left": [_rests, _doodles, _scratches_seated],
	&"sit still": [_swings_feet, _looks_about, _bobs],
	&"swim": [_props_on_ring, _drums_on_ring, _rests_on_ring],
	&"swim still": [_looks_about, _bobs, _gazes],
	&"lie": [_props_lying, _kicks_lying, _doodles_lying],
	&"lieLeft": [_taps_on_side, _kicks_on_side, _looks_on_side],
	&"lieRight": [_taps_on_side, _kicks_on_side, _looks_on_side],
	&"lieBack": [_drums_on_belly, _counts_in_the_air, _swings_on_back],
}
## Those that always use the same paw, as the other one is taken or below them. All others use either.
const WITH_RIGHT: Array[StringName] = [&"idle right", &"sit right", &"lieLeft"]
const WITH_LEFT: Array[StringName] = [&"idle left", &"sit left", &"lieRight"]

## What the face does meanwhile, over and over. It looks up now and then, as if the word was up there.
static var PONDERS: Array[Expressions.Beat] = [
	_beat(&"open", &"smile", 1.7, 0.0, 0.0, 0.06), _beat(&"up", &"pout", 1.5, 0.12, 0.03, -0.1), _beat(&"open", &"pout", 1.2, 0.0, 0.0, 0.04),
	_beat(&"up", &"oh", 1.1, -0.12, 0.0, -0.1), _beat(&"open", &"smile", 1.3, 0.0, 0.05, 0.05),
]
static var GLAD: Array[Expressions.Beat] = [
	_beat(&"happy", &"smile", 1.8), _beat(&"up", &"smile", 1.4, 0.15, 0.0, -0.1), _beat(&"happy", &"grin", 1.6), _beat(&"open", &"smile", 1.5, -0.12),
]
static var PUZZLED: Array[Expressions.Beat] = [
	_beat(&"up", &"pout", 1.8, 0.1, 0.0, -0.06), _beat(&"squeezed", &"pout", 0.9), _beat(&"open", &"oh", 1.1), _beat(&"left", &"pout", 1.3, 0.12),
]
static var LOOKS_UP: Array[Expressions.Beat] = [
	_beat(&"up", &"smile", 2.2, 0.1, 0.0, -0.12), _beat(&"up", &"oh", 1.2, -0.12, 0.0, -0.12), _beat(&"cozy", &"smile", 1.6, 0.0, 0.0, -0.04),
]
static var LOOKS_DOWN: Array[Expressions.Beat] = [
	_beat(&"open", &"smile", 2.0, 0.0, 0.0, 0.16), _beat(&"cozy", &"smile", 1.6, 0.0, 0.0, 0.12), _beat(&"open", &"pout", 1.4, 0.0, 0.0, 0.18),
]
static var WAITS: Array[Expressions.Beat] = [
	_beat(&"open", &"pout", 1.6), _beat(&"left", &"pout", 1.3, 0.2), _beat(&"up", &"pout", 1.4, 0.0, 0.0, -0.1), _beat(&"right", &"smile", 1.3, -0.2),
]
## All others ponder.
static var FACES: Dictionary[StringName, Array] = {
	&"_rocks": GLAD, &"_looks_forward": GLAD, &"_hums": GLAD, &"_counts": LOOKS_DOWN, &"_draws": LOOKS_DOWN, &"_scratches": PUZZLED, &"_wonders": LOOKS_UP,
	&"_waits": WAITS, &"_waits_with_paw": WAITS, &"_taps_foot": WAITS, &"_draws_with_paw": LOOKS_DOWN, &"_draws_with_foot": LOOKS_DOWN, &"_sways": GLAD,
	&"_tiptoes": LOOKS_UP, &"_swings": GLAD, &"_doodles": LOOKS_DOWN, &"_counts_seated": LOOKS_DOWN, &"_scratches_seated": PUZZLED, &"_swings_feet": LOOKS_UP,
	&"_bobs": GLAD, &"_gazes": LOOKS_UP, &"_props": LOOKS_UP, &"_drums_on_ring": GLAD, &"_kicks_lying": GLAD, &"_doodles_lying": LOOKS_DOWN, &"_counts_in_the_air": GLAD, &"_swings_on_back": LOOKS_UP,
}

## How much of it there is, from 0 to 1.
var whole := 0.0

static var _its := Joints.new()
static var _before := Joints.new()
static var _between := Joints.new()

var _kind := &""
var _rounds: Rounds
var _round := 0
# When it was last on something to think about
var _thought := -INF
var _time := 0.0
var _now := Thought.new()
var _last := Thought.new()
# How far it is from the last one to the one that's on, from 0 to 1
var _changed := 1.0


## Which way it is, with which paw, and when that began.
class Thought:
	var does := Callable()
	var side := 1
	var began := 0.0

	func play(pose: Joints, time: float) -> void:
		if side < 0: pose.mirror()
		does.call(pose, time - began)
		if side < 0: pose.mirror()


static func _beat(eyes: StringName, mouth: StringName, seconds: float, turn := 0.0, tilt := 0.0, nod := 0.0) -> Expressions.Beat:
	return Expressions.Beat.new(eyes, mouth, seconds, turn, tilt, nod)


## `kind` is one of `WAYS`, or nothing for someone who doesn't type or has something else to do. `time` is the shared clock.
func update(seconds: float, kind: StringName, seed_: int, time: float) -> void:
	var was_on := is_on()
	whole = move_toward(whole, float(kind != &""), seconds / (BEGINS if kind else ENDS))
	_changed = minf(1.0, _changed + seconds / CHANGES)
	# Changes with every update, unless there was none or it had nothing to do
	var has_stopped := _time != _thought
	_time = time
	if not kind: return
	var is_other := kind != _kind
	# Getting up or lying down takes care of itself
	var stays := was_on and _posture_of(kind) == _posture_of(_kind)
	if is_other:
		_kind = kind
		var lengths := PackedFloat64Array()
		lengths.resize(WAYS[kind].size())
		lengths.fill(STAYS)
		_rounds = Rounds.new(lengths, LONGER)
	_rounds.at(seed_, time)
	if is_other or (_rounds.count != _round and (not has_stopped or time - _thought > AGAIN)): _go_on(stays)
	_round = _rounds.count
	_thought = time


# With the next way
func _go_on(from_the_last: bool) -> void:
	var kept := _last
	_last = _now
	_now = kept
	_now.does = WAYS[_kind][_rounds.which]
	_now.began = _time - _rounds.since
	_now.side = 1 if _rounds.chance < 0.5 else -1
	if _kind in WITH_RIGHT: _now.side = 1
	elif _kind in WITH_LEFT: _now.side = -1
	_changed = 0.0 if from_the_last else 1.0


static func _posture_of(kind: StringName) -> String: return kind.get_slice(" ", 0)


func is_on() -> bool: return whole > 0.0


func play(pose: Joints) -> void:
	_its.copy(pose)
	_now.play(_its, _time)
	if _changed < 1.0:
		# Down from where the paws were and up again to where they go, as there's a head or a belly in between
		_before.copy(pose)
		_last.play(_before, _time)
		var stays := 1.0 - smoothstep(0.0, LETS_GO, _changed)
		var comes := smoothstep(1.0 - LETS_GO, 1.0, _changed)
		_between.copy(pose)
		_between.blend(_before, stays, stays)
		_between.blend(_its, comes, comes)
		_its.copy(_between)
	var share := smoothstep(0.0, 1.0, whole)
	pose.blend(_its, share, share)


## The face by now.
func face() -> Expressions.Beat:
	var beats: Array = FACES.get(_now.does.get_method(), PONDERS)
	var last := 0.0
	for beat: Expressions.Beat in beats: last += beat.seconds
	var left := fposmod(_time - _now.began, last)
	for beat: Expressions.Beat in beats:
		left -= beat.seconds
		if left < 0.0: return beat
	return beats[0]


# Standing

# A paw at the chin, the other one on the hip, and the weight on one leg: also to be seen from behind
static func _ponders(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.CHIN + _bouts(time, 1.2, 4.4) * absf(sin(time * 8.0)) * 0.1)
	_put_on_hip(pose)
	pose.sway = 0.07
	pose.shift = 0.03
	pose.chest_sway = -0.13
	pose.chest_twist = 0.08
	pose.tilt = 0.15 + sin(time * 0.9) * 0.02
	pose.nod = 0.0
	pose.head_turn = 0.0


# Both paws behind the back, and back and forth on its feet
static func _rocks(pose: Joints, time: float) -> void:
	_put_behind(pose)
	_rock(pose, time)


static func _scratches(pose: Joints, time: float) -> void:
	_scratch(pose, time)
	pose.left_arm = 0.62
	pose.left_elbow = 0.5
	pose.left_elbow_way = Poses.ELBOW_DOWN * 0.3
	pose.sway = -0.05
	pose.shift = -0.02


# Taps at its cheek and looks up, with the other arm across its belly
static func _wonders(pose: Joints, time: float) -> void:
	_tap_cheek(pose, time)
	pose.sway = 0.04
	pose.chest_lean = -0.08
	pose.nod = -0.1
	pose.left_leg = -0.12


# Arms folded, and a foot that can't wait
static func _waits(pose: Joints, time: float) -> void:
	_fold_arms(pose)
	pose.chest_lean = -0.06
	_tap_foot(pose, time)


# Counts what there is to say on its paws
static func _counts(pose: Joints, time: float) -> void:
	_count(pose, time)
	pose.sway = 0.03
	pose.shift = 0.015


# A foot that draws in the ground, and both paws behind the back
static func _draws(pose: Joints, time: float) -> void:
	_put_behind(pose)
	_draw_with_foot(pose, time)


# Can't wait to say it: up and down on its toes, with its paws together
static func _looks_forward(pose: Joints, time: float) -> void:
	var up := absf(sin(time * 4.6))
	pose.left_arm = 0.64
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -0.7
	pose.right_arm_swing = pose.left_arm_swing
	pose.left_elbow = 1.69
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = -0.98
	pose.right_elbow_way = pose.left_elbow_way
	pose.stretch = 0.15
	pose.hop = up * 0.03
	pose.squash = up * 0.03
	pose.tilt = sin(time * 2.3) * 0.12
	pose.sway = sin(time * 2.3) * 0.04
	pose.tail_wag = sin(time * 9.2) * 0.35
	pose.tail_lift = 0.1


# A little song while it looks for the words, from one side to the other, with its forearms along
static func _hums(pose: Joints, time: float) -> void:
	var beat := sin(time * 2.8)
	pose.left_arm = 0.75
	pose.right_arm = 0.75
	pose.left_arm_swing = 0.1 - beat * 0.3
	pose.right_arm_swing = 0.1 + beat * 0.3
	pose.left_elbow = 1.6 + beat * 0.25
	pose.right_elbow = 1.6 - beat * 0.25
	pose.left_elbow_way = 0.35
	pose.right_elbow_way = pose.left_elbow_way
	pose.sway = beat * 0.07
	pose.shift = beat * 0.03
	pose.chest_sway = beat * -0.08
	pose.tilt = beat * 0.13
	pose.right_leg = maxf(0.0, beat) * -0.14
	pose.left_leg = maxf(0.0, -beat) * -0.14
	pose.tail_wag = sin(time * 2.8 - 0.8) * 0.4


# Standing, with something in the other paw

static func _waits_with_paw(pose: Joints, time: float) -> void:
	pose.right_arm = 1.2
	pose.right_arm_swing = 0.1
	pose.right_elbow = 1.92
	pose.right_elbow_way = Poses.ELBOW_DOWN * 0.25
	pose.stretch = 0.35
	_tap_foot(pose, time)


static func _draws_with_paw(pose: Joints, time: float) -> void:
	pose.right_arm = 0.71
	pose.right_arm_swing = 1.2
	pose.right_elbow = 1.69
	pose.right_elbow_way = -1.29
	_draw_with_foot(pose, time)


# Standing, with no paw free

static func _taps_foot(pose: Joints, time: float) -> void: _tap_foot(pose, time)


static func _draws_with_foot(pose: Joints, time: float) -> void: _draw_with_foot(pose, time)


static func _tiptoes(pose: Joints, time: float) -> void: _rock(pose, time)


static func _sways(pose: Joints, time: float) -> void:
	var beat := sin(time * 2.2)
	pose.sway = beat * 0.07
	pose.shift = beat * 0.03
	pose.chest_sway = beat * -0.06
	pose.tilt = beat * 0.14
	pose.right_leg = maxf(0.0, beat) * -0.16
	pose.left_leg = maxf(0.0, -beat) * -0.16
	pose.tail_wag = sin(time * 2.2 - 0.8) * 0.35


# Sitting

# Its head in both paws
static func _props(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 1.0, 1.0, Fidgets.CHEEK)
	pose.lean = 0.06
	pose.chest_lean = 0.12
	pose.nod = -0.12
	pose.tilt = sin(time * 1.1) * 0.12


# Leans back on its paws and lets its legs swing
static func _swings(pose: Joints, time: float) -> void:
	pose.lean = -0.2
	pose.left_arm = 0.55
	pose.right_arm = 0.55
	pose.left_arm_swing = 0.7
	pose.right_arm_swing = 0.7
	pose.nod = -0.04
	pose.tilt = sin(time * 1.6) * 0.1
	_swing_legs(pose, time, -1.3)


static func _rests(pose: Joints, time: float) -> void:
	_tap_cheek(pose, time)
	pose.chest_lean = 0.06
	pose.tilt = 0.2


static func _hugs_knees(pose: Joints, time: float) -> void:
	# Not on an edge, where they hang down
	if pose.dangle > 0.0:
		_swings(pose, time)
		return
	var rock := sin(time * 1.9)
	pose.leg_spread = 0.08
	pose.left_leg = -1.85
	pose.right_leg = -1.85
	pose.left_arm = 0.34
	pose.right_arm = 0.34
	pose.left_arm_swing = -1.1
	pose.right_arm_swing = -1.1
	pose.left_elbow = 0.5
	pose.right_elbow = 0.5
	pose.left_elbow_way = -1.2
	pose.right_elbow_way = -1.2
	pose.stretch = 0.2
	pose.lean = 0.02 + rock * 0.07
	pose.nod = 0.03 - rock * 0.03
	pose.tilt = sin(time * 0.95) * 0.1


# Draws on the ground beside it
static func _doodles(pose: Joints, time: float) -> void:
	pose.right_arm = 0.75 + sin(time * 2.9) * 0.12
	pose.right_arm_swing = -0.45 + cos(time * 2.9) * 0.22
	pose.right_elbow = 0.35
	pose.right_elbow_way = Poses.ELBOW_DOWN * 0.4
	pose.chest_sway = 0.14
	pose.chest_twist = -0.2
	pose.tilt = 0.1
	pose.look_turn -= 0.25


static func _counts_seated(pose: Joints, time: float) -> void: _count(pose, time)


static func _scratches_seated(pose: Joints, time: float) -> void: _scratch(pose, time)


# Sitting or swimming, with no paw free

static func _swings_feet(pose: Joints, time: float) -> void:
	_swing_legs(pose, time, pose.left_leg)
	pose.tilt = sin(time * 1.3) * 0.12


static func _looks_about(pose: Joints, time: float) -> void:
	pose.head_turn = sin(time * 0.8) * 0.3
	pose.chest_twist += sin(time * 0.8 - 0.4) * 0.08
	pose.tilt = 0.1


static func _bobs(pose: Joints, time: float) -> void:
	var beat := sin(time * 2.4)
	pose.chest_sway += beat * 0.07
	pose.tilt = beat * -0.16
	pose.nod += absf(cos(time * 2.4)) * -0.05


static func _gazes(pose: Joints, time: float) -> void:
	pose.chest_lean -= 0.06
	pose.nod -= 0.1
	pose.tilt = 0.14 * sin(time * 0.7)


# On a swim ring, which is where its arms are

static func _props_on_ring(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 1.0, 1.0, Fidgets.CHEEK)
	pose.chest_lean = 0.1
	pose.nod = -0.1
	pose.tilt = sin(time * 1.1) * 0.12


static func _drums_on_ring(pose: Joints, time: float) -> void:
	pose.left_arm = 1.15 + maxf(0.0, sin(time * 6.0)) * 0.3
	pose.right_arm = 1.15 + maxf(0.0, -sin(time * 6.0)) * 0.3
	pose.left_arm_swing = -0.45
	pose.right_arm_swing = -0.45
	pose.tilt = sin(time * 1.5) * 0.13


static func _rests_on_ring(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.CHEEK + _taps(time))
	pose.chest_lean = 0.05
	pose.tilt = 0.18


# Lying on its belly

# Up on its elbows, with its head in both paws
static func _props_lying(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 1.0, 1.0, Fidgets.CHEEK)
	_look_up_lying(pose)
	pose.tilt = sin(time * 1.1) * 0.1
	_kick(pose, time * 0.6)


static func _kicks_lying(pose: Joints, time: float) -> void:
	_kick(pose, time)
	pose.tilt = sin(time * 1.6) * 0.12


static func _doodles_lying(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 1.0, 0.0, Fidgets.CHEEK)
	_look_up_lying(pose)
	pose.right_arm = 0.75 + sin(time * 2.9) * 0.16
	pose.right_arm_swing = -1.5 + cos(time * 2.9) * 0.1
	pose.tilt = -0.14


# Lying on its side: the right paw is the one on top

static func _taps_on_side(pose: Joints, time: float) -> void:
	pose.right_arm = 0.25 + _bouts(time, 1.4, 3.2) * absf(sin(time * 8.0)) * 0.3
	pose.right_arm_swing = -1.45


static func _kicks_on_side(pose: Joints, time: float) -> void:
	pose.right_leg = -0.35 + sin(time * 2.2) * 0.35
	pose.tail_roll = sin(time * 1.6) * 0.35


static func _looks_on_side(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.CHEEK + _taps(time))


# Lying on its back

static func _drums_on_belly(pose: Joints, time: float) -> void:
	pose.left_arm = 0.7
	pose.right_arm = 0.7
	pose.left_elbow = 1.7 - maxf(0.0, sin(time * 5.0)) * 0.3
	pose.right_elbow = 1.7 - maxf(0.0, -sin(time * 5.0)) * 0.3
	pose.left_elbow_way = -0.9
	pose.right_elbow_way = -0.9
	pose.left_arm_swing = -0.2
	pose.right_arm_swing = -0.2
	pose.tilt = sin(time * 1.2) * 0.1


# Writes it into the sky first
static func _counts_in_the_air(pose: Joints, time: float) -> void:
	pose.right_arm = 0.3 + sin(time * 2.4) * 0.25
	pose.right_arm_swing = -1.4 + cos(time * 2.4) * 0.25
	pose.stretch = 0.5
	pose.tilt = 0.08


static func _swings_on_back(pose: Joints, time: float) -> void:
	pose.left_arm = 1.75
	pose.right_arm = 1.75
	pose.left_arm_swing = 0.0
	pose.right_arm_swing = 0.0
	pose.left_leg = -1.2
	pose.right_leg = -1.0 + sin(time * 2.6) * 0.35


# What several of them do

# 1 while it's at it, for that long every so often
static func _bouts(time: float, lasts: float, every: float) -> float: return Poses.held(0.0, lasts, fposmod(time, every), 0.2)


static func _taps(time: float) -> float: return _bouts(time, 1.4, 3.8) * absf(sin(time * 7.0)) * 0.12


static func _put_on_hip(pose: Joints) -> void:
	pose.left_arm = 1.2
	pose.left_arm_swing = 0.1
	pose.left_elbow = 1.92
	pose.left_elbow_way = Poses.ELBOW_DOWN * 0.25
	pose.stretch = 0.35


static func _put_behind(pose: Joints) -> void:
	pose.left_arm = 0.71
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = 1.2
	pose.right_arm_swing = pose.left_arm_swing
	pose.left_elbow = 1.69
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = -1.29
	pose.right_elbow_way = pose.left_elbow_way
	pose.stretch = 0.2


# The left one below the right one, or both would be in the same place
static func _fold_arms(pose: Joints) -> void:
	pose.left_arm = 0.45
	pose.left_arm_swing = -0.3
	pose.left_elbow = 1.98
	pose.left_elbow_way = -1.16
	pose.right_arm = 0.47
	pose.right_arm_swing = -0.95
	pose.right_elbow = 1.93
	pose.right_elbow_way = -1.33
	pose.stretch = 0.5


static func _rock(pose: Joints, time: float) -> void:
	var rock := sin(time * 2.4)
	pose.lean = rock * 0.07
	pose.surge = rock * 0.022
	pose.hop = maxf(0.0, rock) * 0.025
	pose.chest_lean = -0.05 - rock * 0.03
	pose.tilt = sin(time * 1.2) * 0.1
	pose.tail_wag = sin(time * 3.2) * 0.3


static func _tap_foot(pose: Joints, time: float) -> void:
	var taps := maxf(0.0, sin(time * 10.0)) * _bouts(time, 2.6, 4.0)
	pose.right_leg = -0.45 * taps
	pose.shift = 0.03
	pose.sway = 0.05
	pose.chest_sway = -0.05
	pose.nod = taps * 0.02
	pose.tilt = 0.1


static func _draw_with_foot(pose: Joints, time: float) -> void:
	pose.right_leg = -0.32 + sin(time * 2.6) * 0.24
	pose.leg_spread = 0.12 + cos(time * 2.6) * 0.12
	pose.shift = 0.035
	pose.sway = 0.05
	pose.twist = sin(time * 2.6 - 0.5) * 0.08
	pose.chest_lean = 0.05
	pose.tilt = -0.1


# Its head leans into the paw
static func _scratch(pose: Joints, time: float) -> void:
	var rub := sin(time * 17.0) * _bouts(time, 1.8, 3.4)
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.EAR + rub * 0.07)
	pose.tilt = 0.14 + rub * 0.02
	pose.chest_sway = -0.1
	pose.nod = 0.06


static func _tap_cheek(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.CHEEK + _taps(time))
	pose.left_arm = 0.7
	pose.left_arm_swing = 0.0
	pose.left_elbow = 1.97
	pose.left_elbow_way = -0.81
	pose.stretch = 0.2
	pose.chest_sway = -0.1
	pose.tilt = 0.12


# One paw comes down on the other for each
static func _count(pose: Joints, time: float) -> void:
	var lifts := Poses.during(0.35, 1.0, fposmod(time, 1.1))
	pose.left_arm = 0.55
	pose.left_arm_swing = -1.0
	pose.left_elbow = 1.1
	pose.left_elbow_way = -1.2
	pose.right_arm = 0.5
	pose.right_arm_swing = -1.15 - lifts * 0.2
	pose.right_elbow = 1.0
	pose.right_elbow_way = -1.2 + lifts * 0.5
	pose.stretch = 0.12
	pose.nod = 0.06 - lifts * 0.05
	pose.tilt = 0.08


static func _swing_legs(pose: Joints, time: float, from: float) -> void:
	if pose.dangle > 0.0: return
	pose.left_leg = from - 0.12 + sin(time * 3.6) * 0.16
	pose.right_leg = from - 0.12 - sin(time * 3.6) * 0.16


static func _look_up_lying(pose: Joints) -> void:
	pose.chest_lean = -0.3
	pose.nod = -0.95


static func _kick(pose: Joints, time: float) -> void:
	pose.left_leg = 0.48 + sin(time * 4.5) * 0.3
	pose.right_leg = 0.48 - sin(time * 4.5) * 0.3
