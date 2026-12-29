class_name Sneaks
extends RefCounted
## Whoever crouches, sneaks, or is on all fours and crawls. The body goes down as `Low` has it, and paws on the ground go where `paw` says,
## which `Animal` brings them to: that's exact on slopes and steps as well, where a pose can't know how far away the ground is.

## How low someone is, as `Pose.low` has it.
const CROUCHES := 1
const CRAWLS := 2

## Someone who only wants to be low folds less than one who has to catch a fall, and sees where they are: how much less the hips and the chest
## lean, and how far the head is up, in radians.
const STRAIGHTER := Vector3(0.14, 0.3, 0.16)
## How far down someone sneaks, against how far down they crouch.
const SNEAKS_DOWN := 0.68
## All fours: how far down the hips are, in metres, and how far they, the chest and the head lean, in radians.
const FOURS_DOWN := 0.0
const FOURS_LEAN := 1.02
const FOURS_FOLD := 0.16
const FOURS_NOD := -1.14
## And how far the head is up above the back then, in metres.
const FOURS_HEAD := 0.13
## How much higher the chest is while it crawls, by how much less the hips lean, in radians, and how much further up they are, in metres: the
## body goes over a paw on a straight arm, which only folds to get ahead again.
const CRAWLS_UP := Vector2(0.09, 0.006)
## Where paws stand then, out to their own side and ahead of the hips, in metres, straight below the shoulders, where elbows go, and how far
## feet are behind and out.
const PAW_AT := Vector2(0.15, 0.205)
const ELBOW_TO := Vector3(0.25, 0.0, -1.0)
## Legs are rather short than folded: how much of the usual their elbows fold.
const ELBOW_FOLDS := 0.2
## How much further ahead their steps are, or they would step on the feet behind them.
const PAWS_AHEAD := 0.045
const FOOT_AT := Vector4(0.0, -0.085, 0.12, 0.0)
## How far a paw gets with each step, for how much of a round it's on the ground, and how high it's lifted in between, in metres.
const PAW_REACHES := 0.075
const PAW_DOWN := 0.52
const PAW_LIFTS := 0.04
## How much later than the foot on the same side it is, in rounds: a quarter, as with all who walk on four, so none steps on the other.
const PAW_LATER := 0.25

# For the feet of those who sneak and of those who crawl, see `Gaits`
static var SNEAKS := Stride.new(0.09, 0.12, 0.12, 0.55, 0.05, 0.5, 0.0, 0.008, 1.65)
static var CREEPS := Stride.new(0.04, 0.12, 0.0, 0.5, 0.045, 0.45, 0.0, 0.008, 1.65).on_toes(0.22)
static var STEPS := Stride.new(0.02, 0.11, 0.0, 0.22, 0.04, 0.35, 0.0, 0.004, 2.9)

static var SETS: Dictionary[StringName, Array] = {
	&"crouch": [_hides, _paws_on_knees, _peeks, _one_paw_down],
	&"sneak": [_sneaks, _creeps, _stalks],
	&"fours": [_waits, _looks_around, _stretches],
	&"crawl": [_crawls, _trots, _prowls],
}


## What someone does who is so low.
static func action_of(low: int, walks: bool) -> StringName:
	if low == CROUCHES: return &"sneak" if walks else &"crouch"
	return &"crawl" if walks else &"fours"


# --- Crouched

static func _get_down(pose: Joints, deep: float) -> void:
	Low.body(pose, deep, 1.0, 1.0, 1.0)
	pose.lean -= STRAIGHTER.x * deep
	pose.chest_lean -= STRAIGHTER.y * deep
	pose.nod += (STRAIGHTER.x + STRAIGHTER.y - STRAIGHTER.z) * deep


static func _crouch(pose: Joints, time: float) -> void:
	_get_down(pose, 1.0)
	# It breathes, all the way down there
	pose.rise += sin(time * 2.2) * 0.003
	pose.chest_lean += sin(time * 2.2 - 0.5) * 0.02
	Footwork.put(pose, true, Low.foot(1.0))
	Footwork.put(pose, false, Low.foot(1.0))
	pose.tail_lift -= 0.12
	pose.tail_tip += sin(time * 1.3) * 0.25


# With its paws together in front of it, as if there were something to hide behind
static func _hides(pose: Joints, time: float, _effort: float) -> void:
	_crouch(pose, time)
	Landing.arms(pose, 1.0, 0.3, -1.05, 0.95, -0.35)
	Landing.palms(pose, 1.0)
	pose.look_turn += sin(time * 0.9) * 0.2


static func _paws_on_knees(pose: Joints, time: float, _effort: float) -> void:
	_crouch(pose, time)
	Landing.arms(pose, 1.0, 0.62, -0.75, 0.45, 0.35)
	Landing.palms(pose, 1.0)
	pose.chest_lean -= 0.08
	pose.nod += 0.04
	pose.sway += sin(time * 1.1) * 0.03
	pose.tilt -= sin(time * 1.1) * 0.05


# Up a little to see more, to one side and then the other, and down again
static func _peeks(pose: Joints, time: float, _effort: float) -> void:
	_crouch(pose, time)
	var part := fposmod(time, 4.4)
	var up := Poses.held(0.3, 1.9, part, 0.35) + Poses.held(2.5, 4.1, part, 0.35)
	var side := 1.0 if part < 2.2 else -1.0
	Landing.arms(pose, 1.0, 0.4, -1.0, 0.9, -0.2)
	Landing.palms(pose, 1.0)
	pose.rise += up * 0.03
	pose.chest_lean -= up * 0.12
	pose.nod += up * 0.06
	pose.chest_twist += up * side * 0.2
	pose.look_turn += up * side * 0.4
	Footwork.put(pose, true, Low.foot(1.0))
	Footwork.put(pose, false, Low.foot(1.0))


# Ready to go at any moment
static func _one_paw_down(pose: Joints, time: float, _effort: float) -> void:
	_crouch(pose, time)
	Footwork.put(pose, true, Vector4(0.05, 0.065, 0.35, 0.0))
	Footwork.put(pose, false, Vector4(0.05, -0.07, 0.35, -0.6))
	pose.lean += 0.12
	pose.chest_twist += 0.12
	pose.nod -= 0.14
	Landing.left_arm(pose, 1.0, 0.7, 0.5, 0.7, 0.5)
	Landing.right_arm(pose, 1.0, 0.25, -1.0, 0.1, 0.0)
	pose.right_palm = 1.0
	pose.tail_wag += sin(time * 2.0) * 0.2


# --- Sneaking

# How a body goes that's down there while its feet do these steps
static func _sneak(pose: Joints, steps: Stride, stride: float, effort: float, deep := SNEAKS_DOWN) -> float:
	_get_down(pose, deep)
	steps.go(pose, stride, effort * Gaits.FAST)
	var quick := stride * steps.rate
	pose.twist = sin(quick) * 0.1
	pose.chest_twist = sin(quick - Gaits.CHEST_LATE) * -0.2
	pose.shift = cos(quick) * 0.014
	pose.sway = cos(quick) * -0.05
	pose.chest_sway = cos(quick - Gaits.CHEST_LATE) * 0.06
	pose.head_turn -= (pose.twist + pose.chest_twist) * Gaits.HEAD_CALM
	pose.tilt -= (pose.sway + pose.chest_sway) * Gaits.HEAD_CALM
	pose.tail_lift -= 0.1
	return quick


# Paws up in front of it, one after the other a bit further ahead
static func _sneaks(pose: Joints, stride: float, effort: float) -> void:
	var quick := _sneak(pose, SNEAKS, stride, effort)
	var goes := sin(quick)
	var late := sin(quick - Gaits.ELBOW_LATE)
	pose.left_arm = 0.45
	pose.right_arm = 0.45
	pose.left_arm_swing = -0.95 - goes * 0.35
	pose.right_arm_swing = -0.95 + goes * 0.35
	pose.left_elbow = 1.0 + late * 0.3
	pose.right_elbow = 1.0 - late * 0.3
	pose.left_elbow_way = 0.1
	pose.right_elbow_way = 0.1
	Landing.palms(pose, 1.0)
	pose.look_turn += sin(stride * 0.23) * 0.25


# On its toes, with its elbows out and paws hanging
static func _creeps(pose: Joints, stride: float, effort: float) -> void:
	var quick := _sneak(pose, CREEPS, stride, effort, SNEAKS_DOWN * 0.85)
	var late := sin(quick - Gaits.ELBOW_LATE)
	pose.left_arm = 0.95 + cos(quick) * 0.08
	pose.right_arm = 0.95 - cos(quick) * 0.08
	pose.left_arm_swing = -0.5 - sin(quick) * 0.2
	pose.right_arm_swing = -0.5 + sin(quick) * 0.2
	pose.left_elbow = 1.35 + late * 0.2
	pose.right_elbow = 1.35 - late * 0.2
	pose.left_elbow_way = -0.5
	pose.right_elbow_way = -0.5
	Landing.palms(pose, 1.0)
	pose.tilt += sin(stride * 0.3) * 0.06


# Lower still, and with arms back out of the way, as if it were about to pounce
static func _stalks(pose: Joints, stride: float, effort: float) -> void:
	var quick := _sneak(pose, SNEAKS, stride, effort, SNEAKS_DOWN * 1.07)
	pose.chest_lean += 0.14
	pose.nod -= 0.16
	Landing.arms(pose, 1.0, 0.6, 0.75, 0.55, 0.2)
	pose.left_arm_swing -= sin(quick) * 0.18
	pose.right_arm_swing += sin(quick) * 0.18
	pose.left_elbow += sin(quick - Gaits.ELBOW_LATE) * 0.15
	pose.right_elbow -= sin(quick - Gaits.ELBOW_LATE) * 0.15
	pose.tail_lift += 0.2
	pose.tail_tip += sin(stride * 0.7) * 0.4


# --- On all fours

static func _get_on_paws(pose: Joints) -> void:
	pose.rise = -FOURS_DOWN
	pose.lean = FOURS_LEAN
	pose.chest_lean = FOURS_FOLD
	pose.nod = FOURS_NOD
	pose.head_ahead = -FOURS_HEAD
	# About where the ground is, for the way there and back
	Landing.arms(pose, 1.0, 0.1, -FOURS_LEAN - FOURS_FOLD, 0.25, 0.0)
	Landing.palms(pose, 1.0)
	pose.tail_lift += 0.1


static func _stand(pose: Joints) -> void:
	_get_on_paws(pose)
	Footwork.put(pose, true, FOOT_AT)
	Footwork.put(pose, false, FOOT_AT)


static func _waits(pose: Joints, time: float, _effort: float) -> void:
	_stand(pose)
	pose.chest_lean += sin(time * 2.2) * 0.02
	pose.nod -= sin(time * 2.2) * 0.012
	pose.tail_wag += sin(time * 2.4) * 0.35


static func _looks_around(pose: Joints, time: float, _effort: float) -> void:
	_stand(pose)
	var looks := Poses.smooth(-0.5, 0.5, sin(time * 1.1)) * 2.0 - 1.0
	pose.look_turn += looks * 0.5
	pose.chest_twist += looks * 0.08
	pose.shift += looks * -0.012
	pose.tail_swing += looks * 0.3


# Its rump up and its chest down for a moment, as cats and dogs do
static func _stretches(pose: Joints, time: float, _effort: float) -> void:
	var far := Poses.held(0.5, 3.0, fposmod(time, 5.5), 0.7)
	_stand(pose)
	pose.rise += far * 0.03
	pose.lean += far * 0.22
	pose.nod -= far * 0.12
	pose.surge -= far * 0.03
	Footwork.put(pose, true, FOOT_AT)
	Footwork.put(pose, false, FOOT_AT)
	pose.tail_lift -= far * 0.3
	pose.tail_wag += sin(time * 6.0) * 0.2 * far


# How a body goes on all fours, whose hips turn against its shoulders
static func _crawl(pose: Joints, steps: Stride, stride: float, effort: float, sways := 1.0) -> float:
	_get_on_paws(pose)
	pose.lean -= CRAWLS_UP.x
	pose.nod += CRAWLS_UP.x
	pose.rise += CRAWLS_UP.y
	steps.go(pose, stride, effort * Gaits.FAST)
	var quick := stride * steps.rate
	pose.sway = cos(quick) * -0.07 * sways
	pose.shift = cos(quick) * 0.014 * sways
	pose.twist = sin(quick) * 0.07 * sways
	pose.chest_twist = sin(quick - Gaits.CHEST_LATE) * -0.13 * sways
	pose.chest_sway = cos(quick - Gaits.CHEST_LATE) * 0.09 * sways
	pose.head_turn -= (pose.twist + pose.chest_twist) * Gaits.HEAD_CALM
	pose.tilt -= (pose.sway + pose.chest_sway) * Gaits.HEAD_CALM
	return quick


static func _crawls(pose: Joints, stride: float, effort: float) -> void:
	var quick := _crawl(pose, STEPS, stride, effort)
	pose.nod += sin(quick * 2.0) * 0.02
	pose.tail_wag += sin(quick) * 0.3


# In a good mood: its head goes along and its tail is up
static func _trots(pose: Joints, stride: float, effort: float) -> void:
	var quick := _crawl(pose, STEPS, stride, effort, 1.3)
	pose.nod += sin(quick * 2.0) * 0.045
	pose.tilt += sin(quick * 0.5) * 0.09
	pose.tail_lift += 0.05
	pose.tail_wag += sin(quick * 2.0) * 0.35


# With its head straight ahead and its tail low
static func _prowls(pose: Joints, stride: float, effort: float) -> void:
	_crawl(pose, STEPS, stride, effort, 0.8)
	pose.nod -= 0.06
	pose.tail_lift -= 0.1
	pose.tail_tip += sin(stride * 0.8) * 0.4


## Where a paw is that walks along: out to its own side, up from the ground and ahead, in metres. Like a foot it stays where it
## is on the ground while the body goes over it.
static func paw(is_left: bool, stride: float, speed: float) -> Vector3:
	var round_ := stride * STEPS.rate / TAU
	var part := fposmod(round_ - PAW_LATER - (0.0 if is_left else 0.5) + PAW_DOWN / 2.0, 1.0)
	# On the ground it goes back just as fast as its owner goes ahead
	var far := minf(speed * TAU / (Stride.pace(speed) * STEPS.rate) * PAW_DOWN / 2.0, PAW_REACHES * 2.0)
	var ahead := PAW_AT.y + PAWS_AHEAD
	if part < PAW_DOWN: return Vector3(PAW_AT.x, 0.0, ahead + far * (1.0 - 2.0 * part / PAW_DOWN))
	var goes := (part - PAW_DOWN) / (1.0 - PAW_DOWN)
	return Vector3(PAW_AT.x + sin(goes * PI) * 0.01, sin(goes * PI) * PAW_LIFTS, ahead + far * (smoothstep(0.0, 1.0, goes) * 2.0 - 1.0))
