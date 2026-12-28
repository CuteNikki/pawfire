class_name Swimming
extends RefCounted
## Someone in deep water without a swim ring: they keep their chin above it with all four paws, for a while. They get tired first, with enough
## time left to turn around, and only then go under. As soon as they can stand, it all comes back in a moment.

## For how many seconds someone can swim, and from when on they get tired.
const LASTS := 16.0
const TIRES := 7.0
## In how many seconds everything is back, however little was left.
const RECOVERS := 1.5
## How much slower they are in the end.
const SLOWER := 0.35
## How quickly paws go around, in radians a second, and how much more on their way.
const PADDLES := 4.6
const PADDLES_MORE := 1.4
## How long it takes someone to lie down on the water or to get upright again, in seconds.
const LIES_DOWN := 0.45
## How much higher all that paddling keeps them than standing in it would, in metres, for their mouth to be out of the water.
const KEEPS_UP := 0.075
## And how much higher someone's hips are who lies on the water, in metres.
const LIES_UP := 0.425
## How far down someone bobs, how much further when they're tired, in metres, and how quickly.
const BOBS := 0.02
const BOBS_TIRED := 0.05
const BOB_PACE := 2.9

## For how long they have been swimming, in seconds, less what they recovered from.
var time := 0.0
## Where their paws are, in radians.
var _beat := 0.0
## Which of the `STROKES` it's in.
var stroke := 0
# From 0 for staying where it is to 1 for getting along
var _goes := 0.0
var _upright := Joints.new()

static var STROKES: Array[Callable] = [_crawls, _like_a_frog, _like_a_dog]


func update(swims: bool, speed: float, seconds: float) -> void:
	time = clampf(time + seconds, 0.0, LASTS) if swims else maxf(0.0, time - seconds * LASTS / RECOVERS)
	if not swims: _goes = 0.0
	else:
		_goes = move_toward(_goes, float(speed > 0.1), seconds / LIES_DOWN)
		_beat += seconds * (PADDLES + PADDLES_MORE * minf(1.0, speed / 2.0))


## Washed ashore, or put somewhere else.
func rest() -> void: time = 0.0


## From 0 to 1 once nothing is left.
func tired() -> float: return smoothstep(TIRES, LASTS, time)


func is_tired() -> bool: return time > TIRES


func is_over() -> bool: return time >= LASTS


## How much is left, from 1 to 0.
func left() -> float: return 1.0 - time / LASTS


## Whether it gets along right now, with feet that beat the water.
func kicks() -> bool: return _goes > 0.5


## How often its paws have begun to pull by now.
func strokes() -> int: return floori(_beat / TAU + 0.25)


## Changes the pose: along the surface with one of the strokes, or upright while it stays where it is, with its head above the water either way.
func paddle(pose: Joints) -> void:
	pose.reset()
	(STROKES[stroke % STROKES.size()] as Callable).call(pose, _beat)
	if _goes < 1.0:
		_tread(_upright.reset(), _beat)
		var stays := 1.0 - smoothstep(0.0, 1.0, _goes)
		pose.blend(_upright, stays, stays)
	_get_wetter(pose)


# Lower and lower the more tired it is, and sometimes almost under
func _get_wetter(pose: Joints) -> void:
	var tires := tired()
	var gasps := maxf(0.0, sin(_beat * 0.37)) * tires
	pose.hop += sin(_beat * BOB_PACE / PADDLES) * BOBS - tires * BOBS_TIRED * 0.5 - gasps * BOBS_TIRED
	pose.nod -= tires * 0.12
	pose.tilt += sin(_beat * 0.5) * tires * 0.09
	pose.sway += sin(_beat - 0.5) * tires * 0.07


# Flat on the water: its back and its heels are out of it, and its tail floats behind
static func _lie(pose: Joints, beat: float) -> void:
	pose.loose = 1.0
	pose.bell_tuck = 0.6
	pose.hop = LIES_UP
	pose.lean = 1.12
	pose.chest_lean = 0.1
	pose.nod = -1.16
	pose.tail_flat = 0.5
	pose.tail_lift = -0.1 + sin(beat * 0.5) * 0.06
	pose.tail_swing = sin(beat * 0.5) * 0.16
	pose.tail_tip = sin(beat * 0.5 - 1.2) * 0.4


# Legs from the hips, one after the other, with feet that come out of the water and beat it
static func _kick(pose: Joints, beat: float, far: float) -> void:
	var goes := sin(beat)
	var late := sin(beat - 1.0)
	pose.left_leg = 0.5 + goes * far
	pose.right_leg = 0.5 - goes * far
	pose.left_knee = 0.4 + late * 0.4
	pose.right_knee = 0.4 - late * 0.4
	pose.left_toes = -0.5 + late * 0.25
	pose.right_toes = -0.5 - late * 0.25
	pose.leg_spread = 0.06


# One arm after the other out over the water, far ahead, and pulled back below it
static func _crawls(pose: Joints, beat: float) -> void:
	_lie(pose, beat)
	_kick(pose, beat * 2.0, 0.42)
	pose.roll = sin(beat) * 0.22
	pose.chest_twist = sin(beat) * 0.2
	pose.head_turn = -sin(beat) * 0.2
	for is_left: bool in [true, false]:
		var at := beat + (0.0 if is_left else PI)
		# Ahead and out to the side at 0, down and back until half a round, and then up over the water with a high elbow
		var over := maxf(0.0, -sin(at))
		var swing := -1.0 - cos(at) * 1.15
		var arm := 0.6 + over * 1.25
		var elbow := 0.2 + over * 0.7
		if is_left: Landing.left_arm(pose, 1.0, arm, swing, elbow, 0.5 - over * 2.0)
		else: Landing.right_arm(pose, 1.0, arm, swing, elbow, 0.5 - over * 2.0)


# Both arms out ahead and around to the sides, while the legs fold up and push: it shoots ahead with each of them
static func _like_a_frog(pose: Joints, beat: float) -> void:
	_lie(pose, beat)
	var round_ := beat / TAU
	var push := _pushed(round_)
	var late := _pushed(round_ - 0.1)
	pose.lean -= push * 0.1
	pose.nod += push * 0.04
	pose.hop += sin(late * PI) * 0.03
	var arm := 0.6 + sin(push * PI) * 0.95
	var swing := -2.1 + push * 1.7
	var elbow := 0.15 + sin(late * PI) * 0.7
	Landing.left_arm(pose, 1.0, arm, swing, elbow, 0.5)
	Landing.right_arm(pose, 1.0, arm, swing, elbow, 0.5)
	pose.left_leg = 0.15 - late * 0.75
	pose.right_leg = pose.left_leg
	pose.left_knee = 0.1 + late * 1.2
	pose.right_knee = pose.left_knee
	pose.left_toes = -0.4
	pose.right_toes = -0.4
	pose.left_leg_out = sin(late * PI) * 0.45
	pose.right_leg_out = pose.left_leg_out
	pose.leg_spread = 0.08 + late * 0.35
	pose.surge = -cos(beat - 0.6) * 0.05
	pose.squash = (0.5 - push) * 0.05


# As dogs do: paws go around in front of the chest, and come out of the water each time
static func _like_a_dog(pose: Joints, beat: float) -> void:
	_lie(pose, beat)
	_kick(pose, beat * 1.5, 0.36)
	pose.lean = 0.95
	pose.nod = -1.0
	pose.chest_twist = sin(beat) * 0.14
	pose.sway = sin(beat) * 0.05
	pose.tilt = -sin(beat) * 0.06
	for is_left: bool in [true, false]:
		var at := beat + (0.0 if is_left else PI)
		var arm := 0.95 + cos(at) * 0.35
		var swing := -1.7 + sin(at) * 0.85
		var elbow := 0.55 - cos(at - 0.5) * 0.5
		if is_left: Landing.left_arm(pose, 1.0, arm, swing, elbow, 0.4)
		else: Landing.right_arm(pose, 1.0, arm, swing, elbow, 0.4)


# Upright where it is: arms go out and in just below the surface, and legs run below
static func _tread(pose: Joints, beat: float) -> void:
	pose.loose = 1.0
	pose.hop = KEEPS_UP
	pose.lean = 0.16
	pose.nod = -0.16
	pose.tail_flat = 0.3
	pose.tail_swing = sin(beat * 0.5) * 0.25
	_kick(pose, beat * 0.9, 0.38)
	pose.left_leg -= 0.6
	pose.right_leg -= 0.6
	pose.left_toes += 0.3
	pose.right_toes += 0.3
	var way := sin(beat * 0.75)
	var late := sin(beat * 0.75 - 0.9)
	for is_left: bool in [true, false]:
		var arm := 1.85 + late * 0.15
		var swing := -0.55 - way * 0.5
		if is_left: Landing.left_arm(pose, 1.0, arm, swing, 0.35 + way * 0.3, 0.0)
		else: Landing.right_arm(pose, 1.0, arm, swing, 0.35 + way * 0.3, 0.0)


# Out and back with a push, then slowly to the front again: from 0 to 1 and back in each round
static func _pushed(rounds: float) -> float:
	var part := fposmod(rounds, 1.0)
	return (1.0 - cos((part / 0.4) * PI)) / 2.0 if part < 0.4 else (1.0 + cos(((part - 0.4) / 0.6) * PI)) / 2.0


## Puffing, or with eyes shut from all that work.
static var _PUFFS := Expressions.Beat.new(&"open", &"oh", 0.0)
static var _WORKS := Expressions.Beat.new(&"squeezed", &"pout", 0.0)
func face() -> Expressions.Beat: return _WORKS if sin(_beat * 0.37 + 0.8) > 0.2 else _PUFFS
