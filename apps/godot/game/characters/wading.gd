class_name Wading
extends RefCounted
## What it's like to be in the water: it carries arms and holds back everything that moves in it. Whoever stands there lets their paws drift at
## the surface, and whoever walks pushes themselves through with big slow steps, leaning into it. Each changes a pose, by `much` from 0 to 1.

## From how deep on that begins, and where it's all there is, in metres.
const FROM := 0.12
const ALL := 0.5
## How soon it's there, and gone again.
const COMES := 5.0
## How much slower than in the air everything follows, how much slower steps go, and how much slower someone turns.
const FOLLOWS := 0.36
const STEPS := 0.55
const TURNS := 0.42
## How quickly paws, the body and the tail drift, in radians a second. None of them goes with another, so it never looks the same twice.
const PAWS := 1.35
const BODY := 0.9
const TAIL := 1.1
const CHANGES := 0.37
## How far out arms are, seen from hanging down, and how far they go ahead and back, for those who stand and who walk, in radians.
const OUT := 1.02
const DRIFTS := 0.34
const PUSHES := 0.8


static func how_much(depth: float) -> float: return smoothstep(FROM, ALL, depth)


## On the spot. `time` is the same for everyone who sees it.
static func stand(pose: Joints, much: float, time: float, has_paws: bool) -> void:
	# Either both paws go out and in, or all of it turns a little from side to side and they go along
	var turns := smoothstep(-0.35, 0.35, sin(time * CHANGES))
	var drifts := sin(time * PAWS)
	var after := sin(time * PAWS - 0.9)
	var sways := sin(time * BODY)
	pose.rise -= much * 0.012 * (1.0 + sin(time * PAWS * 0.8))
	pose.squash += much * 0.012 * sin(time * PAWS * 0.8 - 0.4)
	pose.sway += much * sways * 0.04
	pose.chest_sway -= much * sin(time * BODY - 0.7) * 0.045
	pose.tilt += much * sin(time * BODY - 1.3) * 0.04
	pose.chest_twist += much * turns * drifts * 0.2
	pose.look_turn -= much * turns * after * 0.12
	_tail(pose, much, time)
	if not has_paws: return
	var left := -0.35 + lerpf(drifts, drifts, turns) * DRIFTS
	var right := -0.35 + lerpf(sin(time * PAWS - 0.35), -drifts, turns) * DRIFTS
	_arm(pose, true, much, OUT + after * 0.1, left, 0.4 - after * 0.22)
	_arm(pose, false, much, OUT + sin(time * PAWS - 1.3) * 0.1, right, 0.4 - lerpf(after, -after, turns) * 0.22)


## On its way, with one paw after the other that pushes the water back. `stride` is where its steps are, in radians.
static func walk(pose: Joints, much: float, time: float, stride: float, effort: float, has_paws: bool) -> void:
	var step := sin(stride)
	var hard := much * smoothstep(0.0, 0.35, effort)
	pose.lean += hard * 0.13
	pose.nod -= hard * 0.12
	pose.sway += hard * step * 0.07
	pose.chest_twist = lerpf(pose.chest_twist, step * 0.24, hard)
	pose.look_turn -= hard * step * 0.16
	pose.rise += hard * 0.016 * sin(stride * 2.0 - 0.6)
	_tail(pose, much, time)
	if not has_paws: return
	# Out of the water they come ahead with a bent elbow, and flat through it they go back
	for is_left: bool in [true, false]:
		var at := stride + (0.0 if is_left else PI)
		_arm(pose, is_left, hard, 0.95 + cos(at) * 0.22, -0.3 + sin(at) * PUSHES, 0.55 - cos(at - 0.5) * 0.4)


static func _tail(pose: Joints, much: float, time: float) -> void:
	pose.tail_swing = lerpf(pose.tail_swing, sin(time * TAIL) * 0.34, much)
	pose.tail_wag = lerpf(pose.tail_wag, sin(time * TAIL - 0.8) * 0.3, much)
	pose.tail_tip = lerpf(pose.tail_tip, sin(time * TAIL - 1.7) * 0.4, much)


static func _arm(pose: Joints, is_left: bool, much: float, out: float, swing: float, elbow: float) -> void:
	if is_left: Landing.left_arm(pose, much, out, swing, elbow, 0.5)
	else: Landing.right_arm(pose, much, out, swing, elbow, 0.5)
