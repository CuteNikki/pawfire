class_name Emotes
extends RefCounted
## All the ways to do each emote. As in `Poses`: a function with a pose to change, the seconds since it began and an effort. Arms are bent
## wherever those of someone would be: `Arms` has the places that several of them need.

static var SETS: Dictionary[StringName, Array] = {
	&"wave": [_wave_1, _wave_2, _wave_3, _wave_4, _wave_5, _wave_6, _wave_7],
	&"bow": [_bow_1, _bow_2, _bow_3, _bow_4, _bow_5],
	&"yes": [_yes_1, _yes_2, _yes_3, _yes_4, _yes_5, _yes_6, _yes_7],
	&"no": [_no_1, _no_2, _no_3, _no_4, _no_5, _no_6, _no_7],
	&"shrug": [_shrug_1, _shrug_2, _shrug_3, _shrug_4, _shrug_5, _shrug_6],
	&"kiss": [_kiss_1, _kiss_2, _kiss_3, _kiss_4, _kiss_5],
	&"love": [_love_1, _love_2, _love_3, _love_4, _love_5, _love_6, _love_7],
	&"shy": [_shy_1, _shy_2, _shy_3, _shy_4, _shy_5, _shy_6],
	&"gasp": [_gasp_1, _gasp_2, _gasp_3, _gasp_4, _gasp_5],
	&"cry": [_cry_1, _cry_2, _cry_3, _cry_4, _cry_5, _cry_6],
	&"grumpy": [_grumpy_1, _grumpy_2, _grumpy_3, _grumpy_4, _grumpy_5, _grumpy_6],
	&"stretch": [_stretch_1, _stretch_2, _stretch_3, _stretch_4, _stretch_5, _stretch_6],
	&"cheer": [_cheer_1, _cheer_2, _cheer_3, _cheer_4, _cheer_5, _cheer_6],
	&"laugh": [_laugh_1, _laugh_2, _laugh_3, _laugh_4, _laugh_5, _laugh_6],
}

## A raised arm: how far its upper part is up, how far its elbow is folded, and by how much that changes from one side of a wave to the other.
const UPPER := 1.3
const FOLD := 0.85
const SWINGS := 0.34
## Waving: the upper arm out to the side, and the lower one up from there, which goes from side to side. How far the elbow is folded in the
## middle of that, and by how much more or less at its ends, so that it's always seen.
const WAVES := 1.3
const WAVES_FOLDED := 0.98
const WAVES_SWINGS := 0.34
const WAVES_BACK := 0.12
const WAVES_WAY := Poses.ELBOW_UP * 0.88
const WAVES_STRETCH := 0.35
# Beside the head, and a little ahead of it
const AHEAD := -0.12
const RAISED_WAY := Poses.ELBOW_UP * 0.9
# Which way a forearm goes that offers something: ahead and out
const OFFERS_WAY := 0.95
## How far the hips go over the foot that carries somebody, in metres, and how far a foot steps out to its side or ahead.
const OVER := 0.042
const STEP := 0.075
## Toes a little out, for standing on one leg.
const HOME_OUT := Vector4(0, 0, 0.12, 0)
## How far the toes of a foot are turned out that carries somebody, in radians.
const CARRIES_OUT := 0.2
## How much of what a landing takes is done by the knees.
const KNEES_GIVE := 0.35
## And how much more than in other little jumps the rest of the body gives.
const JUMPS_GIVE := 1.35
## How much taller someone is for a moment who gets a fright.
const STARTLED := 0.06


# --- Arms that several of them need

## A paw up beside the head, with the upper arm out. `swing` is from -1, where the lower arm leans out, to 1, where it's at the head.
static func _up(pose: Joints, is_left: bool, swing: float, share := 1.0, upper := UPPER) -> void:
	var fold := FOLD + swing * SWINGS
	if is_left:
		pose.left_arm = lerpf(pose.left_arm, upper, share)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, AHEAD, share)
		pose.left_elbow = lerpf(pose.left_elbow, fold, share)
		pose.left_elbow_way = RAISED_WAY
	else:
		pose.right_arm = lerpf(pose.right_arm, upper, share)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, AHEAD, share)
		pose.right_elbow = lerpf(pose.right_elbow, fold, share)
		pose.right_elbow_way = RAISED_WAY


## Elbows at its sides and paws out, as if to show that there's nothing in them.
static func _offer(pose: Joints, share: float, left := 1.0, right := 1.0) -> void:
	pose.left_arm = 0.3 + share * left * 0.32
	pose.right_arm = 0.3 + share * right * 0.32
	pose.left_arm_swing = share * left * -0.1
	pose.right_arm_swing = share * right * -0.1
	pose.left_elbow = 0.2 + share * left * 1.3
	pose.right_elbow = 0.2 + share * right * 1.3
	pose.left_elbow_way = OFFERS_WAY
	pose.right_elbow_way = OFFERS_WAY


## Both arms the same: how far out and back the upper parts go, and how far and which way the elbows are folded.
static func _both(pose: Joints, out: float, back: float, fold: float, way: float, share := 1.0) -> void:
	pose.left_arm = lerpf(pose.left_arm, out, share)
	pose.right_arm = lerpf(pose.right_arm, out, share)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, back, share)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, back, share)
	pose.left_elbow = lerpf(pose.left_elbow, fold, share)
	pose.right_elbow = lerpf(pose.right_elbow, fold, share)
	pose.left_elbow_way = lerpf(pose.left_elbow_way, way, share)
	pose.right_elbow_way = lerpf(pose.right_elbow_way, way, share)


## Fists ahead of its chest, with the elbows at its sides.
static func _fists(pose: Joints, share := 1.0) -> void:
	pose.left_arm = lerpf(pose.left_arm, 0.5, share)
	pose.right_arm = lerpf(pose.right_arm, 0.5, share)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, -0.1, share)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, -0.1, share)
	pose.left_elbow = lerpf(pose.left_elbow, 1.5, share)
	pose.right_elbow = lerpf(pose.right_elbow, 1.5, share)


# --- Legs that several of them need

## Its weight over one foot, by how far that is to the left, from -1 to 1. The other one touches the ground beside it.
static func _on(pose: Joints, side: float) -> void:
	pose.shift += side * OVER
	pose.sway += side * -0.03
	Footwork.tap(pose, side < 0.0, absf(side), STEP, CARRIES_OUT)
	Footwork.put(pose, side >= 0.0, Vector4(0, 0, absf(side) * CARRIES_OUT, 0))


## The foot that carries nothing is off the ground, by how far the weight is to the left, from -1 to 1.
static func _lifts(pose: Joints, side: float, share := 1.0) -> void:
	Footwork.raise(pose, side < 0.0, absf(side) * share, -0.55, 0.65, 0.045, 0.1)


## Nobody stands like a picture: what still moves while it stays somewhere for a while.
static func _stirs(pose: Joints, time: float, share: float) -> void:
	pose.chest_lean += sin(time * 5.2) * 0.022 * share
	pose.chest_sway += sin(time * 3.7 + 1.0) * 0.025 * share
	pose.shift += sin(time * 3.7) * 0.007 * share
	pose.rise += sin(time * 5.2 + 1.5) * 0.004 * share
	pose.tilt += sin(time * 4.4 + 2.0) * 0.035 * share
	pose.left_elbow += sin(time * 4.6) * 0.07 * share
	pose.right_elbow += sin(time * 4.6 + 1.2) * 0.07 * share


## Up on its toes, by how much.
static func _tiptoes(pose: Joints, share: float, turned := 0.0) -> void:
	pose.rise += share * 0.03
	Footwork.put(pose, true, Vector4(0, 0, turned, share * -0.6))
	Footwork.put(pose, false, Vector4(0, 0, turned, share * -0.6))


## Jumps whose landings are in the knees, with legs folded in the air. Returns how far up it is, as `Poses.bounce` does.
static func _jumps(pose: Joints, phase: float, height: float, left := 1.0, right := 1.0) -> float:
	var up := Poses.bounce(pose, phase, height)
	pose.rise += minf(0.0, pose.squash) * KNEES_GIVE
	pose.squash *= JUMPS_GIVE
	_folds(pose, true, up * left)
	_folds(pose, false, up * right)
	return up


## A leg in the air, with its knee ahead and its foot below it.
static func _folds(pose: Joints, is_left: bool, share: float) -> void:
	Footwork.raise(pose, is_left, share, -0.4, 0.9, 0.045)


## A heel kicked up behind it.
static func _kicks_back(pose: Joints, is_left: bool, share: float) -> void:
	# Up first, or it would drag over the ground
	if share > 0.0: Footwork.raise(pose, is_left, share, 0.45, 0.95, 0.045 / sqrt(share), 0.0, 0.2)


## A foot that stamps, with its knee up as far as `share` says.
static func _stamps(pose: Joints, is_left: bool, share: float) -> void:
	Footwork.raise(pose, is_left, share, -0.8, 0.8, 0.055)


## Impatient toes that go up and down, on a foot that's a little ahead.
static func _taps(pose: Joints, is_left: bool, share: float, up: float) -> void:
	Footwork.put(pose, is_left, Vector4(0.03 * share, 0.075 * share, 0.3 * share, 0.52 * up * share))


# --- Waving

## A paw up in the open beside its face, and the lower arm going from side to side. `wave` is from -1 to 1, and `higher` how much further up
## the upper arm goes.
static func _wave(pose: Joints, is_left: bool, wave: float, higher := 0.0) -> void:
	var up := WAVES + higher
	var fold := WAVES_FOLDED + wave * WAVES_SWINGS
	pose.raised_stretch = WAVES_STRETCH
	if is_left:
		pose.left_arm = up
		pose.left_arm_swing = WAVES_BACK
		pose.left_elbow = fold
		pose.left_elbow_way = WAVES_WAY
	else:
		pose.right_arm = up
		pose.right_arm_swing = WAVES_BACK
		pose.right_elbow = fold
		pose.right_elbow_way = WAVES_WAY


# From the elbow, with its head making room for the paw, and its knees going along
static func _wave_1(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.1, time, 0.3)
	var wave := sin(Poses.beat_of(time) * 2.2)
	var slow := sin(Poses.beat_of(time) * 1.1)
	_wave(pose, false, wave)
	pose.left_arm = 0.5 + slow * 0.08
	pose.left_elbow = 0.55 - slow * 0.2
	pose.left_elbow_way = 0.5
	pose.rise = on * -0.008 * (1.0 + wave)
	_on(pose, on * (0.85 + slow * 0.15))
	# Its shoulder lifts, and its head stays nearly upright
	pose.chest_sway = -0.2 + wave * 0.03
	pose.chest_twist = 0.12 + slow * 0.05
	pose.tilt = -0.05 - wave * 0.03
	# The tail joins in
	Poses.raise(pose)
	pose.tail_wag = wave * -0.45


# With both, from one foot to the other
static func _wave_2(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.1, time, 0.3)
	var side := sin(Poses.beat_of(time) * 1.2)
	_wave(pose, true, -side, side * -0.06)
	_wave(pose, false, side, side * 0.06)
	pose.rise = on * -0.012 * absf(side)
	_on(pose, -side * on)
	pose.sway = side * -0.02
	pose.chest_sway = side * 0.1
	pose.tilt = side * 0.08
	pose.tail_wag = side * 0.35


# Jumping, to be seen from far away, with the other paw on its hip
static func _wave_3(pose: Joints, time: float, _effort: float) -> void:
	var wave := sin(Poses.beat_of(time) * 2.6)
	var up := _jumps(pose, Poses.beat_of(time) * 0.95, 0.11, 1.0, 0.7)
	Arms.left(pose, Arms.HIP, Poses.smooth(0.0, 0.3, time))
	pose.left_elbow -= up * 0.15
	_wave(pose, false, wave, 0.12)
	pose.chest_sway = -0.18 + wave * 0.04
	pose.chest_lean -= 0.06
	pose.tilt = -0.04
	pose.tail_wag = sin(Poses.beat_of(time) * 1.3) * 0.35


# Only a little one, with a heel up behind it
static func _wave_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.15, 2.05, time, 0.35)
	var wave := sin(Poses.beat_of(time) * 3.2) * Poses.held(0.15, 2.0, time, 0.25)
	pose.left_arm = 0.4
	pose.left_arm_swing = 0.3 * on
	pose.left_elbow = 0.4 + 0.4 * on
	pose.left_elbow_way = Poses.ELBOW_UP * 0.5
	_wave(pose, false, wave * 0.6, -0.12)
	pose.shift = on * -OVER
	pose.chest_sway = -0.06
	pose.tilt = -0.1 + wave * 0.02
	pose.chest_lean = on * 0.07
	pose.twist = sin(time * 3.0) * 0.08 * on
	pose.rise = sin(time * 6.0) * 0.004 * on
	Footwork.put(pose, false, HOME_OUT * on * 1.5)
	_kicks_back(pose, true, on)
	pose.tail_wag = wave * 0.3


# All of it goes along, slowly, as if someone was on a ship
static func _wave_5(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.1, time, 0.3)
	var side := sin(Poses.beat_of(time) * 0.9)
	# The elbow leads, and the paw comes after it
	_wave(pose, false, sin(Poses.beat_of(time) * 0.9 - 0.7), side * 0.12)
	pose.left_arm = 0.7 - side * 0.15
	pose.left_elbow = 0.85 + side * 0.2
	pose.left_elbow_way = 0.6
	pose.rise = on * -0.014 * cos(Poses.beat_of(time) * 1.8)
	_on(pose, on * -side)
	pose.chest_sway = -0.14 + side * -0.08
	pose.tilt = -0.03 + side * -0.05
	Poses.raise(pose)
	pose.tail_wag = side * 0.3


# From wide feet, with the whole arm going over
static func _wave_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.15, time, 0.4)
	var side := sin(Poses.beat_of(time) * 1.4)
	var after := sin(Poses.beat_of(time) * 1.4 - 0.8)
	_wave(pose, false, after * 0.8, side * -0.22)
	Arms.left(pose, Arms.HIP, on)
	pose.shift = on * side * 0.035
	pose.chest_sway = -0.16 + side * 0.09
	pose.chest_twist = 0.1 - side * 0.08
	pose.rise = on * -0.012
	pose.tilt = -0.04 - after * 0.05
	var out := on * STEP
	Footwork.put(pose, true, Vector4(out, 0, 0.3 * on, 0), 0.04 * sin(on * PI))
	Footwork.put(pose, false, Vector4(out, 0, 0.3 * on, 0), 0.04 * sin(on * PI))
	# A foot that comes up as the arm goes over to the other side
	_lifts(pose, side * on, 0.8)
	pose.tail_wag = side * -0.4


# First with one paw and then with the other, and onto the other foot for it
static func _wave_7(pose: Joints, time: float, _effort: float) -> void:
	var other := Poses.smooth(0.95, 1.3, time)
	var wave := sin(Poses.beat_of(time) * 2.6)
	var side := 1.0 - other * 2.0
	var on := Poses.held(0.0, 2.1, time, 0.3)
	_wave(pose, false, wave)
	pose.right_arm = lerpf(pose.right_arm, 0.55, other)
	pose.right_elbow = lerpf(pose.right_elbow, 0.5, other)
	pose.left_arm = lerpf(0.55, WAVES, other)
	pose.left_arm_swing = other * WAVES_BACK
	pose.left_elbow = lerpf(0.5, WAVES_FOLDED - wave * WAVES_SWINGS, other)
	pose.left_elbow_way = WAVES_WAY
	pose.rise = Poses.during(0.9, 1.35, time) * -0.022
	_on(pose, side * on)
	pose.chest_sway = side * -0.18
	pose.chest_twist = side * 0.12
	pose.tilt = side * -0.04
	pose.tail_wag = wave * 0.35


# --- Bowing

# One paw on its belly, the other one out of the way, and a foot back
static func _bow_1(pose: Joints, time: float, _effort: float) -> void:
	var steps := Poses.held(0.0, 2.15, time, 0.35)
	var down := Poses.held(0.15, 2.0, time, 0.5)
	pose.lean = down * 0.24
	pose.chest_lean = down * 0.5
	pose.nod = down * 0.22
	pose.rise = down * -0.016
	pose.squash = down * -0.035
	pose.shift = steps * 0.02
	Arms.right(pose, Arms.BELLY, Poses.held(0.0, 2.1, time, 0.3))
	pose.left_arm = 0.4 + down * 0.8
	pose.left_arm_swing = down * 0.6
	pose.left_elbow = 0.3 + down * 0.35 + Poses.during(0.3, 0.9, time) * 0.3
	Footwork.put(pose, true, Vector4(0, 0, steps * 0.15, 0))
	Footwork.put(pose, false, Vector4(0, steps * -0.095, steps * 0.15, steps * -0.45), 0.035 * sin(steps * PI))
	pose.tail_lift = down * 0.22
	_stirs(pose, time, down)


# Paws out and one foot behind the other, as with a dress
static func _bow_2(pose: Joints, time: float, _effort: float) -> void:
	var steps := Poses.held(0.0, 2.15, time, 0.4)
	var down := Poses.held(0.2, 2.0, time, 0.5)
	var swishes := sin(time * 5.0) * 0.08 * down
	pose.right_arm = 0.5 + down * 0.15 + swishes
	pose.left_arm = 0.5 + down * 0.15 - swishes
	pose.right_arm_swing = 0.1
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_elbow = 0.2 + down * 1.15
	pose.left_elbow = pose.right_elbow
	pose.right_elbow_way = Poses.ELBOW_UP * 0.8
	pose.left_elbow_way = pose.right_elbow_way
	pose.rise = down * -0.03
	pose.squash = down * -0.04
	pose.shift = steps * -0.02
	pose.chest_lean = down * 0.22
	pose.nod = down * 0.2
	pose.tilt = down * 0.14
	Footwork.put(pose, true, Vector4(steps * -0.055, steps * -0.095, steps * 0.1, steps * -0.5), 0.035 * sin(steps * PI))
	Footwork.put(pose, false, Vector4(0, 0, steps * 0.35, 0))
	pose.tail_wag = sin(time * 5.0) * 0.25
	_stirs(pose, time, down)


# Quick and proper, with its heels together and its paws behind its back
static func _bow_3(pose: Joints, time: float, _effort: float) -> void:
	var down := Poses.held(0.15, 1.0, time, 0.3) + Poses.held(1.2, 2.0, time, 0.3) * 0.6
	var on := Poses.held(0.0, 2.2, time, 0.35)
	# Up on its toes before each of them
	var tips := Poses.during(0.0, 0.35, time) * 0.6 + Poses.during(0.8, 1.35, time)
	Arms.both(pose, Arms.BEHIND, Poses.held(0.0, 2.2, time, 0.45))
	pose.lean = down * 0.2
	pose.chest_lean = down * 0.4 - tips * 0.06
	pose.nod = down * 0.26 - tips * 0.04
	pose.squash = tips * 0.025 - down * 0.035
	_tiptoes(pose, tips, on * 0.35)
	# One foot after the other goes out, and back until its heel is at the other one
	Footwork.raise(pose, false, Poses.during(0.0, 0.4, time), -0.1, 0.1, 0.025, 0.5)
	Footwork.raise(pose, true, Poses.during(0.85, 1.25, time), -0.1, 0.1, 0.025, 0.5)
	pose.tail_lift = 0.08 + down * 0.25


# As on a stage: a paw that rolls down from above, over a heel put ahead
static func _bow_4(pose: Joints, time: float, _effort: float) -> void:
	var steps := Poses.held(0.0, 2.15, time, 0.4)
	var down := Poses.held(0.45, 2.0, time, 0.55)
	var rolls := (time - 0.45) * 8.0
	var on := steps * (1.0 - down * 0.35)
	pose.surge = down * -0.025
	pose.shift = steps * -0.025
	pose.rise = down * -0.024
	pose.squash = down * -0.035
	pose.lean = down * 0.16
	pose.chest_lean = down * 0.46 - steps * 0.06
	pose.nod = down * 0.2 - (steps - down) * 0.1
	pose.chest_twist = steps * 0.14 - down * 0.3
	pose.right_arm = lerpf(0.45, 1.3, on) - down * 0.45
	pose.right_arm_swing = down * -0.45
	pose.right_elbow = lerpf(0.4, 0.95, steps) + down * sin(rolls) * 0.3
	pose.right_elbow_way = lerpf(Poses.ELBOW_UP * 0.85, cos(rolls) * 0.5, down)
	pose.left_arm = 0.45 + steps * 0.4
	pose.left_arm_swing = steps * 0.4 + down * 0.25
	pose.left_elbow = 0.35 + steps * 0.8
	pose.left_elbow_way = 0.6
	Footwork.put(pose, true, Vector4(steps * 0.03, steps * 0.09, steps * 0.3, steps * 0.45), 0.035 * sin(steps * PI))
	Footwork.put(pose, false, Vector4(0, 0, steps * 0.3, 0))
	pose.tail_lift = down * 0.3


# One for each side of the audience, with a paw on its heart
static func _bow_5(pose: Joints, time: float, _effort: float) -> void:
	var first := Poses.held(0.05, 1.1, time, 0.35)
	var second := Poses.held(1.05, 2.1, time, 0.35)
	var down := first + second
	var side := first - second
	var on := Poses.held(0.0, 2.15, time, 0.3)
	Arms.right(pose, Arms.BELLY, on)
	pose.left_arm = 0.45 + on * 0.35 + down * 0.15
	pose.left_arm_swing = on * 0.3
	pose.left_elbow = 0.35 + on * 0.3 + down * 0.4
	pose.left_elbow_way = 0.7
	pose.twist = side * 0.28
	pose.chest_twist = side * 0.16
	pose.lean = down * 0.12
	pose.chest_lean = down * 0.42
	pose.nod = down * 0.18
	pose.rise = down * -0.016
	pose.squash = down * -0.035
	_on(pose, side)
	pose.tail_wag = side * 0.35
	pose.tail_lift = down * 0.15


# --- Yes and no

static func _yes_1(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.65, time, 0.25)
	var nod := maxf(0.0, sin(Poses.beat_of(time) * 1.9)) * Poses.held(0.0, 1.6, time, 0.15)
	var side := sin(Poses.beat_of(time) * 0.95)
	pose.nod = nod * 0.34 - 0.06
	pose.chest_lean = nod * 0.1
	pose.rise = nod * -0.016
	pose.squash = nod * -0.03
	_on(pose, on * side * 0.9)
	pose.right_arm = 0.4 + nod * 0.06
	pose.left_arm = 0.4 + nod * 0.06
	pose.right_elbow = 0.55 + nod * 0.45 + side * 0.12
	pose.left_elbow = 0.55 + nod * 0.45 - side * 0.12
	pose.right_elbow_way = 0.35
	pose.left_elbow_way = 0.35


# With all of it, jumping, and its fists going along
static func _yes_2(pose: Joints, time: float, _effort: float) -> void:
	var nod := _jumps(pose, Poses.beat_of(time) * 1.15, 0.06, 1.0, 0.8)
	pose.nod = 0.26 - nod * 0.36
	pose.chest_lean += 0.1 - nod * 0.12
	_fists(pose, Poses.held(0.0, 1.7, time, 0.2))
	pose.right_elbow += nod * 0.35 - 0.1
	pose.left_elbow = pose.right_elbow
	pose.right_arm += nod * 0.15
	pose.left_arm += nod * 0.15
	pose.tail_lift = 0.1 + nod * 0.15


# Got it: a paw up, and pulled down as its knee comes up
static func _yes_3(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.65, time, 0.22)
	var pulled := Poses.smooth(0.42, 0.58, time)
	pose.left_elbow = 0.4 + on * 0.5 + pulled * on * 0.4
	pose.left_elbow_way = 0.3
	_up(pose, false, 0.2, on)
	_pull(pose, on * pulled)
	var again := absf(sin((time - 0.58) * 9.0)) * pulled * on
	pose.right_elbow -= again * 0.25
	pose.nod = -0.08 * on + pulled * on * (0.12 + again * 0.1)
	pose.rise = on * (0.012 * (1.0 - pulled) - 0.018 * pulled * (1.0 - again * 0.5))
	pose.chest_twist = on * (0.14 - pulled * 0.3)
	pose.chest_lean = pulled * on * 0.12
	pose.shift = on * -OVER * 0.8
	_tiptoes(pose, on * (1.0 - pulled) * 0.7)
	pose.rise -= on * (1.0 - pulled) * 0.015
	pose.right_leg_turn = on * pulled * 0.25
	_stamps(pose, true, Poses.during(0.38, 0.95, time))
	pose.tail_lift = on * 0.2


static func _pull(pose: Joints, share: float) -> void:
	pose.right_arm = lerpf(pose.right_arm, 0.55, share)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, 0.35, share)
	pose.right_elbow = lerpf(pose.right_elbow, 1.75, share)
	pose.right_elbow_way = lerpf(pose.right_elbow_way, 0.15, share)


# Clapping for it, with a heel up for each of them, and nodding along
static func _yes_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.65, time, 0.22)
	var claps := absf(sin(Poses.beat_of(time) * 1.25))
	var side := sin(Poses.beat_of(time) * 1.25)
	Arms.clap(pose, claps, on)
	pose.nod = on * (0.2 - claps * 0.26)
	pose.tilt = on * side * 0.08
	pose.rise = on * -0.018 * (1.0 - claps)
	pose.chest_sway = on * side * 0.05
	_on(pose, on * side)
	pose.tail_wag = side * 0.4


# Eager, up on its toes and from one foot to the other, with its elbows out and paws that go up as the head goes down
static func _yes_5(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.65, time, 0.22)
	var nod := 0.5 - 0.5 * cos(Poses.beat_of(time) * 2.4)
	var side := sin(Poses.beat_of(time) * 1.2)
	_both(pose, 0.8, -0.2, 1.05 - nod * 0.35, 0.3, on)
	pose.left_elbow += on * side * 0.12
	pose.right_elbow -= on * side * 0.12
	pose.shift = on * side * OVER * 0.8
	_tiptoes(pose, on * (0.35 + nod * 0.65), -0.1)
	_lifts(pose, on * side)
	pose.nod = on * (0.24 - nod * 0.34)
	pose.chest_lean = on * (0.14 - nod * 0.12)
	pose.twist = on * side * 0.08
	pose.tail_wag = side * 0.35


# Of course: a foot ahead, a paw that offers it, and two deep nods
static func _yes_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.65, time, 0.3)
	var gives := Poses.held(0.3, 1.6, time, 0.35)
	var nod := Poses.during(0.25, 0.8, time) + Poses.during(0.8, 1.35, time) * 0.7
	Arms.right(pose, Arms.BELLY, on * (1.0 - gives))
	pose.right_arm = lerpf(pose.right_arm, 0.75, gives)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, -0.3, gives)
	pose.right_elbow = lerpf(pose.right_elbow, 1.0 - nod * 0.2, gives)
	pose.right_elbow_way = lerpf(pose.right_elbow_way, OFFERS_WAY, gives)
	Arms.left(pose, Arms.HIP, on)
	pose.surge = on * 0.02
	pose.shift = on * -0.02
	pose.rise = nod * -0.018
	pose.squash = nod * -0.035
	pose.nod = nod * 0.32 - on * 0.04
	pose.chest_lean = nod * 0.12
	pose.chest_twist = gives * -0.14 + (on - gives) * 0.1
	Footwork.put(pose, false, Vector4(0.02 * on, 0.095 * on, 0.2 * on, 0), 0.04 * sin(on * PI))
	Footwork.put(pose, true, Vector4(0, 0, 0.25 * on, on * -0.25))
	pose.tail_lift = on * 0.15


# Me too: a paw that pats its chest, from one foot to the other
static func _yes_7(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.65, time, 0.25)
	var pats := maxf(0.0, sin(Poses.beat_of(time) * 2.0))
	var side := sin(Poses.beat_of(time) * 1.0)
	Arms.right(pose, Arms.CLASPED, on)
	pose.right_elbow -= on * pats * 0.3
	pose.left_arm = 0.45 + on * 0.2 + side * 0.1
	pose.left_elbow = 0.5 + on * (0.5 + side * 0.2)
	pose.left_elbow_way = OFFERS_WAY
	pose.nod = on * (pats * 0.26 - 0.06)
	pose.tilt = on * side * 0.07
	pose.chest_twist = on * side * 0.1
	pose.rise = on * pats * -0.014
	_on(pose, on * side)
	pose.tail_wag = side * 0.4


# Its head one way, and its hips the other
static func _no_1(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.2)
	var side := sin(Poses.beat_of(time) * 1.5) * Poses.held(0.0, 1.8, time, 0.15)
	pose.head_turn = side * 0.42
	pose.chest_twist = side * -0.1
	pose.nod = 0.05
	pose.right_arm = 0.4 + side * 0.08
	pose.left_arm = 0.4 - side * 0.08
	pose.right_elbow = 0.6 + side * 0.25
	pose.left_elbow = 0.6 - side * 0.25
	pose.right_elbow_way = 0.4
	pose.left_elbow_way = 0.4
	pose.rise = on * -0.008
	_on(pose, side * -0.9)
	pose.tail_swing = side * 0.3


# Both lower arms going along ahead of its chest, and one foot up after the other: no no no
static func _no_2(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.2)
	var side := sin(Poses.beat_of(time) * 1.8) * on
	pose.head_turn = side * -0.36
	_fists(pose, on)
	pose.left_elbow_way = side * 0.6
	pose.right_elbow_way = side * -0.6
	pose.chest_lean = -0.06
	pose.twist = side * 0.16
	pose.chest_twist = side * -0.18
	pose.rise = on * -0.006
	pose.shift = side * -OVER * 0.7
	Footwork.put(pose, true, Vector4(0.01 * on, 0, side * 0.3, on * -0.25))
	Footwork.put(pose, false, Vector4(0.01 * on, 0, side * -0.3, on * -0.25))
	_lifts(pose, -side)
	pose.tail_wag = side * 0.3


# Crossed, and that's it: both arms go apart, and a foot goes down
static func _no_3(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.25)
	var apart := Poses.smooth(0.5, 0.75, time)
	pose.right_arm = 0.35
	pose.left_arm = 0.35
	Arms.fold(pose, on * (1.0 - apart))
	var side := sin(time * 13.0) * on
	pose.left_arm = lerpf(pose.left_arm, 1.05, on * apart)
	pose.right_arm = lerpf(pose.right_arm, 1.05, on * apart)
	pose.left_elbow = lerpf(pose.left_elbow, 0.75 + side * 0.14, on * apart)
	pose.right_elbow = lerpf(pose.right_elbow, 0.75 - side * 0.14, on * apart)
	pose.head_turn = side * 0.3
	pose.nod = on * 0.08
	pose.chest_lean = on * (0.06 - apart * 0.12)
	var wide := on * apart
	pose.shift = on * (Poses.during(0.3, 0.8, time) * 0.025 + side * apart * 0.012)
	pose.rise = Poses.during(0.62, 1.0, time) * -0.022 - wide * 0.008
	Footwork.put(pose, true, Vector4(wide * 0.02, 0, on * 0.2, 0))
	Footwork.put(pose, false, Vector4(wide * STEP, 0, on * 0.3, 0), Poses.during(0.4, 0.78, time) * 0.06)
	pose.tail_swing = on * apart * 0.5


# A paw going from side to side, and toes that tap: not like this
static func _no_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.25)
	var side := sin(Poses.beat_of(time) * 2.1) * on
	Arms.left(pose, Arms.HIP, on)
	pose.right_arm = 0.3 + on * 0.5
	pose.right_arm_swing = on * -0.3
	pose.right_elbow = 0.2 + on * 1.5
	pose.right_elbow_way = on * (Poses.ELBOW_UP * 0.62 + side * 0.32)
	pose.head_turn = side * -0.16
	pose.tilt = on * 0.12
	pose.chest_lean = on * 0.08
	pose.nod = on * 0.06
	pose.shift = on * OVER
	pose.sway = on * -0.03
	pose.chest_sway = on * 0.05
	Footwork.put(pose, true, HOME_OUT * on * 1.5)
	_taps(pose, false, on, maxf(0.0, side))
	pose.tail_swing = side * 0.4


# Keeping it off with both paws, which cross and go apart again, and a step back from it
static func _no_5(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.25)
	var side := sin(Poses.beat_of(time) * 1.5) * on
	_both(pose, 0.95, -0.35, 1.2 + side * 0.3, 0.35, on)
	pose.head_turn = sin(Poses.beat_of(time) * 0.75) * 0.34 * on
	pose.chest_lean = on * -0.1
	pose.nod = on * -0.05
	pose.surge = on * -0.045
	pose.rise = on * -0.012
	pose.shift = on * -0.018
	Footwork.put(pose, false, Vector4(on * 0.015, on * -0.1, on * 0.25, 0), 0.04 * sin(on * PI))
	Footwork.put(pose, true, Vector4(0, 0, 0, on * (0.4 + side * 0.3)))
	pose.tail_swing = side * 0.4


# No, no and no, with a foot that comes down for each of them
static func _no_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.25)
	var side := sin(Poses.beat_of(time) * 1.05)
	var foot := pow(absf(side), 0.7) * on
	_both(pose, 0.7, 0.25, 1.1, -0.2, on)
	pose.left_elbow += on * side * 0.25
	pose.right_elbow -= on * side * 0.25
	pose.left_arm_swing -= on * side * 0.2
	pose.right_arm_swing += on * side * 0.2
	pose.head_turn = sin(Poses.beat_of(time) * 2.1) * 0.34 * on
	pose.nod = on * 0.1
	pose.chest_lean = on * 0.1
	pose.shift = on * side * -OVER
	pose.rise = on * -0.02 * (1.0 - foot)
	pose.squash = on * (foot * 0.05 - 0.035)
	_stamps(pose, true, foot if side > 0.0 else 0.0)
	_stamps(pose, false, foot if side < 0.0 else 0.0)
	pose.tail_swing = side * 0.5


# Eww: pushing it away to one side, with its face to the other and a foot off the ground
static func _no_7(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.8, time, 0.3)
	var away := Poses.held(0.25, 1.75, time, 0.25)
	var shudders := sin(Poses.beat_of(time) * 4.0) * Poses.held(0.4, 1.5, time, 0.3)
	_both(pose, 0.75, -0.55, 1.35, 0.1, on)
	pose.left_elbow -= away * (0.55 - shudders * 0.12)
	pose.right_elbow -= away * (0.35 + shudders * 0.12)
	pose.left_arm += away * 0.2
	pose.chest_twist = away * 0.24
	pose.head_turn = away * -0.42 + shudders * 0.05
	pose.tilt = away * -0.08
	pose.nod = on * -0.04
	pose.shift = on * -OVER
	pose.chest_lean = away * -0.08
	pose.chest_sway = away * 0.08
	pose.rise = shudders * 0.003
	Footwork.put(pose, false, HOME_OUT * on * 1.5)
	_folds(pose, true, away)
	pose.tail_puff = on * 0.3
	pose.tail_swing = away * -0.4
	_stirs(pose, time, away)


# --- Who knows

static func _shrug_1(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.05, 1.7, time)
	# Shoulders come down a little and go up again
	var again := Poses.during(0.7, 1.2, time)
	_offer(pose, up * (1.0 - again * 0.25), 1.0, 1.0 - again * 0.12)
	pose.nod = up * 0.06 + again * 0.04
	pose.tilt = up * 0.24 - again * 0.08
	pose.chest_sway = up * -0.05
	pose.rise = up * 0.006 - again * 0.014
	pose.squash = up * 0.025 - again * 0.045
	_on(pose, up)


# Looking to either side, with its paws going up and down and its weight along
static func _shrug_2(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.05, 1.7, time)
	var side := sin(time * 7.0) * 0.16
	var looks := sin(time * 3.6)
	_offer(pose, up)
	pose.left_elbow += up * side
	pose.right_elbow -= up * side
	pose.head_turn = looks * 0.3 * up
	pose.chest_twist = looks * 0.1 * up
	pose.chest_lean = up * -0.08
	pose.tilt = up * -0.1
	pose.rise = up * -0.01 * absf(looks)
	pose.squash = up * (0.025 - absf(looks) * 0.015)
	_on(pose, up * looks)


# With only one paw, and the other on its hip
static func _shrug_3(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.05, 1.7, time)
	var again := Poses.during(0.6, 1.15, time)
	_offer(pose, up, 0.0, 1.0 - again * 0.3)
	Arms.left(pose, Arms.HIP, up)
	pose.shift = up * OVER
	pose.sway = up * 0.05
	pose.chest_sway = up * -0.12
	pose.tilt = up * 0.2 - again * 0.06
	pose.head_turn = up * -0.15 + again * 0.12
	pose.rise = again * -0.012
	pose.squash = up * 0.025 - again * 0.045
	Footwork.put(pose, true, Vector4(0, 0, up * 0.2, 0))
	Footwork.put(pose, false, Vector4(up * 0.045, up * 0.085, up * 0.35, up * 0.6), 0.03 * sin(up * PI))
	pose.tail_swing = up * 0.4


# Twice, up on its toes, and shaking its head
static func _shrug_4(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.05, 1.75, time, 0.25)
	var again := 1.0 - Poses.during(0.65, 1.05, time) * 0.6
	_offer(pose, up * again)
	_tiptoes(pose, up * (again - 0.4) / 0.6)
	pose.rise -= up * (1.0 - again) * 0.03
	pose.squash = up * (0.025 - (1.0 - again) * 0.09)
	# Down again from one foot to the other
	_lifts(pose, sin(time * 9.0) * up, 0.7)
	pose.head_turn = sin(time * 9.0) * 0.16 * up
	pose.nod = up * -0.08
	pose.tail_lift = up * again * 0.2


# Arms wide, with both paws up and a heel behind it: nobody knows
static func _shrug_5(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.05, 1.7, time)
	var again := Poses.during(0.6, 1.2, time) * 0.18
	_both(pose, 0.95 + again, -0.1, 1.2 - again, 1.4, up)
	pose.nod = up * 0.06
	pose.tilt = up * 0.24
	pose.chest_sway = up * -0.05
	pose.shift = up * OVER
	pose.rise = again * 0.03
	pose.squash = up * 0.015 + again * 0.15
	Footwork.put(pose, true, HOME_OUT * up * 1.5)
	_kicks_back(pose, false, up * (0.75 + again))


# A paw at its head to think about it first, and then both of them out
static func _shrug_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 1.7, time, 0.25)
	var up := Poses.held(0.75, 1.7, time, 0.3)
	var thinks := Poses.held(0.0, 0.95, time, 0.28)
	var scratches := sin(time * 22.0) * 0.06
	_offer(pose, up)
	pose.left_arm = lerpf(pose.left_arm, 0.55, thinks)
	pose.left_elbow = lerpf(pose.left_elbow, 0.7, thinks)
	Fidgets.touch_head(pose, 0.0, thinks, Fidgets.BROW + scratches)
	pose.tilt = thinks * -0.14 + up * 0.2
	pose.nod = thinks * -0.05 + up * 0.07
	pose.head_turn = thinks * 0.16
	pose.rise = up * 0.004 - Poses.during(0.65, 1.05, time) * 0.02
	pose.squash = up * 0.025 - Poses.during(0.65, 1.05, time) * 0.045
	_on(pose, on * (thinks - up))
	pose.tail_swing = thinks * 0.4 - up * 0.3


# --- Kisses and love

# From the mouth, and off it goes from a flat paw, with a heel up behind it
static func _kiss_1(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.1, time, 0.3)
	var away := Poses.smooth(0.75, 1.15, time)
	Fidgets.touch_head(pose, 0.0, up * (1.0 - away), Fidgets.MOUTH)
	_send(pose, false, up * Poses.smooth(0.55, 0.8, time))
	pose.chest_lean = up * (-0.04 + away * 0.18)
	pose.nod = up * (0.06 - away * 0.14)
	pose.tilt = away * up * 0.14
	pose.left_arm = 0.35 + away * up * 0.35
	pose.left_arm_swing = away * up * 0.35
	pose.left_elbow = 0.4 + away * up * 0.5
	pose.left_elbow_way = 0.6
	pose.shift = up * -OVER
	pose.rise = Poses.during(0.5, 1.0, time) * -0.016 + away * up * 0.008
	Footwork.put(pose, false, Vector4(0, 0, up * 0.15, away * up * -0.2))
	_kicks_back(pose, true, away * up)
	Poses.raise(pose)
	_stirs(pose, time, away * up)


# One with either paw, and a jump to get it further
static func _kiss_2(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.1, time, 0.3)
	var away := Poses.smooth(0.7, 1.15, time)
	var jump := Poses.during(0.75, 1.2, time)
	Fidgets.touch_head(pose, up * (1.0 - away), up * (1.0 - away), Fidgets.MOUTH)
	_send(pose, true, up * Poses.smooth(0.5, 0.75, time), 0.35)
	_send(pose, false, up * Poses.smooth(0.5, 0.75, time), 0.35)
	pose.chest_lean = up * (0.02 + away * 0.1)
	pose.nod = up * (0.06 - away * 0.12)
	pose.rise = Poses.during(0.4, 0.8, time) * -0.026 - Poses.during(1.15, 1.55, time) * 0.026
	pose.squash = jump * 0.05 - (Poses.during(0.4, 0.8, time) + Poses.during(1.15, 1.55, time)) * 0.05
	Footwork.put(pose, true, Vector4(0, 0, up * -0.15, 0))
	Footwork.put(pose, false, Vector4(0, 0, up * -0.15, 0))
	pose.hop = jump * 0.08
	_kicks_back(pose, true, jump)
	_kicks_back(pose, false, jump * 0.8)
	Poses.raise(pose)
	_stirs(pose, time, away * up)


# Two of them, first to one side and then to the other, each from another foot
static func _kiss_3(pose: Joints, time: float, _effort: float) -> void:
	var first := Poses.held(0.0, 1.15, time, 0.25)
	var second := Poses.held(0.95, 2.15, time, 0.25)
	var away := Poses.smooth(0.45, 0.75, time)
	var away_too := Poses.smooth(1.4, 1.7, time)
	pose.left_elbow = 0.6
	pose.right_elbow = 0.6
	Fidgets.touch_head(pose, second * (1.0 - away_too), first * (1.0 - away), Fidgets.MOUTH)
	_send(pose, false, first * away, 0.4)
	_send(pose, true, second * away_too, 0.4)
	pose.twist = second * away_too * 0.18 - first * away * 0.18
	pose.tilt = first * away * 0.12 - second * away_too * 0.12
	pose.chest_lean = (first * away + second * away_too) * 0.12
	pose.shift = (second - first) * OVER
	pose.rise = Poses.during(0.3, 0.7, time) * -0.016 - Poses.during(1.25, 1.65, time) * 0.016
	_kicks_back(pose, true, first * away)
	_kicks_back(pose, false, second * away_too)
	Poses.raise(pose)
	pose.tail_wag = sin(time * 5.0) * 0.3


# A long one from both paws, up on its toes, and a wave after it
static func _kiss_4(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 1.35, time, 0.3)
	var away := Poses.smooth(0.6, 1.0, time)
	var waves := Poses.held(1.15, 2.15, time, 0.3)
	Fidgets.touch_head(pose, up * (1.0 - away), up * (1.0 - away), Fidgets.MOUTH)
	pose.left_elbow = 0.5
	pose.right_elbow = 0.5
	_send(pose, true, up * Poses.smooth(0.4, 0.65, time), 0.25)
	_send(pose, false, up * Poses.smooth(0.4, 0.65, time), 0.25)
	pose.raised_stretch = waves * WAVES_STRETCH
	pose.right_arm = lerpf(pose.right_arm, WAVES, waves)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, WAVES_BACK, waves)
	pose.right_elbow = lerpf(pose.right_elbow, WAVES_FOLDED + sin(Poses.beat_of(time) * 2.8) * WAVES_SWINGS * 0.8, waves)
	pose.right_elbow_way = waves * WAVES_WAY
	_tiptoes(pose, up * away * (1.0 - waves))
	pose.rise -= Poses.during(0.25, 0.65, time) * 0.02
	pose.surge = up * away * 0.015
	pose.hop = Poses.during(0.6, 0.95, time) * 0.05
	pose.squash = (Poses.during(0.6, 0.95, time) - Poses.during(0.25, 0.65, time)) * 0.045
	pose.chest_lean = up * (away * 0.16 - 0.03)
	pose.nod = up * (0.06 - away * 0.12)
	pose.chest_sway = waves * -0.16
	pose.tilt = waves * -0.04
	_kicks_back(pose, true, Poses.held(0.6, 1.2, time, 0.25) * 0.8)
	if waves > 0.0: _on(pose, waves)
	Poses.raise(pose)
	pose.tail_wag = waves * sin(time * 9.0) * 0.3


# Wound up and thrown, with a foot ahead for it
static func _kiss_5(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 0.75, time, 0.25)
	var winds := Poses.held(0.55, 1.15, time, 0.25)
	var throws := Poses.held(0.95, 2.1, time, 0.28)
	var on := Poses.held(0.0, 2.15, time, 0.3)
	Fidgets.touch_head(pose, 0.0, up, Fidgets.MOUTH)
	pose.raised_stretch = winds * 0.3
	pose.right_arm = 0.45 + winds * 0.95 + throws * 0.5
	pose.right_arm_swing = winds * 0.2 - throws * 1.1
	pose.right_elbow = 0.5 + winds * 0.6 + throws * 0.15
	pose.right_elbow_way = winds * Poses.ELBOW_UP * 0.8
	pose.left_arm = 0.45 + winds * 0.3 + throws * 0.25
	pose.left_arm_swing = winds * -0.4 + throws * 0.4
	pose.left_elbow = 0.5 + winds * 0.3 + throws * 0.25
	pose.left_elbow_way = 0.5
	pose.chest_twist = winds * -0.3 + throws * 0.26
	pose.chest_lean = winds * -0.1 + throws * 0.18
	pose.nod = throws * -0.1
	pose.surge = throws * 0.03 - winds * 0.02
	pose.shift = winds * (1.0 - throws) * -OVER + throws * 0.02
	pose.rise = winds * -0.014 - throws * 0.012
	Footwork.put(pose, false, Vector4(0, 0, on * 0.2, throws * -0.45))
	Footwork.put(pose, true, Vector4(0, throws * 0.095, on * 0.1, 0))
	_folds(pose, true, winds * (1.0 - throws))
	Poses.raise(pose)
	_stirs(pose, time, throws)


## A paw that goes out to who it's for, up to `side` from straight ahead.
static func _send(pose: Joints, is_left: bool, share: float, side := 0.15) -> void:
	if is_left:
		pose.left_arm = lerpf(pose.left_arm, 0.9 + side, share)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, -1.2, share)
		pose.left_elbow = lerpf(pose.left_elbow, 0.8, share)
	else:
		pose.right_arm = lerpf(pose.right_arm, 0.9 + side, share)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, -1.2, share)
		pose.right_elbow = lerpf(pose.right_elbow, 0.8, share)


# Paws at its cheeks, swaying from one foot to the other
static func _love_1(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.7, time)
	var side := sin(time * 3.4) * up
	Fidgets.touch_head(pose, up, up, Fidgets.CHEEK)
	pose.rise = -0.01 * absf(side)
	_on(pose, side)
	pose.chest_sway = side * 0.12
	pose.tilt = side * 0.12
	Poses.raise(pose)
	pose.tail_wag = side * 0.4


# Paws at its heart, and little jumps with one heel up after the other
static func _love_2(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.7, time)
	var hops := Poses.bounce(pose, Poses.beat_of(time) * 0.9, 0.045)
	var is_left := int(time * 1.8) % 2 == 0
	pose.rise = minf(0.0, pose.squash) * KNEES_GIVE
	pose.squash *= JUMPS_GIVE
	Arms.both(pose, Arms.CLASPED, up)
	pose.left_elbow -= hops * 0.2
	pose.right_elbow -= hops * 0.2
	_kicks_back(pose, is_left, hops)
	_folds(pose, not is_left, hops * 0.4)
	pose.tilt = sin(time * 2.6) * 0.16
	pose.chest_twist = sin(time * 2.6) * 0.16
	pose.nod = -0.04
	Poses.raise(pose)
	pose.tail_tip = 0.7


# From its heart to everyone: paws together, and then wide apart, with a foot ahead for each
static func _love_3(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.7, time)
	# Twice, as once is not enough
	var first := Poses.held(0.6, 1.45, time, 0.3)
	var second := Poses.held(1.75, 2.7, time, 0.3)
	var gives := first + second
	Arms.both(pose, Arms.CLASPED, up * (1.0 - gives))
	pose.left_arm = lerpf(pose.left_arm, 1.15, gives)
	pose.right_arm = lerpf(pose.right_arm, 1.15, gives)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, -0.45, gives)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, -0.45, gives)
	pose.left_elbow = lerpf(pose.left_elbow, 0.75, gives)
	pose.right_elbow = lerpf(pose.right_elbow, 0.75, gives)
	pose.chest_lean = up * 0.1 - gives * 0.16
	pose.nod = up * 0.1 - gives * 0.18
	pose.surge = gives * 0.022
	pose.rise = up * -0.014 + gives * 0.02
	Footwork.put(pose, true, Vector4(0.01 * first, 0.095 * first, 0.2 * first, -0.4 * second), 0.04 * sin(first * PI))
	Footwork.put(pose, false, Vector4(0.01 * second, 0.095 * second, 0.2 * second, -0.4 * first), 0.04 * sin(second * PI))
	Poses.raise(pose)
	pose.tail_wag = sin(time * 6.0) * 0.35


# Holding itself, as nobody else is close enough, and turning from one foot to the other
static func _love_4(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.7, time)
	var side := sin(time * 2.9) * up
	var squeezes := Poses.during(0.8, 1.4, time) + Poses.during(1.7, 2.3, time)
	Arms.fold(pose, up)
	pose.left_elbow += squeezes * 0.12
	pose.right_elbow += squeezes * 0.12
	pose.twist = side * 0.24
	pose.chest_twist = side * 0.1
	pose.tilt = up * 0.16 + side * 0.06
	pose.nod = up * 0.1
	pose.squash = squeezes * -0.02
	pose.rise = squeezes * -0.014 + up * 0.006
	pose.shift = side * OVER
	Footwork.put(pose, true, Vector4(0, 0, up * -0.2 + side * 0.22, up * -0.25 + minf(0.0, side) * 0.2))
	Footwork.put(pose, false, Vector4(0, 0, up * -0.2 - side * 0.22, up * -0.25 - maxf(0.0, side) * 0.2))
	_lifts(pose, side)
	Poses.raise(pose)
	pose.tail_tip = 0.7


# Swaying with open paws beside its cheeks, as if it held its own happy face
static func _love_5(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.7, time)
	var side := sin(time * 3.4) * up
	_both(pose, 0.95, -0.15, 1.45 + side * 0.12, 1.15, up)
	pose.chest_sway = side * 0.12
	pose.tilt = side * 0.12
	pose.rise = up * 0.012 - absf(side) * 0.012
	pose.shift = side * OVER
	Footwork.put(pose, true, HOME_OUT * up)
	Footwork.put(pose, false, HOME_OUT * up)
	# The free leg swings out, and in again
	Footwork.raise(pose, side < 0.0, absf(side), -0.1, 0.15, 0.03, 0.6)
	Poses.raise(pose)
	pose.tail_wag = side * 0.4


# Both paws on its chest, where its heart beats down to its knees
static func _love_6(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.7, time)
	var beats := pow(absf(sin(Poses.beat_of(time) * 0.8)), 6.0) * up
	var slow := sin(time * 2.6)
	_both(pose, 0.75, -0.25, 1.7 - beats * 0.4, -0.25, up)
	pose.chest_lean = up * -0.06 - beats * 0.05
	pose.squash = beats * 0.055
	pose.rise = up * -0.016 + beats * 0.026
	pose.tilt = slow * 0.14
	pose.chest_twist = slow * 0.12
	pose.shift = up * slow * OVER * 0.8
	pose.nod = -0.04
	Footwork.put(pose, true, Vector4(0, 0, up * -0.3, beats * -0.6))
	Footwork.put(pose, false, Vector4(0, 0, up * -0.3, beats * -0.6))
	_lifts(pose, up * slow, 0.8)
	Poses.raise(pose)
	pose.tail_tip = 0.7


# Once around on its toes, with its heart in its paws, and then it's all yours
static func _love_7(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time)
	var winds := Poses.held(0.05, 0.75, time, 0.3)
	var around := Poses.smooth(0.5, 1.5, time)
	var spins := Poses.held(0.45, 1.6, time, 0.3)
	var gives := Poses.held(1.45, 2.7, time, 0.35)
	var sways := sin((time - 1.45) * 5.0) * gives
	pose.twist = winds * -0.35 * (1.0 - around) + (around * TAU if around < 1.0 else 0.0)
	pose.loose = Poses.held(0.5, 1.5, time, 0.1)
	pose.hop = spins * 0.02
	pose.rise = winds * (1.0 - spins) * -0.024 - gives * 0.008
	Arms.both(pose, Arms.CLASPED, on)
	_offer_from(pose, gives)
	pose.left_elbow += sways * 0.12
	pose.right_elbow -= sways * 0.12
	pose.chest_lean = gives * 0.06
	pose.nod = gives * -0.04
	pose.tilt = sways * 0.12
	pose.shift = sways * 0.025
	Footwork.put(pose, true, Vector4(0, 0, gives * 0.1, spins * -0.5 + minf(0.0, sways) * 0.45), spins * -0.02)
	Footwork.put(pose, false, Vector4(0, 0, gives * 0.1, spins * -0.5 - maxf(0.0, sways) * 0.45), spins * -0.02)
	Poses.raise(pose)
	pose.tail_wag = sways * 0.4


## From wherever its arms are to open paws ahead of it.
static func _offer_from(pose: Joints, share: float) -> void: _both(pose, 0.85, -0.55, 0.9, 0.6, share)


# --- Shy, always with its toes in

# Turning from side to side, with toes that dig into the ground
static func _shy_1(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time)
	var side := sin(time * 3.0)
	Arms.both(pose, Arms.CLASPED, Poses.smooth(0.0, 0.3, time))
	pose.left_elbow += side * 0.12
	pose.right_elbow -= side * 0.12
	pose.twist = side * 0.2
	pose.chest_twist = side * 0.16
	pose.nod = 0.15
	pose.tilt = 0.14
	pose.shift = on * -0.022
	pose.rise = on * -0.006
	Footwork.put(pose, true, Vector4(on * 0.03, on * 0.07, on * (0.1 + sin(time * 6.0) * 0.4), on * -0.35), 0.03 * sin(on * PI))
	Footwork.put(pose, false, Vector4(0, 0, on * -0.3, 0))
	pose.tail_lift = -0.15
	pose.tail_swing = 0.4


# Hiding its face down in its knees, and having a look after all
static func _shy_2(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 2.6, time)
	var looks := Poses.during(1.1, 1.9, time)
	Fidgets.touch_head(pose, up, up, Fidgets.EYE - looks * 0.7)
	# Down into its paws, which don't get up to its eyes
	pose.nod = up * (0.34 - looks * 0.3)
	pose.chest_lean = 0.05
	pose.twist = sin(time * 3.4) * 0.08
	pose.squash = up * (1.0 - looks) * -0.03
	pose.rise = up * (looks * 0.026 - 0.026)
	Footwork.put(pose, true, Vector4(0, 0, up * -0.4, up * (-0.15 - looks * 0.25)))
	Footwork.put(pose, false, Vector4(0, 0, up * -0.4, up * (-0.15 - looks * 0.25)))
	# And a heel up behind it for that
	pose.shift = looks * -OVER
	_kicks_back(pose, true, looks)
	pose.tail_lift = -0.2


# Paws behind its back, drawing circles on the ground with a foot
static func _shy_3(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time)
	var draws := time * 4.2
	Arms.both(pose, Arms.BEHIND, on)
	pose.left_elbow -= on * sin(draws) * 0.1
	pose.right_elbow += on * sin(draws) * 0.1
	pose.shift = on * OVER
	pose.sway = on * -0.02
	pose.rise = on * (-0.006 + sin(draws) * 0.004)
	pose.chest_sway = on * 0.06 + sin(time * 2.1) * 0.05
	pose.twist = on * cos(draws) * 0.06
	pose.head_turn = on * -0.24
	pose.nod = on * 0.2
	pose.tilt = on * -0.1
	Footwork.put(pose, true, Vector4(0, 0, on * -0.2, 0))
	Footwork.put(pose, false, Vector4(0.025 + cos(draws) * 0.045, 0.05 + sin(draws) * 0.045, -0.2, -0.42) * on)
	pose.tail_lift = -0.12
	pose.tail_swing = sin(draws) * on * 0.4


# Rubbing its neck and not knowing where to look, one foot behind the other
static func _shy_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time)
	var side := sin(time * 2.4)
	Fidgets.touch_head(pose, 0.0, on, Fidgets.CHEEK + sin(time * 9.0) * 0.12)
	Arms.left(pose, Arms.BELLY, on)
	pose.left_elbow -= on * side * 0.12
	pose.head_turn = on * (0.22 + side * 0.14)
	pose.nod = on * 0.12
	pose.twist = on * (-0.12 + side * 0.05)
	pose.shift = on * -0.025
	pose.rise = on * (-0.01 + side * 0.004)
	Footwork.put(pose, true, Vector4(-0.055, -0.09 + side * 0.006, 0.15, -0.5) * on, 0.035 * sin(on * PI))
	Footwork.put(pose, false, Vector4(0, 0, on * -0.1, 0))
	pose.tail_lift = -0.15
	pose.tail_tip = 0.5


# Paws that touch and part again ahead of its chest, and toes that do the same
static func _shy_5(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time)
	var parts := 0.5 - 0.5 * cos(time * 6.5)
	var looks := Poses.held(1.1, 2.0, time, 0.3)
	Arms.clap(pose, parts * 0.45, on)
	pose.nod = on * (0.2 - looks * 0.22)
	pose.tilt = on * 0.12 - looks * 0.2
	pose.chest_sway = sin(time * 2.4) * 0.05
	pose.rise = on * (parts * 0.008 - 0.014)
	var side := sin(time * 2.4) * on
	pose.shift = side * OVER * 0.8
	Footwork.put(pose, true, Vector4(0, 0, on * (0.1 - parts * 0.45), on * (0.1 - parts * 0.25)))
	Footwork.put(pose, false, Vector4(0, 0, on * (0.1 - parts * 0.45), on * (0.1 - parts * 0.25)))
	_lifts(pose, side, 0.8)
	pose.tail_lift = -0.15
	pose.tail_swing = sin(time * 3.2) * 0.35


# Turned away, with a look back over its shoulder
static func _shy_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time, 0.5)
	var looks := Poses.held(0.8, 1.7, time, 0.35) + Poses.held(1.95, 2.6, time, 0.25) * 0.7
	pose.twist = on * -1.0
	pose.loose = on
	Arms.both(pose, Arms.CLASPED, on)
	pose.left_elbow -= looks * 0.12
	pose.right_elbow -= looks * 0.12
	pose.chest_twist = looks * 0.24
	pose.head_turn = looks * 0.5 - on * 0.05
	pose.nod = on * 0.18 - looks * 0.12
	pose.tilt = looks * 0.12
	pose.chest_lean = on * 0.08
	pose.hop = Poses.during(0.0, 0.45, time) * 0.012 + Poses.during(2.25, 2.7, time) * 0.012
	Footwork.put(pose, true, Vector4(0, on * -0.03, on * -0.2, on * (-0.4 - looks * 0.1)))
	Footwork.put(pose, false, Vector4(0, 0, on * -0.2, 0))
	pose.tail_lift = -0.1
	pose.tail_swing = sin(time * 4.0) * 0.3 * on
	_stirs(pose, time, on)


# --- Gasps

# A jump back, onto bent knees
static func _gasp_1(pose: Joints, time: float, _effort: float) -> void:
	var start := 1.0 - Poses.smooth(0.25, 1.7, time)
	var jump := Poses.during(0.0, 0.4, time)
	var trembles := sin(time * 34.0) * start * Poses.smooth(0.3, 0.5, time)
	pose.hop = jump * 0.15
	pose.surge = Poses.smooth(0.0, 0.3, time) * -0.08 * start
	pose.lean = start * -0.1
	pose.chest_lean = start * -0.12
	pose.rise = Poses.during(0.3, 0.8, time) * -0.03
	pose.squash = jump * 0.065 - Poses.during(0.3, 0.8, time) * 0.05
	pose.right_arm = 0.4 + start * 0.7
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = start * -0.2
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_elbow = 0.85 + start * 0.4 + trembles * 0.08
	pose.left_elbow = 0.85 + start * 0.4 - trembles * 0.08
	pose.right_elbow_way = Poses.ELBOW_UP * 0.75
	pose.left_elbow_way = pose.right_elbow_way
	# One foot lands behind the other
	Footwork.put(pose, true, Vector4(0.02 * start, pose.surge + 0.03 * start, 0.2 * start, 0))
	Footwork.put(pose, false, Vector4(0.02 * start, pose.surge - 0.05 * start, 0.2 * start, -0.35 * start))
	_folds(pose, true, jump)
	_folds(pose, false, jump * 0.7)
	pose.tail_lift = start * 0.35
	pose.tail_puff = start * 0.7


# Paws at its cheeks, up on its toes with its knees together
static func _gasp_2(pose: Joints, time: float, _effort: float) -> void:
	var start := Poses.held(0.0, 1.8, time, 0.18)
	var sinks := Poses.smooth(0.7, 1.4, time)
	Fidgets.touch_head(pose, start, start, Fidgets.CHEEK)
	pose.nod = start * -0.06
	pose.chest_lean = start * -0.1
	pose.head_turn = sin(time * 26.0) * 0.03 * start * (1.0 - sinks)
	_tiptoes(pose, start * (1.0 - sinks), start * -0.3)
	pose.hop = Poses.during(0.0, 0.3, time) * 0.07
	pose.squash = Poses.during(0.0, 0.3, time) * STARTLED
	pose.rise -= start * sinks * 0.012
	# Stepping on the spot until it calms down
	var steps := sin(time * 15.0) * start * (1.0 - sinks)
	pose.shift = steps * 0.015
	_lifts(pose, steps, 0.8)
	pose.tail_lift = start * 0.3
	pose.tail_puff = start * 0.7
	_stirs(pose, time, start)


# A paw to its mouth, the other one out to hold on to something, and a step back
static func _gasp_3(pose: Joints, time: float, _effort: float) -> void:
	var start := Poses.held(0.0, 1.8, time, 0.25)
	Fidgets.touch_head(pose, 0.0, start, Fidgets.MOUTH)
	var feels := sin(time * 7.0) * start
	pose.left_arm = 0.3 + start * 0.7
	pose.left_arm_swing = start * 0.25 + feels * 0.12
	pose.left_elbow = 0.3 + start * (0.5 + feels * 0.2)
	pose.left_elbow_way = Poses.ELBOW_UP * 0.5
	pose.lean = start * -0.08
	pose.chest_lean = start * -0.06
	pose.surge = start * -0.05
	pose.rise = start * -0.014
	pose.squash = Poses.during(0.0, 0.35, time) * STARTLED
	pose.shift = start * -0.02
	pose.head_turn = start * sin(time * 5.0) * 0.06
	Footwork.put(pose, true, Vector4(0, 0, 0, start * 0.45))
	Footwork.put(pose, false, Vector4(0.025, -0.115, 0.3, 0) * start, 0.045 * sin(start * PI))
	pose.tail_lift = start * 0.3
	pose.tail_puff = start * 0.7


# Both paws up at once, and knees that shake
static func _gasp_4(pose: Joints, time: float, _effort: float) -> void:
	var start := Poses.held(0.0, 1.8, time, 0.18)
	var shakes := sin(time * 30.0) * Poses.held(0.25, 1.6, time, 0.3)
	_up(pose, true, 0.15 + shakes * 0.15, start)
	_up(pose, false, 0.15 - shakes * 0.15, start)
	pose.hop = Poses.during(0.0, 0.28, time) * 0.08
	pose.squash = Poses.during(0.0, 0.28, time) * STARTLED - start * 0.02
	pose.rise = start * -0.024 + shakes * 0.003
	pose.nod = start * -0.05
	pose.chest_lean = start * -0.05
	pose.head_turn = shakes * 0.03
	pose.shift = shakes * 0.003
	var knees := 0.1 + shakes * 0.3
	Footwork.put(pose, true, Vector4(0.06, 0, -knees, -0.22) * start)
	Footwork.put(pose, false, Vector4(0.06, 0, -knees, -0.22) * start)
	_folds(pose, true, Poses.during(0.0, 0.28, time))
	_folds(pose, false, Poses.during(0.0, 0.28, time) * 0.8)
	pose.tail_lift = start * 0.35
	pose.tail_puff = start * 0.8
	_stirs(pose, time, start)


# On one leg, with its paws and its other knee drawn up, as if there was a mouse
static func _gasp_5(pose: Joints, time: float, _effort: float) -> void:
	var start := Poses.held(0.0, 1.8, time, 0.2)
	var wobbles := sin(time * 11.0) * start
	Arms.both(pose, Arms.CLASPED, start)
	pose.left_elbow += wobbles * 0.1
	pose.right_elbow -= wobbles * 0.1
	pose.hop = Poses.during(0.0, 0.3, time) * 0.06
	pose.squash = Poses.during(0.0, 0.3, time) * STARTLED
	pose.shift = start * OVER + wobbles * 0.005
	pose.sway = wobbles * 0.03
	pose.chest_sway = start * 0.05 - wobbles * 0.06
	pose.chest_lean = start * -0.08
	pose.nod = start * 0.04
	pose.tilt = wobbles * 0.05
	pose.rise = start * 0.012
	Footwork.put(pose, true, Vector4(0, 0, 0, start * -0.35))
	Footwork.raise(pose, false, start, -0.75, 0.85, 0.05, -0.05)
	pose.tail_lift = start * 0.3
	pose.tail_puff = start * 0.7


# --- Crying

# Rubbing its eyes, and every sob goes down to its knees
static func _cry_1(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 3.1, time)
	var rub := sin(time * 11.0)
	var sobs := maxf(0.0, sin(time * 7.0)) * up
	Fidgets.touch_head(pose, up, up, Fidgets.EYE + rub * 0.08)
	pose.chest_lean = up * 0.12 + sobs * 0.03
	pose.nod = up * 0.28
	pose.squash = sobs * 0.035 - up * 0.03
	pose.rise = up * -0.018 + sobs * 0.012
	var side := sin(time * 3.0) * up
	pose.chest_sway = side * 0.05
	pose.shift = side * OVER * 0.7
	Footwork.put(pose, true, Vector4(0, 0, up * -0.35, sobs * -0.2))
	Footwork.put(pose, false, Vector4(0, 0, up * -0.35, sobs * -0.2))
	_lifts(pose, side, 0.8)
	pose.tail_lift = -0.28


# Head back, for everyone to hear, with its fists at its sides and one foot after the other
static func _cry_2(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 3.1, time)
	var sob := sin(time * 9.0)
	var side := sin(time * 4.5) * up
	pose.nod = up * (-0.3 + sob * 0.03)
	pose.chest_lean = up * (-0.08 + sob * 0.025)
	pose.right_arm = 0.35 + up * (0.25 + sob * 0.05)
	pose.left_arm = 0.35 + up * (0.25 - sob * 0.05)
	pose.right_arm_swing = up * 0.15
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_elbow = 0.3 + up * (0.75 + sob * 0.12) + side * 0.12
	pose.left_elbow = 0.3 + up * (0.75 + sob * 0.12) - side * 0.12
	pose.right_elbow_way = Poses.ELBOW_UP * 0.35
	pose.left_elbow_way = pose.right_elbow_way
	pose.squash = up * sob * 0.03
	pose.rise = up * -0.014 + absf(side) * 0.008
	pose.shift = side * -0.03
	Footwork.put(pose, true, Vector4(0, 0, up * -0.25, 0))
	Footwork.put(pose, false, Vector4(0, 0, up * -0.25, 0))
	Footwork.raise(pose, true, maxf(0.0, side), -0.6, 0.7, 0.045)
	Footwork.raise(pose, false, maxf(0.0, -side), -0.6, 0.7, 0.045)
	pose.tail_lift = -0.28


# One eye and then the other, with a sniff in between
static func _cry_3(pose: Joints, time: float, _effort: float) -> void:
	var first := Poses.held(0.0, 1.6, time, 0.3)
	var second := Poses.held(1.4, 3.1, time, 0.3)
	var sniffs := Poses.during(1.3, 1.65, time)
	Fidgets.touch_head(pose, second, first, Fidgets.EYE + sin(time * 10.0) * 0.1)
	pose.left_elbow = 0.4 + first * 0.5
	pose.right_elbow = 0.4 + second * 0.5
	pose.nod = (first + second) * 0.14 - sniffs * 0.24
	pose.head_turn = second * -0.1 + first * 0.1
	pose.chest_lean = 0.1 - sniffs * 0.1
	pose.rise = sniffs * 0.02 - (first + second) * 0.014
	pose.squash = sniffs * 0.03
	_on(pose, first - second)
	pose.tail_lift = -0.28
	_stirs(pose, time, first + second)


# Holding itself, shoulders shaking, with its feet turned in
static func _cry_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 3.1, time)
	var sob := sin(time * 12.0) * (0.6 + 0.4 * sin(time * 2.6))
	var slow := sin(time * 2.2)
	Arms.fold(pose, on)
	pose.left_elbow += on * sob * 0.08
	pose.right_elbow += on * sob * 0.08
	pose.chest_lean = on * (0.2 + sob * 0.03)
	pose.nod = on * (0.24 + sob * 0.03)
	pose.squash = on * (sob * 0.025 - 0.03)
	pose.rise = on * (sob * 0.004 - 0.02)
	pose.shift = on * slow * OVER * 0.7
	pose.chest_sway = on * slow * 0.05
	Footwork.put(pose, true, Vector4(0, 0, on * -0.4, 0))
	Footwork.put(pose, false, Vector4(0, 0, on * -0.4, 0))
	_lifts(pose, on * slow, 0.8)
	pose.tail_lift = -0.28
	pose.tail_tip = 0.5


# Head back, and fists and feet that go up and down: it's not fair
static func _cry_5(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 3.1, time)
	var sob := sin(time * 9.0)
	var side := sin(time * 9.0)
	_both(pose, 0.7, 0.1, 0.95, -0.35, up)
	pose.left_elbow += up * side * 0.3
	pose.right_elbow -= up * side * 0.3
	pose.nod = up * (-0.3 + sob * 0.03)
	pose.chest_lean = up * -0.08
	pose.chest_twist = up * side * 0.06
	pose.shift = up * side * -0.018
	pose.rise = up * -0.012
	_stamps(pose, true, up * maxf(0.0, side) * 0.9)
	_stamps(pose, false, up * maxf(0.0, -side) * 0.9)
	pose.squash = up * (absf(sob) * 0.045 - 0.025)
	pose.tail_lift = -0.28


# Down on its haunches with its face in its paws, and up again after a while
static func _cry_6(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.0, 3.1, time)
	var down := Poses.held(0.2, 2.8, time, 0.6)
	var sob := sin(time * 10.0) * (0.6 + 0.4 * sin(time * 3.1)) * up
	Fidgets.touch_head(pose, up, up, Fidgets.CHEEK + 0.7)
	pose.rise = down * -0.04 + sob * 0.004
	pose.squash = down * -0.05 + sob * 0.018
	pose.lean = down * 0.12
	pose.chest_lean = down * 0.14 + sob * 0.025
	pose.nod = down * 0.2 + up * 0.08
	pose.chest_sway = sin(time * 1.7) * down * 0.06
	Footwork.put(pose, true, Vector4(0.05 * down, 0, up * -0.35, down * -0.3))
	Footwork.put(pose, false, Vector4(0.05 * down, 0, up * -0.35, down * -0.3))
	pose.tail_lift = -0.28
	pose.tail_tip = 0.5


# --- Grumpy

# Stomping, with fists
static func _grumpy_1(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.5, time, 0.25)
	var side := sin(Poses.beat_of(time) * 1.1)
	var foot := pow(absf(side), 0.6)
	pose.shift = on * side * -OVER
	pose.sway = side * 0.02
	pose.rise = (1.0 - foot) * -0.022 * on
	pose.squash = on * (foot * 0.05 - 0.035)
	Footwork.put(pose, true, Vector4(on * 0.015, 0, on * 0.2, 0))
	Footwork.put(pose, false, Vector4(on * 0.015, 0, on * 0.2, 0))
	_stamps(pose, true, foot if side > 0.0 else 0.0)
	_stamps(pose, false, foot if side < 0.0 else 0.0)
	_fists(pose, on)
	pose.left_elbow += on * side * 0.2 - on * 0.1
	pose.right_elbow -= on * side * 0.2 + on * 0.1
	pose.left_arm_swing = 0.3 + side * 0.3
	pose.right_arm_swing = 0.3 - side * 0.3
	pose.chest_lean = 0.13
	pose.chest_twist = side * -0.1
	pose.nod = 0.06
	pose.tail_swing = side * 0.6
	pose.tail_lift = -0.05


# Arms crossed, not looking, and toes that tap
static func _grumpy_2(pose: Joints, time: float, _effort: float) -> void:
	var away := Poses.held(0.0, 2.5, time)
	var huffs := Poses.during(1.0, 1.5, time)
	Arms.fold(pose, away)
	pose.left_elbow -= huffs * 0.12
	pose.right_elbow -= huffs * 0.12
	pose.twist = away * 0.22
	pose.head_turn = away * 0.4
	pose.nod = away * -0.1 - huffs * 0.06
	pose.shift = away * -OVER
	pose.chest_sway = away * -0.06
	pose.rise = huffs * 0.01
	Footwork.put(pose, false, HOME_OUT * away * 1.5)
	_taps(pose, true, away, maxf(0.0, sin(time * 13.0)))
	pose.tail_swing = sin(time * 6.0) * 0.6


# Paws on its hips, leaning ahead over a foot put down there: really?
static func _grumpy_3(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.5, time)
	var asks := sin(time * 4.0) * Poses.held(0.6, 2.2, time)
	Arms.both(pose, Arms.HIP, on)
	pose.left_elbow -= on * asks * 0.1
	pose.right_elbow += on * asks * 0.1
	pose.lean = on * 0.1
	pose.chest_lean = on * 0.08
	pose.surge = on * 0.025
	pose.rise = on * -0.01
	pose.nod = on * 0.02
	pose.head_turn = asks * 0.18
	pose.chest_twist = asks * 0.07
	pose.tilt = on * -0.1
	Footwork.put(pose, true, Vector4(0.03, 0.095, 0.2, 0.6 * maxf(0.0, asks)) * on, Poses.during(0.0, 0.35, time) * 0.05)
	Footwork.put(pose, false, Vector4(0.015, 0, 0.25, -0.35 * absf(asks)) * on)
	pose.tail_swing = sin(time * 7.0) * 0.6
	pose.tail_puff = on * 0.3
	_stirs(pose, time, on)


# Jumping with both feet, with its elbows out and its fists beside its hips
static func _grumpy_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.5, time, 0.25)
	var up := _jumps(pose, Poses.beat_of(time) * 1.0, 0.07, on, on)
	_both(pose, 0.95, 0.15, 1.15, -0.55, on)
	pose.left_elbow += on * (0.2 - up * 0.45)
	pose.right_elbow += on * (0.2 - up * 0.45)
	pose.left_arm += on * up * 0.12
	pose.right_arm += on * up * 0.12
	pose.chest_lean += 0.1
	pose.nod = 0.12 - up * 0.1
	pose.head_turn = sin(Poses.beat_of(time) * 0.5) * 0.12 * on
	pose.tail_swing = sin(time * 7.0) * 0.5
	pose.tail_lift = -0.05 + up * 0.15


# Not looking, and kicking at a stone with a foot that swings far back for it
static func _grumpy_5(pose: Joints, time: float, _effort: float) -> void:
	var away := Poses.held(0.0, 2.5, time)
	var back := Poses.held(0.35, 1.05, time, 0.3)
	var kicks := Poses.held(0.88, 1.7, time, 0.22)
	var huffs := Poses.during(1.7, 2.2, time)
	Arms.both(pose, Arms.BELLY, away)
	pose.left_elbow -= kicks * 0.2
	pose.right_elbow -= kicks * 0.2
	pose.twist = away * 0.16 + back * 0.1 - kicks * 0.12
	pose.chest_twist = kicks * -0.12
	pose.head_turn = away * 0.36 - kicks * 0.2
	pose.nod = away * -0.06 + (back + kicks) * 0.14 - huffs * 0.1
	pose.shift = away * -OVER
	pose.lean = back * 0.06 - kicks * 0.05
	pose.rise = huffs * 0.01 - back * 0.01
	Footwork.put(pose, false, Vector4(0, 0, away * 0.2, 0))
	Footwork.put(pose, true, Vector4(0, 0, away * 0.1, 0))
	Footwork.raise(pose, true, back, 0.45, 0.8, 0.045, 0.0, 0.2)
	Footwork.raise(pose, true, kicks, -0.6, 0.0, 0.015, 0.0, -0.2)
	pose.tail_swing = sin(time * 6.0) * 0.6


# Its back to you, with crossed arms and its nose up
static func _grumpy_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.5, time, 0.5)
	var glances := Poses.during(0.9, 1.6, time)
	var stamps := Poses.during(1.6, 2.0, time)
	pose.twist = on * 1.35
	pose.loose = on
	Arms.fold(pose, on)
	pose.left_elbow += glances * 0.12
	pose.right_elbow += glances * 0.12
	pose.chest_twist = glances * -0.24
	pose.head_turn = on * 0.12 - glances * 0.55
	pose.nod = on * -0.16 + glances * 0.12
	pose.chest_lean = on * -0.05
	pose.hop = Poses.during(0.0, 0.45, time) * 0.012 + Poses.during(2.05, 2.5, time) * 0.012
	Footwork.put(pose, true, Vector4(0, 0, on * 0.2, 0))
	Footwork.put(pose, false, Vector4(0, on * 0.02, on * 0.2, glances * -0.4))
	_stamps(pose, false, stamps)
	pose.tail_swing = sin(time * 6.0) * 0.6
	pose.tail_puff = on * 0.25


# --- Stretching

# Both arms up as far as they go, and all of it up on its toes
static func _stretch_1(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.1, 2.6, time, 0.7)
	var far := Poses.held(0.8, 2.1, time, 0.4)
	var shake := sin(time * 26.0) * 0.02 * Poses.held(0.9, 2.0, time, 0.3)
	# Folded on the way, and nearly straight up there
	var over := Poses.smooth(0.7, 1.3, time)
	var leans := sin((time - 0.8) * 3.0) * far
	pose.left_arm = 0.3 + up * (0.95 + shake + over * 0.5)
	pose.right_arm = 0.3 + up * (0.95 - shake + over * 0.5)
	pose.right_arm_swing = up * 0.2
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_elbow = 0.8 + up * (0.65 - over * 0.75) - leans * 0.1
	pose.left_elbow = 0.8 + up * (0.65 - over * 0.75) + leans * 0.1
	pose.right_elbow_way = RAISED_WAY
	pose.left_elbow_way = RAISED_WAY
	pose.squash = up * 0.03 + far * 0.04
	pose.chest_lean = up * -0.14
	pose.chest_sway = leans * 0.07
	pose.nod = up * -0.12
	_tiptoes(pose, far)
	pose.rise -= Poses.during(0.0, 0.7, time) * 0.016
	pose.shift = leans * 0.03
	_lifts(pose, leans, 0.8)
	Poses.raise(pose)
	pose.tail_lift = 0.05 + up * 0.3
	_stirs(pose, time, far)


# To one side, and to the other, each time with a paw on its hip and that foot far out
static func _stretch_2(pose: Joints, time: float, _effort: float) -> void:
	var left := Poses.held(0.0, 1.4, time, 0.45)
	var right := Poses.held(1.25, 2.7, time, 0.45)
	var side := left - right
	pose.left_arm = 0.4
	pose.right_arm = 0.4
	pose.left_elbow = 0.6
	pose.right_elbow = 0.6
	Arms.right(pose, Arms.HIP, left)
	Arms.left(pose, Arms.HIP, right)
	_up(pose, true, -0.5, left, UPPER + 0.4)
	_up(pose, false, -0.5, right, UPPER + 0.4)
	if left < right: pose.left_elbow_way = Arms.HIP.way
	else: pose.right_elbow_way = Arms.HIP.way
	# Over to the other side, which gives the raised arm its room
	pose.shift = side * 0.045
	pose.sway = side * 0.05
	pose.chest_sway = side * 0.26
	pose.tilt = side * 0.16
	pose.rise = -0.01 * absf(side)
	Footwork.put(pose, true, Vector4(right * STEP, 0, 0.25 * right, -0.2 * right), 0.04 * sin(right * PI))
	Footwork.put(pose, false, Vector4(left * STEP, 0, 0.25 * left, -0.2 * left), 0.04 * sin(left * PI))
	pose.tail_wag = side * 0.4
	_stirs(pose, time, absf(side))


# Paws behind its back, its chest out, and from its heels to its toes
static func _stretch_3(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.6, time, 0.6)
	var far := Poses.held(0.7, 2.1, time, 0.4)
	var rolls := Poses.during(0.15, 0.8, time)
	Arms.both(pose, Arms.BEHIND, on)
	pose.left_elbow -= far * 0.15
	pose.right_elbow -= far * 0.15
	pose.lean = far * 0.08
	pose.chest_lean = on * -0.08 - far * 0.16
	pose.nod = far * -0.16 + rolls * 0.08
	pose.tilt = sin(time * 2.6) * 0.14 * far
	pose.squash = far * 0.065
	pose.rise = far * 0.024 - rolls * 0.012
	Footwork.put(pose, true, Vector4(0, 0, on * 0.15, far * -0.6 + rolls * 0.6))
	Footwork.put(pose, false, Vector4(0, 0, on * 0.15, far * -0.6 + rolls * 0.6))
	Poses.raise(pose)
	pose.tail_lift = 0.1 + far * 0.25
	_stirs(pose, time, far)


# Leaning after the arm it stretches out, over a bent knee, with the other one behind its back
static func _stretch_4(pose: Joints, time: float, _effort: float) -> void:
	var left := Poses.held(0.0, 1.4, time, 0.45)
	var right := Poses.held(1.25, 2.7, time, 0.45)
	var side := left - right
	var far := Poses.during(0.5, 1.1, time) + Poses.during(1.75, 2.35, time)
	pose.left_arm = 0.4
	pose.right_arm = 0.4
	pose.left_elbow = 0.6
	pose.right_elbow = 0.6
	Arms.right(pose, Arms.BEHIND, left)
	Arms.left(pose, Arms.BEHIND, right)
	if left > right: _reach(pose, true, left, far)
	else: _reach(pose, false, right, far)
	pose.shift = side * (0.04 + far * 0.012)
	pose.sway = side * -0.05
	pose.chest_sway = side * -0.2
	pose.tilt = side * -0.14
	pose.rise = -0.01 * absf(side) - far * 0.014
	Footwork.put(pose, true, Vector4(left * STEP, 0, 0.35 * left, -0.45 * right), 0.04 * sin(left * PI))
	Footwork.put(pose, false, Vector4(right * STEP, 0, 0.35 * right, -0.45 * left), 0.04 * sin(right * PI))
	pose.tail_wag = side * 0.4


# Out to its side, and further from the elbow
static func _reach(pose: Joints, is_left: bool, share: float, far: float) -> void:
	var fold := lerpf(1.3, 0.75, far)
	if is_left:
		pose.left_arm = lerpf(0.4, 1.25, share)
		pose.left_arm_swing = 0.0
		pose.left_elbow = lerpf(0.4, fold, share)
		pose.left_elbow_way = RAISED_WAY
	else:
		pose.right_arm = lerpf(0.4, 1.25, share)
		pose.right_arm_swing = 0.0
		pose.right_elbow = lerpf(0.4, fold, share)
		pose.right_elbow_way = RAISED_WAY


# One leg after the other out behind it, and shaken there, as cats do
static func _stretch_5(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.7, time, 0.4)
	var left := Poses.held(0.2, 1.4, time, 0.4)
	var right := Poses.held(1.4, 2.6, time, 0.4)
	var side := right - left
	var shakes := sin(time * 27.0) * 0.12
	Arms.both(pose, Arms.HIP, on)
	pose.left_elbow -= left * 0.15
	pose.right_elbow -= right * 0.15
	pose.shift = side * OVER
	pose.lean = (left + right) * 0.13
	pose.chest_lean = (left + right) * -0.06
	pose.chest_sway = side * 0.06
	pose.nod = (left + right) * -0.08
	pose.tilt = side * 0.08
	pose.rise = (left + right) * 0.006
	Footwork.put(pose, true, HOME_OUT * on)
	Footwork.put(pose, false, HOME_OUT * on)
	Footwork.raise(pose, true, left, 0.6, 0.12 + shakes, 0.02, 0.05, 0.4 + shakes)
	Footwork.raise(pose, false, right, 0.6, 0.12 + shakes, 0.02, 0.05, 0.4 + shakes)
	Poses.raise(pose)
	pose.tail_wag = side * 0.4
	_stirs(pose, time, left + right)


# Down towards its toes with hanging arms, and up from there until it's as tall as it gets
static func _stretch_6(pose: Joints, time: float, _effort: float) -> void:
	var down := Poses.held(0.0, 1.4, time, 0.55)
	var up := Poses.held(1.15, 2.7, time, 0.5)
	var swings := sin(time * 7.0) * down
	pose.left_arm = 0.4 + down * 0.05
	pose.right_arm = 0.4 + down * 0.05
	pose.left_arm_swing = down * (-0.75 + swings * 0.1)
	pose.right_arm_swing = down * (-0.75 - swings * 0.1)
	pose.left_elbow = 0.4 + down * 0.15
	pose.right_elbow = 0.4 + down * 0.15
	_both(pose, 1.55, 0.1, 0.8, RAISED_WAY, up)
	pose.raised_stretch = up * 0.2
	pose.lean = down * 0.3
	pose.chest_lean = down * 0.42 + swings * 0.02 - up * 0.14
	pose.nod = down * 0.14 - up * 0.12
	pose.surge = down * -0.03
	pose.rise = down * -0.01 + up * 0.03
	pose.squash = up * 0.065 - down * 0.02
	Footwork.put(pose, true, Vector4(0, 0, down * 0.1, down * 0.3 - up * 0.6))
	Footwork.put(pose, false, Vector4(0, 0, down * 0.1, down * 0.3 - up * 0.6))
	pose.tail_lift = 0.05 + down * 0.25 + up * 0.2
	_stirs(pose, time, up)


# --- Cheering and laughing

# Both paws up, and higher with every jump
static func _cheer_1(pose: Joints, time: float, _effort: float) -> void:
	var up := _jumps(pose, Poses.beat_of(time) * 1.1, 0.2, 1.0, 0.8)
	_up(pose, true, 0.5 - up * 1.3, 1.0, 1.3 + up * 0.5)
	_up(pose, false, 0.5 - up * 1.3, 1.0, 1.3 + up * 0.5)
	pose.chest_lean += 0.05 - up * 0.15
	pose.nod = -0.02 - up * 0.16
	pose.tail_lift = up * 0.15


# One paw and the other knee after the other
static func _cheer_2(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(Poses.beat_of(time) * 1.4)
	var lifts := pow(absf(side), 0.8)
	_up(pose, true, -side * 0.9, 1.0, 1.25 + side * 0.5)
	_up(pose, false, side * 0.9, 1.0, 1.25 - side * 0.5)
	pose.hop = lifts * 0.025
	pose.rise = (1.0 - lifts) * -0.022
	pose.shift = side * 0.03
	pose.chest_sway = side * 0.15
	pose.chest_twist = side * -0.14
	pose.nod = -0.1
	_stamps(pose, false, lifts if side > 0.0 else 0.0)
	_stamps(pose, true, lifts if side < 0.0 else 0.0)
	# Round and round
	pose.tail_flat = 0.5
	pose.tail_lift = 0.16 + cos(Poses.beat_of(time) * 1.4) * 0.16
	pose.tail_swing = side * 0.3


# Kicking its heels up, with one fist in the air
static func _cheer_3(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.bounce(pose, Poses.beat_of(time), 0.24)
	pose.rise = minf(0.0, pose.squash) * KNEES_GIVE
	pose.squash *= JUMPS_GIVE
	Arms.left(pose, Arms.HIP, Poses.smooth(0.0, 0.25, time))
	pose.left_elbow -= up * 0.15
	_up(pose, false, 0.9 - up * 1.6, 1.0, 1.15 + up * 0.7)
	_kicks_back(pose, true, up)
	Footwork.raise(pose, false, up, -0.7, 0.75, 0.05)
	pose.chest_twist = up * 0.18
	pose.chest_lean += 0.06 - up * 0.14
	pose.nod = up * -0.1
	pose.tail_lift = up * 0.2


# As a star: low first, and then arms and legs as far apart as they get
static func _cheer_4(pose: Joints, time: float, _effort: float) -> void:
	var round_ := fmod(time, 1.05)
	var low := Poses.held(0.0, 0.42, round_, 0.2)
	var up := 0.0
	var flies := (round_ - 0.38) / 0.46
	if flies > 0.0 and flies < 1.0: up = 4.0 * flies * (1.0 - flies)
	var star := Poses.held(0.36, 0.9, round_, 0.16)
	var lands := Poses.during(0.82, 1.05, round_)
	pose.hop = up * 0.2
	pose.rise = low * -0.036 - lands * 0.024
	pose.squash = (low + lands) * -0.065 + star * 0.065
	pose.chest_lean = low * 0.14 - star * 0.12
	pose.nod = low * 0.1 - star * 0.12
	_both(pose, 0.7, 0.2, 1.2, 0.4, 1.0)
	_both(pose, 1.6, 0.0, 0.62, RAISED_WAY, star)
	pose.raised_stretch = star * 0.3
	Footwork.put(pose, true, Vector4(0.02, 0, 0.2, 0))
	Footwork.put(pose, false, Vector4(0.02, 0, 0.2, 0))
	Footwork.raise(pose, true, minf(1.0, up * 1.4), -0.05, 0.0, 0.0, 0.7, -0.25)
	Footwork.raise(pose, false, minf(1.0, up * 1.4), -0.05, 0.0, 0.0, 0.7, -0.25)
	pose.tail_lift = star * 0.25


# Running on the spot, too happy to stand there
static func _cheer_5(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(Poses.beat_of(time) * 2.4)
	var slow := sin(Poses.beat_of(time) * 0.8)
	_up(pose, true, side * 0.7, 1.0, 1.42 + slow * 0.12)
	_up(pose, false, side * -0.7, 1.0, 1.42 - slow * 0.12)
	pose.hop = absf(side) * 0.02
	pose.rise = (1.0 - absf(side)) * -0.014
	pose.shift = side * -0.02
	pose.chest_lean = -0.04
	pose.chest_sway = slow * 0.09
	pose.head_turn = slow * -0.14
	pose.nod = -0.08
	Footwork.raise(pose, true, maxf(0.0, side), -0.45, 0.8, 0.045)
	Footwork.raise(pose, false, maxf(0.0, -side), -0.45, 0.8, 0.045)
	pose.tail_wag = side * 0.3


# Around in a jump, with a paw up before it and both after it
static func _cheer_6(pose: Joints, time: float, _effort: float) -> void:
	var low := Poses.held(0.0, 0.6, time, 0.28)
	var around := Poses.smooth(0.42, 1.08, time)
	var flies := clampf((time - 0.45) / 0.6, 0.0, 1.0)
	var up := 4.0 * flies * (1.0 - flies)
	var lands := Poses.during(1.0, 1.4, time)
	var there := Poses.held(1.0, 2.15, time, 0.3)
	var beats := sin(Poses.beat_of(time) * 2.2)
	pose.twist = low * -0.4 * (1.0 - around) + (around * TAU if around < 1.0 else 0.0)
	pose.loose = Poses.held(0.4, 1.12, time, 0.08)
	pose.hop = up * 0.17
	pose.rise = low * (1.0 - around) * -0.034 - lands * 0.03 - there * 0.006 * (1.0 + beats)
	pose.squash = (low * (1.0 - around) + lands) * -0.06 + up * 0.055
	_both(pose, 0.7, -0.2, 1.4, -0.2, 1.0)
	_up(pose, false, 0.0, low, 1.35)
	_up(pose, true, beats * 0.5, there, 1.5)
	_up(pose, false, beats * -0.5, there, 1.5)
	pose.chest_lean = low * 0.08 + lands * 0.06 - there * 0.08
	pose.nod = there * -0.1
	_folds(pose, true, up)
	_folds(pose, false, up * 0.7)
	pose.tail_wag = there * beats * 0.4


# Holding its belly, shoulders shaking, and a step back to stay on its feet
static func _laugh_1(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.3, time, 0.3)
	var shake := sin(Poses.beat_of(time) * 4.0)
	var slow := sin(Poses.beat_of(time) * 0.7)
	Arms.both(pose, Arms.BELLY)
	pose.left_elbow -= 0.08 + shake * 0.08
	pose.right_elbow -= 0.08 + shake * 0.08
	pose.chest_lean = -0.1 + shake * 0.05
	pose.nod = -0.22 - shake * 0.05
	pose.squash = shake * 0.025
	pose.rise = on * (-0.016 + shake * 0.004)
	pose.chest_sway = slow * 0.07
	pose.shift = slow * -0.022
	pose.surge = on * -0.02
	Footwork.put(pose, true, Vector4(0.03 * on, 0.03 * on, 0.25 * on, 0.6 * on * maxf(0.0, slow)))
	Footwork.put(pose, false, Vector4(0.03 * on, -0.085 * on, 0.25 * on, -0.2 * on), 0.04 * sin(on * PI))
	_stirs(pose, time, on)


# Doubled over, with a foot that stamps on the ground
static func _laugh_2(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.3, time, 0.3)
	var shake := sin(Poses.beat_of(time) * 3.4)
	var down := 0.5 - cos(Poses.beat_of(time) * 0.8) * 0.5
	var stamps := maxf(0.0, sin(Poses.beat_of(time) * 1.6)) * Poses.held(0.3, 2.2, time, 0.3)
	Arms.fold(pose)
	pose.left_elbow += shake * 0.08
	pose.right_elbow += shake * 0.08
	pose.lean = 0.08 + down * 0.1
	pose.chest_lean = 0.12 + down * 0.24 + shake * 0.045
	pose.nod = down * 0.1 + shake * 0.05
	pose.squash = down * -0.03 + shake * 0.015 - stamps * 0.015
	pose.rise = on * -0.01 - down * 0.014
	pose.shift = on * -OVER * 0.8
	Footwork.put(pose, false, Vector4(0, 0, on * 0.2, 0))
	_stamps(pose, true, stamps * 0.9)


# Slapping its knee, which comes up for that
static func _laugh_3(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.3, time, 0.35)
	var slap := absf(sin(Poses.beat_of(time) * 1.5))
	var shake := sin(Poses.beat_of(time) * 3.4)
	Arms.left(pose, Arms.BELLY)
	pose.left_elbow -= 0.06 + shake * 0.06
	pose.tilt = 0.14
	pose.nod = -0.14 + shake * 0.05
	pose.shift = on * OVER
	pose.sway = on * -0.02
	pose.chest_sway = 0.04 + slap * 0.05
	pose.chest_lean = 0.2 - slap * 0.12 + shake * 0.03
	pose.chest_twist = slap * 0.12
	pose.rise = on * (slap * 0.01 - 0.014)
	pose.squash = shake * 0.02
	# Up from the elbow, and down again
	pose.right_arm = 0.55
	pose.right_arm_swing = -0.25
	pose.right_elbow = 0.35 + slap * 1.25
	pose.right_elbow_way = 0.25
	Footwork.put(pose, true, HOME_OUT * on * 1.5)
	Footwork.raise(pose, false, on, -0.42 - (1.0 - slap) * 0.12, 0.55, 0.035)


# With its paws on its legs, rocking from its toes to its heels and throwing its head back
static func _laugh_4(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.3, time, 0.3)
	var shake := sin(Poses.beat_of(time) * 3.4)
	var rocks := sin(Poses.beat_of(time) * 0.8)
	_both(pose, 0.8, -0.05, 1.15 + shake * 0.1, -0.35)
	pose.tilt = rocks * 0.14
	pose.nod = -0.12 - rocks * 0.12 + shake * 0.05
	pose.chest_lean = 0.12 + rocks * 0.14 + shake * 0.03
	pose.chest_sway = rocks * 0.07
	pose.squash = shake * 0.022
	pose.rise = on * (shake * 0.004 - 0.02)
	pose.surge = on * rocks * 0.012
	Footwork.put(pose, true, Vector4(0.055, 0, 0.3, -0.5 * maxf(0.0, rocks) + 0.6 * maxf(0.0, -rocks)) * on)
	Footwork.put(pose, false, Vector4(0.055, 0, 0.3, -0.5 * maxf(0.0, rocks) + 0.6 * maxf(0.0, -rocks)) * on)
	pose.tail_wag = shake * 0.2


# Behind a paw, with its shoulders up and its knees together: nobody should see
static func _laugh_5(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.3, time, 0.3)
	var shake := sin(Poses.beat_of(time) * 4.0) * (0.6 + 0.4 * sin(Poses.beat_of(time) * 0.9))
	var slow := sin(Poses.beat_of(time) * 0.6)
	Fidgets.touch_head(pose, 0.0, on, Fidgets.MOUTH)
	Arms.left(pose, Arms.BELLY, on)
	pose.left_elbow -= on * (0.06 + shake * 0.1)
	pose.chest_lean = on * (0.1 + shake * 0.035)
	pose.nod = on * (0.12 + shake * 0.03)
	pose.tilt = on * (0.12 + slow * 0.05)
	pose.twist = on * slow * 0.14
	pose.squash = on * shake * 0.022
	pose.rise = on * (shake * 0.005 - 0.016)
	pose.shift = on * slow * OVER * 0.8
	Footwork.put(pose, true, Vector4(0, 0, -0.35, 0) * on)
	Footwork.put(pose, false, Vector4(0, 0, -0.35, 0) * on)
	_lifts(pose, on * slow, 0.9)
	pose.tail_wag = slow * 0.35


# So much that it can't stand still: from one foot to the other with its arms flapping
static func _laugh_6(pose: Joints, time: float, _effort: float) -> void:
	var on := Poses.held(0.0, 2.3, time, 0.3)
	var shake := sin(Poses.beat_of(time) * 3.6)
	var side := sin(Poses.beat_of(time) * 1.2)
	_both(pose, 0.85, -0.05, 0.95, 0.7, on)
	pose.left_elbow += on * (side * 0.3 + shake * 0.06)
	pose.right_elbow += on * (side * -0.3 + shake * 0.06)
	pose.left_arm += on * side * 0.15
	pose.right_arm -= on * side * 0.15
	pose.nod = on * (-0.2 + shake * 0.04)
	pose.chest_lean = on * (-0.05 + shake * 0.04)
	pose.chest_sway = on * side * 0.1
	pose.tilt = on * side * 0.12
	pose.shift = on * side * 0.035
	pose.rise = on * -0.02 * (1.0 - absf(side))
	Footwork.raise(pose, true, on * maxf(0.0, -side), -0.6, 0.7, 0.045, 0.2)
	Footwork.raise(pose, false, on * maxf(0.0, side), -0.6, 0.7, 0.045, 0.2)
	pose.tail_wag = side * 0.4
