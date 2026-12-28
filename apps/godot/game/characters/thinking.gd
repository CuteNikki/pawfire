class_name Thinking
extends RefCounted
## What someone does while they type: they think about what to say, with a paw at the chin. Those who have no paw free, or sit, only
## do so with their head.

## How long it takes to begin and to stop, in seconds, so that a single second of typing is no start either.
const BEGINS := 0.5
const ENDS := 0.3
## How far the head is to its side, if that's all.
const HEAD_TILT := 0.1
## How often a second the paw taps, for how long it does each time, and how long it takes until it does so again, in seconds.
const TAPS := 2.5
const TAPS_FOR := 1.2
const TAPS_EVERY := 4.4

## What the face does meanwhile, over and over. It looks up now and then, as if the word was up there.
static var FACES: Array[Expressions.Beat] = [
	Expressions.Beat.new(&"open", &"smile", 1.7, 0.0, 0.0, 0.06), Expressions.Beat.new(&"up", &"pout", 1.5, 0.12, 0.03, -0.1),
	Expressions.Beat.new(&"open", &"pout", 1.2, 0.0, 0.0, 0.04), Expressions.Beat.new(&"up", &"oh", 1.1, -0.12, 0.0, -0.1),
	Expressions.Beat.new(&"open", &"smile", 1.3, 0.0, 0.05, 0.05),
]
static var _faces_last: float = FACES.reduce(func(sum: float, beat: Expressions.Beat) -> float: return sum + beat.seconds, 0.0)

## How much of all of it there is, and how much of only the head, from 0 to 1.
var whole := 0.0
var head := 0.0

static var _its := Joints.new()


## `with_paws` is whether nothing else needs those or the rest of it, and `with_head` the same for the head.
func update(seconds: float, with_paws: bool, with_head: bool) -> void:
	whole = move_toward(whole, float(with_paws), seconds / (BEGINS if with_paws else ENDS))
	head = move_toward(head, float(with_head), seconds / (BEGINS if with_head else ENDS))


func is_on() -> bool: return whole > 0.0 or head > 0.0


## Changes the pose. `side` is 1 for the right paw at the chin, and -1 for the left one.
func play(pose: Joints, time: float, side: int) -> void:
	if head > whole: pose.look_tilt += (smoothstep(0.0, 1.0, head) - smoothstep(0.0, 1.0, whole)) * HEAD_TILT * side
	if whole <= 0.0: return
	_its.copy(pose)
	if side < 0: _its.mirror()
	_ponder(_its, time)
	if side < 0: _its.mirror()
	var share := smoothstep(0.0, 1.0, whole)
	pose.blend(_its, share, share)


## The face by then.
static func face_at(time: float) -> Expressions.Beat:
	var left := fposmod(time, _faces_last)
	for beat in FACES:
		left -= beat.seconds
		if left < 0.0: return beat
	return FACES[0]


# A paw at the chin, the other one on the hip, and the weight on one leg: also to be seen from behind
static func _ponder(pose: Joints, time: float) -> void:
	var since := fposmod(time, TAPS_EVERY)
	var taps := Poses.held(0.0, TAPS_FOR, since, 0.2) * absf(sin(since * PI * TAPS)) * 0.1
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.CHIN + taps)
	pose.left_arm = 1.2
	pose.left_arm_swing = 0.1
	pose.left_elbow = 1.92
	pose.left_elbow_way = Poses.ELBOW_DOWN * 0.25
	pose.stretch = 0.35
	pose.sway = 0.07
	pose.shift = 0.03
	pose.chest_sway = -0.13
	pose.chest_twist = 0.08
	pose.tilt = 0.15 + sin(time * 0.9) * 0.02
	pose.nod = 0.0
	pose.head_turn = 0.0
