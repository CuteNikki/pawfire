class_name Dances
extends RefCounted
## All moves of a dance. Each is a function as in `Poses`, but all of them go by the same beat, and take a phrase of eight counts, which begins
## and ends with both feet where they always are: so one goes on after the other without a foot out of place. What a count is for happens in
## the middle of it, which is when a foot lands and the weight is on it. `Choreography` says which move is on.

## How many counts there are in a second, how many a phrase has, and how long that takes, in seconds.
const TEMPO := 2.1
const COUNTS := 8
const PHRASE := COUNTS / TEMPO

## The first ones can be picked by themselves, in the order of `Protocol.DANCE_MOVES`. New ones go to the end.
static var MOVES: Array = [
	_sidestep, _groove, _kicks, _arms_up, _disco, _hips, _twist, _claps, _ripple,
	_heels, _jog, _vine, _spin, _charleston, _swim, _bird, _rolls, _hops, _cancan, _shimmy, _glide, _squats, _roof, _waltz, _shows_tail, _sprinkler,
]

## Those that turn all the way around, and what whoever begins in the middle of one does until the next phrase.
const TURNS: Array[int] = [12, 24]
const INSTEAD := 0

## How far the hips go over the foot that carries it, in metres.
const OVER := 0.056
## Feet beside each other again, and out to the side, as far as they get.
const HOME := Vector4.ZERO
const WIDE := 0.078


# --- What all of them need

## A phrase later than it is, as arms come a little after the rest, and that would be before the first one.
static func _count(time: float) -> float: return (time + PHRASE) * TEMPO


## From 1 in the middle of one count to -1 in the middle of the next.
static func _side(count: float) -> float: return sin(count * PI)


## From 0 between two counts to 1 in the middle of them.
static func _hit(count: float) -> float: return absf(sin(count * PI))


## What's in a table with something for each count, softly from the middle of one to the middle of the next.
static func _of(count: float, table: PackedFloat32Array) -> float:
	var at := count + table.size() - 0.5
	var now := int(at)
	var gone := at - now
	return lerpf(table[now % table.size()], table[(now + 1) % table.size()], 0.5 - 0.5 * cos(gone * PI))


## Up to 1 and back between two counts of the phrase, `ease` counts each.
static func _between(count: float, from: float, to: float, ease := 0.5) -> float:
	return Poses.held(from, to, fmod(count, COUNTS), ease)


## Hips over one foot, by how far to the left from -1 to 1, with the shoulders staying behind and the head upright.
static func _weight(pose: Joints, side: float, hips := 0.06) -> void:
	pose.shift = side * OVER
	pose.sway = side * -hips * 0.5
	pose.chest_sway = side * hips * 1.8
	pose.tilt = side * -hips


static func _arm(pose: Joints, is_left: bool, out: float, swing: float, elbow: float, way: float) -> void:
	if is_left:
		pose.left_arm = out
		pose.left_arm_swing = swing
		pose.left_elbow = elbow
		pose.left_elbow_way = way
	else:
		pose.right_arm = out
		pose.right_arm_swing = swing
		pose.right_elbow = elbow
		pose.right_elbow_way = way


# --- The moves

# Two steps to one side and two to the other, arms opening and closing with them
static var SIDESTEP_LEFT: Array[Vector4] = [Vector4(WIDE, 0, 0.15, 0), Vector4(WIDE, 0, 0.15, 0), Vector4(WIDE, 0, 0.15, 0), Vector4(-0.05, 0.015, -0.2, -0.45), Vector4(WIDE, 0, 0.15, 0), Vector4(WIDE, 0, 0.15, 0), Vector4(WIDE, 0, 0.15, 0), HOME]
static var SIDESTEP_RIGHT: Array[Vector4] = [HOME, Vector4(-0.05, 0.015, -0.2, -0.45), Vector4(WIDE, 0, 0.15, 0), Vector4(WIDE, 0, 0.15, 0), Vector4(WIDE, 0, 0.15, 0), Vector4(-0.05, 0.015, -0.2, -0.45), HOME, HOME]
static var SIDESTEP: PackedFloat32Array = [0.8, 1.2, -0.6, -1.2, 0.6, 1.2, -0.5, 0.0]

static func _sidestep(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, SIDESTEP)
	var opens := 0.5 + 0.5 * _side(count)
	_weight(pose, side)
	pose.rise = -0.018 * _hit(count)
	pose.twist = side * 0.1
	pose.chest_twist = side * 0.16
	_arm(pose, true, 0.6 + opens * 0.55, -0.35 + opens * 0.4 - side * 0.2, 1.45 - opens * 0.75, 0.5 + opens * 0.7)
	_arm(pose, false, 0.6 + opens * 0.55, -0.35 + opens * 0.4 + side * 0.2, 1.45 - opens * 0.75, 0.5 + opens * 0.7)
	Footwork.walk(pose, true, count, SIDESTEP_LEFT)
	Footwork.walk(pose, false, count, SIDESTEP_RIGHT)
	pose.tail_wag = side * 0.45


# In its knees, touching the ground beside it with one foot after the other, and paws in front that roll along
static func _groove(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _side(count)
	_weight(pose, side * 0.8, 0.05)
	# Down on every count, and a little further on every fourth
	pose.rise = -0.014 - 0.024 * _hit(count) + 0.012 * sin(count * PI / 2.0)
	pose.squash = _hit(count) * -0.045 + 0.01
	pose.twist = side * -0.22
	pose.chest_twist = side * 0.34
	pose.nod = 0.03 + 0.07 * _hit(count)
	_arm(pose, true, 0.55, -0.2 - side * 0.35, 1.2 + side * 0.3, 0.1)
	_arm(pose, false, 0.55, -0.2 + side * 0.35, 1.2 - side * 0.3, 0.1)
	Footwork.tap(pose, true, maxf(0.0, -side), 0.075, 0.25)
	Footwork.tap(pose, false, maxf(0.0, side), 0.075, 0.25)
	pose.tail_wag = side * -0.5


# A knee up and a kick from there, straight ahead and then out to the side
static var KICKS: PackedFloat32Array = [-0.9, -0.9, 0.9, 0.9, -0.9, -0.9, 0.9, 0.0]

static func _kicks(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var half := fmod(count, 4.0)
	var is_left := half < 2.0
	var into := fmod(half, 2.0)
	var out := 0.12 if fmod(count, COUNTS) < 4.0 else 0.4
	_weight(pose, _of(count, KICKS), 0.04)
	Footwork.put(pose, true, HOME)
	Footwork.put(pose, false, HOME)
	# Folded first, and then out with it
	var up := Poses.held(0.0, 1.75, into, 0.45)
	var kicks := Poses.held(0.45, 1.5, into, 0.4)
	Footwork.raise(pose, is_left, up, lerpf(-0.75, -1.2, kicks), lerpf(0.9, 0.0, kicks), lerpf(0.055, 0.02, kicks), out * kicks, -0.4 * kicks)
	pose.rise = -0.022 * (1.0 - kicks) * _hit(count) + kicks * 0.012
	pose.squash = kicks * 0.045 - (1.0 - kicks) * _hit(count) * 0.03
	Footwork.put(pose, not is_left, Vector4(0, 0, 0.1, -0.25 * kicks))
	var side := 1.0 if is_left else -1.0
	pose.twist = side * -0.12 * up
	pose.chest_twist = side * (0.28 * kicks - 0.1 * up)
	pose.lean = kicks * -0.05
	pose.chest_lean = up * 0.08 - kicks * 0.2
	pose.nod = kicks * 0.08
	# The other arm goes along with the leg
	var ahead := kicks * side
	_arm(pose, true, 0.85 + kicks * 0.25, 0.05 + ahead * 0.55, 1.15 - kicks * 0.5, 0.5)
	_arm(pose, false, 0.85 + kicks * 0.25, 0.05 - ahead * 0.55, 1.15 - kicks * 0.5, 0.5)
	pose.tail_wag = side * 0.4 * kicks


# Paws in the air, from one side to the other, and the leg that's free swings out
static func _arms_up(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _side(count)
	var after := _side(count - 0.2)
	_weight(pose, side, 0.1)
	pose.rise = 0.016 * _hit(count) - 0.012
	pose.twist = side * 0.08
	pose.raised_stretch = 0.35
	# Upper arms with the hips, and lower ones later and further
	_arm(pose, true, 1.5 + side * 0.22, 0.05, 0.85 - after * 0.42, Poses.ELBOW_UP * 0.9)
	_arm(pose, false, 1.5 - side * 0.22, 0.05, 0.85 + after * 0.42, Poses.ELBOW_UP * 0.9)
	pose.nod = -0.06
	Footwork.put(pose, true, Vector4(0, 0, 0.1, -0.2 * maxf(0.0, side)))
	Footwork.put(pose, false, Vector4(0, 0, 0.1, -0.2 * maxf(0.0, -side)))
	Footwork.raise(pose, true, maxf(0.0, -side), -0.1, 0.15, 0.03, 0.75)
	Footwork.raise(pose, false, maxf(0.0, side), -0.1, 0.15, 0.03, 0.75)
	pose.tail_wag = side * 0.5


# Pointing up to one side, with that leg out and the other paw on the hip, and then to the other
static var DISCO: PackedFloat32Array = [1, 1, -1, -1, 1, 1, -1, 0]

## How much of the way from one side to the other it takes for a paw to go up.
const SNAPS := 0.65

static func _disco(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, DISCO)
	# There in no time, and then it stays for the beat
	var points := Poses.smooth(-SNAPS, SNAPS, side)
	pose.left_arm = lerpf(1.2, 2.1, points)
	pose.right_arm = lerpf(2.1, 1.2, points)
	pose.left_arm_swing = 0.1
	pose.right_arm_swing = 0.1
	# The one that doesn't point is on its hip, with the elbow out
	pose.left_elbow = lerpf(1.92, 0.1, points)
	pose.right_elbow = lerpf(0.1, 1.92, points)
	pose.left_elbow_way = Poses.ELBOW_DOWN * 0.25
	pose.right_elbow_way = pose.left_elbow_way
	pose.stretch = 0.35
	pose.shift = side * -OVER
	pose.sway = side * -0.06
	pose.twist = side * -0.08
	pose.chest_twist = side * -0.22
	pose.chest_sway = side * 0.2
	pose.tilt = side * -0.02
	pose.rise = -0.022 * _hit(count)
	var steps := _between(count, 0.0, 8.0)
	var left := maxf(0.0, side) * steps
	var right := maxf(0.0, -side) * steps
	Footwork.tap(pose, true, left, WIDE, 0.35)
	Footwork.tap(pose, false, right, WIDE, 0.35)
	pose.tail_wag = side * 0.4


# Hips in an eight, with the knee of the free leg turned in, and arms that go around them
static func _hips(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _side(count)
	var after := _side(count - 0.25)
	pose.shift = side * 0.062
	pose.sway = side * 0.15
	pose.twist = sin(count * TAU) * 0.2
	pose.chest_sway = side * -0.04
	pose.chest_twist = sin(count * TAU) * -0.3
	pose.tilt = side * -0.09
	pose.rise = -0.015 - 0.01 * _hit(count)
	_arm(pose, true, 1.0 + side * 0.4, after * -0.3, 0.95 - after * 0.35, 0.9)
	_arm(pose, false, 1.0 - side * 0.4, after * 0.3, 0.95 + after * 0.35, 0.9)
	Footwork.tap(pose, true, maxf(0.0, -side), 0.06, 0.2)
	Footwork.tap(pose, false, maxf(0.0, side), 0.06, 0.2)
	pose.tail_wag = side * 0.5


# Twisting on its toes: heels one way, shoulders the other, down into its knees and up again. Slow, slow, and then quick.
static func _twist(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var half := fmod(count, 4.0)
	var goes := half if half < 2.0 else 2.0 + (half - 2.0) * 2.0
	var side := sin(goes * PI)
	var down := _between(count, 0.0, 6.5, 2.5)
	pose.twist = side * 0.42
	pose.chest_twist = side * -0.75
	pose.shift = side * 0.02 + (_between(count, 5.7, 7.7, 0.45) - _between(count, 2.0, 4.0, 0.45)) * 0.045
	pose.rise = 0.008 - down * 0.045
	pose.squash = down * (-0.015 - absf(side) * 0.03)
	pose.chest_lean = 0.03 + down * 0.16
	pose.nod = down * -0.12
	pose.tilt = side * 0.06
	_arm(pose, true, 0.6, -0.35 - side * 0.35, 1.35 + side * 0.2, 0.15)
	_arm(pose, false, 0.6, -0.35 + side * 0.35, 1.35 - side * 0.2, 0.15)
	var wide := down * 0.045
	Footwork.put(pose, true, Vector4(wide, 0, side * 0.5, -0.32))
	Footwork.put(pose, false, Vector4(wide, 0, side * -0.5, -0.32))
	# One leg up for the quick ones, first this and then that
	Footwork.raise(pose, true, _between(count, 2.0, 4.0, 0.45), -0.6, 0.5, 0.035, 0.15)
	Footwork.raise(pose, false, _between(count, 5.7, 7.7, 0.45), -0.6, 0.5, 0.035, 0.15)
	pose.tail_wag = side * -0.5


# A step to the side, and a clap with the other foot beside it
static var CLAPS_LEFT: Array[Vector4] = [Vector4(WIDE, 0, 0.2, 0), Vector4(WIDE, 0, 0.2, 0), Vector4(0.025, 0, 0.1, 0), Vector4(-0.045, 0.02, -0.3, -0.5), Vector4(WIDE, 0, 0.2, 0), Vector4(WIDE, 0, 0.2, 0), Vector4(0.025, 0, 0.1, 0), HOME]
static var CLAPS_RIGHT: Array[Vector4] = [Vector4(0.025, 0, 0.1, 0), Vector4(-0.045, 0.02, -0.3, -0.5), Vector4(WIDE, 0, 0.2, 0), Vector4(WIDE, 0, 0.2, 0), Vector4(0.025, 0, 0.1, 0), Vector4(-0.045, 0.02, -0.3, -0.5), Vector4(WIDE, 0, 0.2, 0), HOME]
static var CLAPS: PackedFloat32Array = [0.6, 1, -0.6, -1, 0.6, 1, -0.6, -0.2]

static func _claps(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, CLAPS)
	# Apart in the first of two counts, and together in the second
	var open := pow(0.5 + 0.5 * _side(count), 0.7)
	_weight(pose, side)
	pose.rise = -0.02 * _hit(count) + 0.02 * (1.0 - open)
	pose.squash = 0.015 - _hit(count) * 0.045
	pose.twist = side * 0.1
	pose.chest_twist = side * 0.3
	pose.chest_lean = 0.06 * open - 0.04
	Arms.clap(pose, open)
	pose.left_arm += open * 0.2
	pose.right_arm += open * 0.2
	Footwork.walk(pose, true, count, CLAPS_LEFT)
	Footwork.walk(pose, false, count, CLAPS_RIGHT)
	pose.tail_wag = side * 0.45


# A wave that goes from one paw through elbows and shoulders to the other, and back, with the weight below it
static func _ripple(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var at := pingpong(count / 2.0, 1.0) * (1.0 + 2.0 * Poses.RIPPLE_ENDS) - Poses.RIPPLE_ENDS
	# How high it lifts each of these
	var paw := Poses.rippled(at)
	var elbow := Poses.rippled(at - 0.2)
	var shoulder := Poses.rippled(at - 0.4)
	var other_shoulder := Poses.rippled(at - 0.6)
	var other_elbow := Poses.rippled(at - 0.8)
	var other_paw := Poses.rippled(at - 1.0)
	pose.left_arm = 1.35 + (elbow - shoulder) * Poses.RIPPLE_UPPER
	pose.right_arm = 1.35 + (other_elbow - other_shoulder) * Poses.RIPPLE_UPPER
	# From where the upper part goes to where the lower one does
	pose.left_elbow = Poses.folded(paw - elbow) - (elbow - shoulder) * Poses.RIPPLE_UPPER
	pose.right_elbow = Poses.folded(other_paw - other_elbow) - (other_elbow - other_shoulder) * Poses.RIPPLE_UPPER
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.stretch = 0.35
	pose.chest_sway = (shoulder - other_shoulder) * 0.26
	var side := cos(count * PI / 2.0)
	pose.sway = side * -0.07
	pose.shift = side * OVER
	pose.tilt = side * 0.09
	pose.head_turn = side * 0.3
	# Its knees let the wave through as it passes the middle
	pose.rise = 0.008 - 0.034 * (shoulder + other_shoulder) / 2.0
	var steps := _between(count, 0.0, 8.0)
	Footwork.tap(pose, true, maxf(0.0, -side) * steps, WIDE, 0.3)
	Footwork.tap(pose, false, maxf(0.0, side) * steps, WIDE, 0.3)
	pose.tail_wag = side * -0.45


# One heel ahead after the other, and quickly in the end, with elbows at its sides and paws that go out
static var HEEL := Vector4(0.055, 0.1, 0.35, 0.75)
static var HEELS_LEFT: Array[Vector4] = [HEEL, HOME, HOME, HOME, HEEL, HOME, HEEL, HOME]
static var HEELS_RIGHT: Array[Vector4] = [HOME, HOME, HEEL, HOME, HOME, HEEL, HOME, HOME]
static var HEELS: PackedFloat32Array = [-1, 0, 1, 0, -1, 1, -1, 0]

static func _heels(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, HEELS)
	var out := absf(side)
	_weight(pose, side * 0.8, 0.05)
	pose.rise = -0.022 * _hit(count)
	pose.lean = out * -0.04
	pose.chest_lean = 0.05 - out * 0.12
	pose.twist = side * -0.1
	pose.chest_twist = side * 0.2
	pose.nod = out * 0.08
	_arm(pose, true, 0.45 + out * 0.25, -0.15, 1.5 - out * 0.15, -0.15 + out * 1.1)
	_arm(pose, false, 0.45 + out * 0.25, -0.15, 1.5 - out * 0.15, -0.15 + out * 1.1)
	Footwork.walk(pose, true, count, HEELS_LEFT, 0.07)
	Footwork.walk(pose, false, count, HEELS_RIGHT, 0.07)
	pose.tail_wag = side * 0.4


# Knees up on the spot, with arms that pump
static func _jog(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _side(count)
	var left := maxf(0.0, side)
	var right := maxf(0.0, -side)
	pose.shift = side * -0.035
	pose.sway = side * 0.03
	pose.twist = side * -0.1
	pose.chest_twist = side * 0.28
	pose.chest_sway = side * -0.05
	pose.chest_lean = 0.08 - 0.05 * _hit(count)
	pose.rise = 0.014 * _hit(count) - 0.02 * (1.0 - _hit(count))
	pose.squash = _hit(count) * 0.06 - 0.035
	pose.nod = 0.02
	Footwork.put(pose, true, Vector4(0, 0, 0, -0.3 * right))
	Footwork.put(pose, false, Vector4(0, 0, 0, -0.3 * left))
	Footwork.raise(pose, true, left, -1.05, 0.9, 0.065)
	Footwork.raise(pose, false, right, -1.05, 0.9, 0.065)
	_arm(pose, true, 0.5, -0.1 + side * 0.65, 1.4 - side * 0.25, 0.1)
	_arm(pose, false, 0.5, -0.1 - side * 0.65, 1.4 + side * 0.25, 0.1)
	pose.tail_wag = side * 0.3


# To the side with one foot behind the other, then with it in front on the way back, and a clap on both ends
static var VINE_LEFT: Array[Vector4] = [Vector4(WIDE, 0, 0.1, 0), Vector4(WIDE, 0, 0.1, 0), Vector4(WIDE, 0.02, 0.2, 0), Vector4(WIDE, 0, 0.1, 0), Vector4(0.02, 0, 0, 0), Vector4(-0.07, 0.095, 0, 0), Vector4(-0.07, 0.095, 0, 0), HOME]
static var VINE_RIGHT: Array[Vector4] = [HOME, Vector4(-0.07, -0.085, 0, -0.35), Vector4(-0.07, -0.085, 0, -0.35), Vector4(-0.03, 0, 0, 0), Vector4(WIDE, 0, 0.1, 0), Vector4(WIDE, 0, 0.1, 0), HOME, HOME]
static var VINE: PackedFloat32Array = [0.7, 1.1, 1.2, 0.9, -0.7, -1.1, -0.6, 0]
static var VINE_TURNS: PackedFloat32Array = [0.05, -0.25, 0.0, 0.1, -0.05, -0.28, -0.1, 0]

static func _vine(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, VINE)
	var claps := _between(count, 2.9, 4.0, 0.45) + _between(count, 6.9, 8.0, 0.45)
	_weight(pose, side)
	pose.rise = -0.018 * _hit(count)
	pose.twist = _of(count, VINE_TURNS)
	pose.chest_twist = -pose.twist * 0.8
	pose.nod = 0.05
	# Low and wide on the way
	var swings := _side(count) * 0.3
	_arm(pose, true, 0.95, swings, 0.75, 0.6)
	_arm(pose, false, 0.95, -swings, 0.75, 0.6)
	Arms.clap(pose, 1.0 - _hit(count), claps)
	Footwork.walk(pose, true, count, VINE_LEFT, 0.05)
	Footwork.walk(pose, false, count, VINE_RIGHT, 0.05)
	pose.tail_wag = side * 0.4


# Winding up, once around on its toes, and there it is. Then the other way.
static func _spin(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var half := fmod(count, 4.0)
	var side := 1.0 if fmod(count, COUNTS) < 4.0 else -1.0
	var winds := Poses.held(0.0, 1.1, half, 0.5)
	var around := Poses.smooth(0.85, 2.75, half)
	var spins := Poses.held(0.8, 2.8, half, 0.45)
	var there := Poses.held(2.5, 4.0, half, 0.5)
	# Whole turns are none
	pose.twist = side * (winds * -0.4 * (1.0 - around) + (around * TAU if around < 1.0 else 0.0))
	# Its feet go around with it
	pose.loose = Poses.held(0.85, 2.75, half, 0.12) if around > 0.0 and around < 1.0 else 0.0
	pose.hop = spins * 0.02
	pose.rise = winds * -0.03 - there * 0.02 * _hit(count)
	pose.squash = winds * (1.0 - around) * -0.055 + spins * 0.04 - there * _hit(count) * 0.035
	pose.chest_twist = side * (winds * -0.35 + spins * 0.2)
	pose.head_turn = side * (winds * 0.3 + spins * 0.25)
	pose.chest_lean = winds * 0.08 - there * 0.12
	pose.nod = there * -0.06
	_arm(pose, true, 0.75, side * winds * 0.4, 1.0, 0.4)
	_arm(pose, false, 0.75, side * winds * -0.4, 1.0, 0.4)
	Arms.both(pose, Arms.CLASPED, spins)
	pose.raised_stretch = there * 0.35
	pose.left_arm = lerpf(pose.left_arm, 1.45, there)
	pose.right_arm = lerpf(pose.right_arm, 1.45, there)
	pose.left_elbow = lerpf(pose.left_elbow, 0.65, there)
	pose.right_elbow = lerpf(pose.right_elbow, 0.65, there)
	pose.left_elbow_way = lerpf(pose.left_elbow_way, Poses.ELBOW_UP * 0.9, there)
	pose.right_elbow_way = lerpf(pose.right_elbow_way, Poses.ELBOW_UP * 0.9, there)
	var wide := winds * 0.03
	Footwork.put(pose, true, Vector4(wide, 0, 0, spins * -0.5), spins * -0.02)
	Footwork.put(pose, false, Vector4(wide, 0, 0, spins * -0.5), spins * -0.02)
	# One heel ahead for the end of it
	Footwork.raise(pose, side > 0.0, there, -0.8, 0.0, 0.025, 0.12, -0.1)
	pose.shift = side * there * -0.035
	pose.tail_wag = side * (winds * 0.5 - there * 0.4)


# A kick ahead and back beside the other foot, and then that one behind it
static func _charleston(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var half := fmod(count, 4.0)
	var is_left := fmod(count, COUNTS) < 4.0
	var side := 1.0 if is_left else -1.0
	var kicks := Poses.held(0.0, 1.45, half, 0.45)
	var behind := Poses.held(1.8, 3.6, half, 0.5)
	pose.shift = side * OVER * (behind - kicks)
	pose.sway = side * 0.03 * (kicks - behind)
	pose.rise = -0.02 * _hit(count)
	pose.lean = behind * 0.1 - kicks * 0.06
	pose.chest_lean = behind * 0.16 - kicks * 0.14
	pose.nod = kicks * 0.08 - behind * 0.16
	# Toes in and out as it goes
	var turned := cos(count * PI) * -0.3
	Footwork.put(pose, is_left, Vector4(0, 0, turned, 0))
	Footwork.raise(pose, is_left, kicks, -1.15, lerpf(0.7, 0.0, kicks), 0.02, 0.08, -0.3)
	# On its toes back there
	Footwork.put(pose, not is_left, Vector4(0, behind * -0.1, turned * (1.0 - behind), behind * -0.6), sin(behind * PI) * 0.035)
	var swings := side * (kicks - behind)
	pose.chest_twist = swings * 0.3
	pose.twist = swings * -0.12
	_arm(pose, true, 0.8, swings * 0.75, 0.85 - swings * 0.35, 0.35)
	_arm(pose, false, 0.8, swings * -0.75, 0.85 + swings * 0.35, 0.35)
	pose.tail_wag = side * 0.35 * (kicks - behind)


# Swimming with its arms, and then under with its nose held
static func _swim(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _side(count)
	var under := _between(count, 4.0, 7.7, 0.6)
	var strokes := 1.0 - under
	# Together ahead of the chest, out and around, two counts for each
	var pulls := 0.5 - 0.5 * cos(fmod(count, 2.0) * PI)
	_arm(pose, true, 0.6 + pulls * 0.75, -1.05 + pulls * 1.05, 1.25 - pulls * 0.55, -0.6 + pulls * 0.8)
	_arm(pose, false, 0.6 + pulls * 0.75, -1.05 + pulls * 1.05, 1.25 - pulls * 0.55, -0.6 + pulls * 0.8)
	pose.chest_lean = strokes * (0.14 - pulls * 0.14)
	pose.surge = strokes * sin(count * PI) * 0.02
	Fidgets.touch_head(pose, 0.0, Poses.smooth(0.3, 0.9, under), Fidgets.MOUTH)
	# The other one up, for the last of it to be seen
	pose.raised_stretch = under * 0.3
	pose.left_arm = lerpf(pose.left_arm, 1.45, under)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, 0.0, under)
	pose.left_elbow = lerpf(pose.left_elbow, 0.85 + side * 0.35, under)
	pose.left_elbow_way = lerpf(pose.left_elbow_way, Poses.ELBOW_UP * 0.9, under)
	pose.shift = side * lerpf(0.035, 0.045, under)
	pose.sway = side * lerpf(0.03, 0.08, under)
	pose.chest_sway = side * under * -0.12
	pose.twist = side * under * 0.2
	pose.rise = lerpf(-0.022 * _hit(count / 2.0), -0.015 - 0.03 * Poses.smooth(4.3, 7.2, fmod(count, COUNTS)), under)
	pose.squash = under * Poses.smooth(4.3, 7.2, fmod(count, COUNTS)) * -0.055
	pose.nod = 0.08 * under - 0.04
	var wide := under * 0.035
	Footwork.put(pose, true, Vector4(wide, 0, lerpf(0.1, side * 0.4, under), lerpf(0.0, -0.25, under)))
	Footwork.put(pose, false, Vector4(wide, 0, lerpf(0.1, side * -0.4, under), lerpf(0.0, -0.25, under)))
	# Paddling with its feet behind it
	Footwork.raise(pose, true, maxf(0.0, -side) * strokes, 0.0, 0.8, 0.055, 0.1, 0.2)
	Footwork.raise(pose, false, maxf(0.0, side) * strokes, 0.0, 0.8, 0.055, 0.1, 0.2)
	pose.tail_wag = side * 0.4


# Like a bird: wings flap, knees go in and out, its tail shakes on the way down, and two claps
static func _bird(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var quick := sin(count * TAU)
	var flaps := 0.5 - 0.5 * cos(count * TAU)
	var shakes := _between(count, 3.9, 6.2, 0.4)
	var claps := _between(count, 6.0, 8.0, 0.35)
	# Wings, whose tips come after the rest of them
	_arm(pose, true, 0.8 + flaps * 0.8, 0.05, 0.7 - quick * 0.35, 1.2)
	_arm(pose, false, 0.8 + flaps * 0.8, 0.05, 0.7 - quick * 0.35, 1.2)
	Arms.clap(pose, 1.0 - _hit(count), claps)
	var opens := 0.5 - 0.5 * cos(count * PI)
	var calm := 1.0 - maxf(shakes, claps)
	pose.rise = -0.012 - 0.016 * flaps * calm - shakes * 0.026 + claps * 0.012 * _hit(count)
	pose.lean = shakes * 0.14
	pose.chest_lean = 0.05 + shakes * 0.12
	pose.nod = 0.1 * flaps * calm - shakes * 0.2
	pose.twist = quick * shakes * 0.3
	pose.shift = quick * shakes * 0.025
	pose.chest_twist = quick * shakes * -0.35
	var turned := calm * lerpf(-0.4, 0.55, opens)
	var tips := calm * -0.25 - shakes * 0.3
	Footwork.put(pose, true, Vector4(0.025 * (calm + shakes), 0, turned + quick * shakes * 0.24, tips * _between(count, 0.0, 6.4, 0.4)))
	Footwork.put(pose, false, Vector4(0.025 * (calm + shakes), 0, turned - quick * shakes * 0.24, tips * _between(count, 0.0, 6.4, 0.4)))
	# Waddling from one foot to the other
	var waddles := _side(count) * calm
	pose.shift += waddles * 0.04
	Footwork.raise(pose, true, maxf(0.0, -waddles), -0.55, 0.5, 0.05, 0.3)
	Footwork.raise(pose, false, maxf(0.0, waddles), -0.55, 0.5, 0.05, 0.3)
	# Ducks shake it best
	pose.tail_lift = 0.1 + shakes * 0.2
	pose.tail_wag = quick * (0.15 + shakes * 0.6)


# Paws rolling around each other, further to one side with every turn, and out they go
static var ROLLS: PackedFloat32Array = [0.4, 0.8, 1, 0.6, -0.4, -0.8, -1, -0.2]

static func _rolls(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, ROLLS)
	var out := _between(count, 2.0, 3.4, 0.35) - _between(count, 6.0, 7.4, 0.35)
	var turn := count * TAU
	_weight(pose, side)
	pose.rise = -0.022 * _hit(count) + absf(out) * 0.02
	pose.twist = side * 0.12
	pose.chest_twist = side * 0.22
	pose.chest_lean = 0.08 - absf(out) * 0.12
	_arm(pose, true, 0.55, -0.6 + sin(turn) * 0.25, 1.5 + cos(turn) * 0.3, -0.75)
	_arm(pose, false, 0.55, -0.6 - sin(turn) * 0.25, 1.5 - cos(turn) * 0.3, -0.75)
	# Up with the one on that side, and the other one stays low
	pose.raised_stretch = absf(out) * 0.35
	var left := maxf(0.0, out)
	var right := maxf(0.0, -out)
	_open(pose, true, left, right)
	_open(pose, false, right, left)
	Footwork.tap(pose, true, left, WIDE, 0.2)
	Footwork.tap(pose, false, right, WIDE, 0.2)
	# A knee up on the other side with every turn
	var steps := 0.5 - 0.5 * cos(count * TAU)
	Footwork.raise(pose, true, maxf(0.0, -side) * (1.0 - right) * steps, -0.7, 0.7, 0.05, 0.1)
	Footwork.raise(pose, false, maxf(0.0, side) * (1.0 - left) * steps, -0.7, 0.7, 0.05, 0.1)
	pose.tail_wag = side * 0.45


## An arm up to its side as far as `up` says, or down to it, both from 0 to 1.
static func _open(pose: Joints, is_left: bool, up: float, down: float) -> void:
	if is_left:
		pose.left_arm = lerpf(lerpf(pose.left_arm, 1.6, up), 0.85, down)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, 0.05, up + down)
		pose.left_elbow = lerpf(lerpf(pose.left_elbow, 0.5, up), 0.7, down)
		pose.left_elbow_way = lerpf(lerpf(pose.left_elbow_way, Poses.ELBOW_UP * 0.9, up), 0.2, down)
	else:
		pose.right_arm = lerpf(lerpf(pose.right_arm, 1.6, up), 0.85, down)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, 0.05, up + down)
		pose.right_elbow = lerpf(lerpf(pose.right_elbow, 0.5, up), 0.7, down)
		pose.right_elbow_way = lerpf(lerpf(pose.right_elbow_way, Poses.ELBOW_UP * 0.9, up), 0.2, down)


# Hopping with both feet, ahead, to both sides and back, its paws up in front of it
static var HOPS_ASIDE: PackedFloat32Array = [0, 0.045, 0.045, 0, -0.045, -0.045, 0, 0]
static var HOPS_AHEAD: PackedFloat32Array = [0.05, 0.04, -0.02, -0.035, -0.02, 0.03, 0, 0]
## How long a hop is in the air, by counts.
const HOP_TAKES := 0.55

static func _hops(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var now := int(count) % COUNTS
	var before := (now + COUNTS - 1) % COUNTS
	var gone := minf(1.0, (count - int(count)) / HOP_TAKES)
	# None on the last one
	var up := 4.0 * gone * (1.0 - gone) if now < COUNTS - 1 else 0.0
	var way := Poses.smooth(0.0, 1.0, gone)
	var aside := lerpf(HOPS_ASIDE[before], HOPS_ASIDE[now], way)
	var landed := sin(clampf((count - int(count) - HOP_TAKES) / (1.0 - HOP_TAKES), 0.0, 1.0) * PI)
	pose.hop = up * 0.075
	pose.surge = lerpf(HOPS_AHEAD[before], HOPS_AHEAD[now], way)
	pose.shift = aside
	pose.rise = landed * -0.032
	pose.squash = up * 0.05 - landed * 0.06
	pose.chest_lean = 0.08 + landed * 0.1 - up * 0.06
	pose.nod = 0.04 - up * 0.1
	pose.chest_sway = aside * -1.2
	pose.tilt = aside * 1.5
	# Paws hanging from its wrists as a bunny has them
	_arm(pose, true, 0.5, -0.35 - up * 0.15, 1.7 - up * 0.25 + landed * 0.15, -0.35)
	_arm(pose, false, 0.5, -0.35 - up * 0.15, 1.7 - up * 0.25 + landed * 0.15, -0.35)
	var spot := Vector4(aside, pose.surge, 0.12, 0)
	Footwork.put(pose, true, spot)
	Footwork.put(pose, false, spot * Vector4(-1, 1, 1, 1))
	Footwork.raise(pose, true, up, -0.32, 0.9, 0.05, asin(aside / LegJoints.LENGTH), -0.2)
	Footwork.raise(pose, false, up, -0.32, 0.9, 0.05, asin(-aside / LegJoints.LENGTH), -0.2)
	pose.tail_lift = 0.05 + up * 0.25


# A knee up, down, and the whole leg up, with paws that swish a skirt nobody sees
static var CANCAN: PackedFloat32Array = [-1, -1, 1, 1, -1, -1, 1, 0.6]

static func _cancan(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var half := fmod(count, 4.0)
	var is_left := half < 2.0
	var side := 1.0 if is_left else -1.0
	var into := fmod(half, 2.0)
	var knee := Poses.held(0.0, 0.95, into, 0.42)
	var kick := Poses.held(1.0, 1.95, into, 0.42)
	var up := knee + kick
	pose.shift = _of(count, CANCAN) * 0.042
	pose.sway = side * 0.05 * up
	pose.chest_sway = side * -0.07 * up
	pose.hop = up * 0.02
	pose.rise = -0.022 * (1.0 - up)
	pose.squash = knee * 0.02 + kick * 0.05 - (1.0 - up) * 0.035
	pose.lean = kick * -0.06
	pose.chest_lean = kick * -0.1 + (1.0 - up) * 0.05
	pose.chest_twist = side * (kick * 0.2 - knee * 0.14)
	pose.nod = kick * 0.06
	pose.tilt = side * -0.06 * up
	var swishes := _side(count * 2.0 + 0.25) * 0.35
	_arm(pose, true, 0.95 + up * 0.12, -0.15 + swishes, 0.85 + up * 0.2, 0.7)
	_arm(pose, false, 0.95 + up * 0.12, -0.15 - swishes, 0.85 + up * 0.2, 0.7)
	Footwork.put(pose, true, HOME)
	Footwork.put(pose, false, HOME)
	Footwork.raise(pose, is_left, knee, -1.1, 0.95, 0.065, 0.0)
	Footwork.raise(pose, is_left, kick, -1.4, 0.0, 0.01, 0.1, -0.3)
	Footwork.put(pose, not is_left, Vector4(0, 0, 0, up * -0.25))
	pose.tail_wag = side * 0.35 * up


# Two stomps and wide knees, shoulders shaking, and a jump back together
static var SHIMMY_LEFT: Array[Vector4] = [Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), HOME]
static var SHIMMY_RIGHT: Array[Vector4] = [HOME, Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), Vector4(WIDE, 0, 0.45, 0), HOME]
static var SHIMMY: PackedFloat32Array = [-0.4, 0.4, 0.9, 0.9, -0.9, -0.9, 0, 0]

static func _shimmy(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, SHIMMY)
	var shakes := _between(count, 2.0, 6.9, 0.5)
	var quick := sin(count * TAU * 1.5)
	pose.shift = side * 0.045
	pose.sway = side * -0.05
	pose.chest_sway = side * -0.06
	pose.chest_twist = quick * shakes * 0.32
	pose.twist = quick * shakes * -0.08
	pose.lean = shakes * 0.06
	pose.chest_lean = shakes * 0.12
	pose.nod = shakes * -0.12
	pose.tilt = side * 0.1
	pose.rise = -0.02 * _hit(count) * (1.0 - shakes) - shakes * 0.03 - 0.006 * _hit(count)
	pose.squash = (1.0 - shakes) * _hit(count) * -0.045 - shakes * 0.025
	_arm(pose, true, 0.85 + quick * shakes * 0.1, 0.05 - quick * shakes * 0.25, 1.05 + side * 0.25 + quick * shakes * 0.1, 0.75)
	_arm(pose, false, 0.85 - quick * shakes * 0.1, 0.05 + quick * shakes * 0.25, 1.05 - side * 0.25 - quick * shakes * 0.1, 0.75)
	pose.hop = Poses.during(7.0, 7.45, fmod(count, COUNTS)) * 0.03
	Footwork.walk(pose, true, count, SHIMMY_LEFT, 0.045)
	Footwork.walk(pose, false, count, SHIMMY_RIGHT, 0.045)
	pose.tail_wag = quick * shakes * 0.4 + side * 0.2


# Gliding back without getting anywhere: one foot flat, which slides, and the other one on its toes
static func _glide(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var there := _between(count, 0.0, 6.6, 0.7)
	var tips := _between(count, 6.4, 8.0, 0.4)
	var side := cos(count * PI)
	pose.lean = there * 0.08
	pose.chest_lean = there * 0.06 - tips * 0.08
	pose.nod = there * -0.06 + tips * 0.16
	pose.shift = there * side * -0.025
	pose.twist = there * side * 0.1
	pose.chest_twist = there * side * -0.2
	pose.rise = there * -0.012 + tips * 0.012
	pose.surge = there * -0.02
	_arm(pose, true, 0.55, 0.05 - there * side * 0.5, 0.95 + there * side * 0.25, 0.15)
	_arm(pose, false, 0.55, 0.05 + there * side * 0.5, 0.95 - there * side * 0.25, 0.15)
	_glides(pose, true, count, there)
	_glides(pose, false, count + 1.0, there)
	# Up on its toes, with a paw at its hat
	if tips > 0.0:
		Fidgets.touch_head(pose, 0.0, tips, Fidgets.BROW)
		Footwork.put(pose, true, Vector4(0, 0, tips * -0.1, tips * -0.45))
		Footwork.put(pose, false, Vector4(0, 0, tips * -0.1, tips * -0.45))
	pose.tail_wag = there * side * 0.35


## Back on its whole sole in one count, and ahead again on its toes in the next.
static func _glides(pose: Joints, is_left: bool, count: float, share: float) -> void:
	var part := fmod(count, 2.0)
	var is_flat := part < 1.0
	var gone := Poses.smooth(0.05, 0.95, part if is_flat else part - 1.0)
	var ahead := lerpf(0.07, -0.082, gone if is_flat else 1.0 - gone)
	var tips := 0.0 if is_flat else sin((part - 1.0) * PI) * -0.5
	Footwork.put(pose, is_left, Vector4(0, ahead * share, 0, tips * share), 0.0 if is_flat else 0.006 * share)


# Low, with folded arms, and a heel out to the side with every hop
static func _squats(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _side(count)
	var on := _between(count, 0.0, 7.9, 0.6)
	var left := maxf(0.0, side) * on
	var right := maxf(0.0, -side) * on
	pose.shift = side * -0.045 * on
	pose.sway = side * 0.05 * on
	pose.chest_sway = side * -0.1 * on
	pose.rise = -0.04 * on
	pose.squash = (0.02 - _hit(count) * 0.075) * on
	pose.hop = (1.0 - _hit(count)) * 0.03 * on
	pose.chest_lean = 0.04
	pose.chest_twist = side * 0.12
	pose.nod = -0.04
	pose.tilt = side * -0.08
	Arms.fold(pose)
	# They give a little with every hop
	var gives := on * _hit(count)
	pose.left_elbow -= gives * 0.2
	pose.right_elbow -= gives * 0.2
	pose.left_arm += gives * 0.08
	pose.right_arm += gives * 0.08
	Footwork.put(pose, true, Vector4(0.02 * on, 0, 0.4 * on, 0))
	Footwork.put(pose, false, Vector4(0.02 * on, 0, 0.4 * on, 0))
	Footwork.raise(pose, true, left, -0.6, 0.0, 0.015, 0.42, 0.0)
	Footwork.raise(pose, false, right, -0.6, 0.0, 0.015, 0.42, 0.0)
	pose.tail_wag = side * 0.4


# Pushing the sky up with both paws, twice to either side, and a knee that comes along
static var ROOF: PackedFloat32Array = [0.8, 0.8, -0.8, -0.8, 0.8, 0.8, -0.8, -0.2]

static func _roof(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, ROOF)
	var up := _hit(count)
	_weight(pose, side)
	pose.rise = 0.02 * up - 0.026 * (1.0 - up)
	pose.chest_lean = 0.05 - up * 0.13
	pose.nod = -0.04 - up * 0.05
	pose.twist = side * 0.08
	pose.chest_twist = side * 0.12
	pose.raised_stretch = up * 0.35
	_arm(pose, true, 1.0 + up * 0.55, 0.0, 1.55 - up * 0.95, Poses.ELBOW_UP * 0.85)
	_arm(pose, false, 1.0 + up * 0.55, 0.0, 1.55 - up * 0.95, Poses.ELBOW_UP * 0.85)
	var left := maxf(0.0, -side) * up
	var right := maxf(0.0, side) * up
	Footwork.put(pose, true, Vector4(0, 0, 0.1, up * -0.25))
	Footwork.put(pose, false, Vector4(0, 0, 0.1, up * -0.25))
	Footwork.raise(pose, true, left, -1.05, 0.9, 0.065, 0.15)
	Footwork.raise(pose, false, right, -1.05, 0.9, 0.065, 0.15)
	pose.tail_lift = 0.05 + up * 0.15
	pose.tail_wag = side * 0.3


# As if it held somebody: ahead, aside and together, and back, on its toes in between
static var WALTZ_LEFT: Array[Vector4] = [Vector4(0, 0.068, 0, 0), Vector4(0, 0.068, 0, 0), Vector4(-0.03, 0.068, 0, -0.3), Vector4(-0.03, 0.068, 0, 0), Vector4(0, 0, 0, 0), Vector4(0.0, 0, 0, 0), HOME, HOME]
static var WALTZ_RIGHT: Array[Vector4] = [HOME, Vector4(0.075, 0.068, 0, 0), Vector4(0.075, 0.068, 0, -0.3), Vector4(0.075, 0.068, 0, 0), Vector4(0.075, 0.068, 0, -0.2), Vector4(0.0, 0, 0, 0), HOME, HOME]
static var WALTZ_AHEAD: PackedFloat32Array = [0.045, 0.06, 0.065, 0.06, 0.03, 0, 0, 0]
static var WALTZ: PackedFloat32Array = [0.7, -0.7, -0.9, -0.5, 0.7, -0.6, 0.6, 0]
static var WALTZ_UP: PackedFloat32Array = [-0.02, 0.0, 0.014, 0.0, -0.02, 0.0, 0.012, 0.0]

static func _waltz(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var side := _of(count, WALTZ)
	var slow := sin(count * PI / 4.0)
	pose.surge = _of(count, WALTZ_AHEAD)
	_weight(pose, side, 0.05)
	pose.rise = _of(count, WALTZ_UP)
	pose.twist = slow * 0.32
	pose.chest_twist = side * 0.12
	pose.chest_sway += slow * 0.08
	pose.nod = -0.05
	pose.head_turn = slow * -0.2
	# One paw holds a paw, and the other one a back
	_arm(pose, true, 1.15 + side * 0.22, -0.35, 0.8 - side * 0.28, 1.1)
	_arm(pose, false, 0.8 - side * 0.15, -0.6 - slow * 0.2, 1.15 + side * 0.25, -0.7)
	Footwork.walk(pose, true, count, WALTZ_LEFT, 0.045)
	Footwork.walk(pose, false, count, WALTZ_RIGHT, 0.045)
	var sways := _between(count, 5.5, 8.0, 0.5)
	if sways > 0.0:
		Footwork.tap(pose, true, sways * maxf(0.0, -side), 0.06)
		Footwork.tap(pose, false, sways * maxf(0.0, side), 0.06)
	pose.tail_wag = side * 0.3
	pose.tail_tip = slow * 0.4


## How far it turns for that, as half turns.
const SHOWS := 0.7

# Around to show its tail, which it shakes, with a look over its shoulder
static func _shows_tail(pose: Joints, time: float, _effort: float) -> void:
	var count := fmod(_count(time), COUNTS)
	var turned := Poses.smooth(0.0, 1.8, count) * SHOWS + Poses.smooth(5.9, 7.8, count) * (2.0 - SHOWS)
	var shakes := Poses.held(1.7, 6.0, count, 0.4)
	var quick := sin(count * TAU)
	pose.twist = turned * PI if count < 7.8 else 0.0
	# Its feet go along, and on its toes they get around
	pose.loose = smoothstep(0.0, 0.05, turned) * (1.0 - smoothstep(1.95, 2.0, turned))
	var steps := Poses.held(0.0, 1.9, count, 0.3) + Poses.held(5.8, 7.9, count, 0.3)
	pose.sway = quick * shakes * 0.14
	# Up on that side, or a foot would be in the ground
	pose.hop = absf(pose.sway) * LegJoints.TOES.z + steps * 0.018
	pose.chest_sway = quick * shakes * -0.2
	pose.chest_lean = shakes * 0.22
	pose.nod = shakes * -0.16
	pose.head_turn = shakes * -0.85
	pose.chest_twist = shakes * -0.4
	pose.squash = shakes * -0.02
	_arm(pose, true, 0.85, 0.1, 1.1 - quick * shakes * 0.2, 0.7)
	_arm(pose, false, 0.85, 0.1, 1.1 + quick * shakes * 0.2, 0.7)
	Footwork.put(pose, true, Vector4(0, 0, 0, -0.4 * shakes * maxf(0.0, -quick) - 0.45 * steps), steps * -0.018)
	Footwork.put(pose, false, Vector4(0, 0, 0, -0.4 * shakes * maxf(0.0, quick) - 0.45 * steps), steps * -0.018)
	pose.tail_lift = shakes * 0.3
	pose.tail_wag = quick * (0.2 + shakes * 0.7)


# One paw behind its ear, and the other arm going around in jerks as water does on a lawn, and back at once
static func _sprinkler(pose: Joints, time: float, _effort: float) -> void:
	var count := _count(time)
	var half := fmod(count, 4.0)
	# A jerk with every half of a count, then all the way back
	var ticks := minf(half * 2.0, 6.0)
	var goes := (floorf(ticks) + Poses.smooth(0.0, 0.6, ticks - floorf(ticks))) / 6.0 - Poses.smooth(3.0, 3.8, half)
	var side := 1.0 - goes * 2.0
	var on := _between(count, 0.0, 8.0, 0.5)
	pose.twist = side * 0.22 * on
	pose.chest_twist = side * 0.55 * on
	pose.chest_sway = -0.06 * on
	pose.shift = side * 0.03 * on
	pose.rise = -0.012 - 0.012 * _hit(count * 2.0) * on
	pose.head_turn = side * 0.15 * on
	pose.nod = 0.04
	# The elbow behind the head goes along
	Fidgets.touch_head(pose, 0.0, on * (1.0 - 0.14 * _hit(count * 2.0)), Fidgets.EAR)
	_arm(pose, true, 1.1, -0.75, 0.55 + 0.25 * absf(sin(ticks * PI)), 0.6)
	pose.right_elbow = 1.0
	# A foot that stamps with every jerk
	var stamps := on * _hit(count * 2.0 + 0.5)
	Footwork.put(pose, true, Vector4(0.02 * on, 0, side * 0.35 * on, 0))
	Footwork.put(pose, false, Vector4(0.02 * on, 0, side * -0.35 * on, 0))
	Footwork.raise(pose, false, stamps, -0.75, 0.65, 0.05, 0.12)
	pose.tail_wag = side * 0.4
