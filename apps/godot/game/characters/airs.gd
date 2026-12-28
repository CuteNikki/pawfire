class_name Airs
extends RefCounted
## All the ways to jump, to hover, to fly and to fall. Each changes a pose. For a jump, `time` is how long it has been in the air, in
## seconds, and `rising` goes from 1 on its way up to -1 on its way down. For the others it's their own time.

## How fast someone rises for `rising` to be 1, in m/s.
const RISES := 4.0

## By what `Poses.ways_of` calls them: a jump, staying where it is up there, getting along at an easy pace and in a hurry, and dropping out of
## the sky with everything stretched out.
static var SETS: Dictionary[StringName, Array] = {
	&"jump": [_opens_up, _tucks_up, _saves_the_day, _wiggles, _kicks_heels, _strides, _sails],
	&"hover": [_treads_air, _lies_back, _sits_on_nothing, _swims_on_the_spot],
	&"fly": [_glides, _swims_like_a_frog, _paddles, _flaps],
	&"soar": [_one_paw_ahead, _both_paws_ahead, _swept_back, _spirals],
	&"fall": [_falls_on_belly, _falls_on_back, _rows_with_arms],
}


# --- Jumps: off with its toes, everything pulled in at the top, and feet that reach for the ground

# What legs do in one, `apart` for one ahead of the other
static func _legs(pose: Joints, rising: float, apart: float, tucks: float) -> void:
	var up := maxf(rising, 0.0)
	var down := maxf(-rising, 0.0)
	var top := 1.0 - absf(rising)
	pose.left_leg = up * 0.35 - top * tucks - down * 0.3 - apart
	pose.right_leg = up * 0.35 - top * tucks - down * 0.2 + apart
	pose.left_knee = top * tucks * 1.1 + maxf(0.0, -apart) * 0.9
	pose.right_knee = top * tucks * 1.1 + maxf(0.0, apart) * 0.9
	# Off the ground with its toes, and heels first back onto it
	pose.left_toes = -up * 0.6 + down * 0.3
	pose.right_toes = pose.left_toes
	pose.left_lift = top * tucks * 0.035
	pose.right_lift = pose.left_lift
	pose.squash = up * 0.05


# Arms that are thrown up and float down later than the rest
static func _arms(pose: Joints, rising: float, low: float, high: float, swing: float) -> void:
	var out := lerpf(high, low, smoothstep(0.3, 1.0, rising))
	pose.left_arm = out
	pose.right_arm = out
	pose.left_arm_swing = swing
	pose.right_arm_swing = swing
	# Paws trail behind: below on the way up, and above on the way down
	pose.left_elbow = 0.25 + absf(rising) * 0.55
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = lerpf(Poses.ELBOW_UP, -0.4, smoothstep(0.0, 0.8, rising))
	pose.right_elbow_way = pose.left_elbow_way


static func _opens_up(pose: Joints, _time: float, rising: float) -> void:
	_legs(pose, rising, 0.42, 0.0)
	_arms(pose, rising, 1.2, 1.7, 0.0)
	pose.tail_lift = 0.18


static func _tucks_up(pose: Joints, _time: float, rising: float) -> void:
	_legs(pose, rising, 0.0, 0.95)
	_arms(pose, rising, 0.8, 1.2, -0.4)
	pose.leg_spread = 0.2
	pose.chest_lean = (1.0 - absf(rising)) * 0.12
	pose.nod = pose.chest_lean * -0.8
	pose.tail_lift = 0.22


# One paw ahead, off to save the day
static func _saves_the_day(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, -0.25, 0.0)
	pose.left_leg += 0.35
	pose.right_leg += 0.35
	pose.left_arm = 2.0 + rising * 0.2
	pose.left_arm_swing = -0.5
	pose.left_elbow = 0.3 + (1.0 - absf(rising)) * 0.25
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_arm = 0.7
	pose.right_arm_swing = 0.4 + rising * 0.15
	pose.right_elbow = 0.8 + sin(time * 9.0) * 0.12
	pose.lean = 0.16
	pose.sway = 0.08
	pose.tail_lift = 0.1


# Both paws up, wiggling its feet
static func _wiggles(pose: Joints, time: float, rising: float) -> void:
	var goes := sin(time * 22.0)
	var late := sin(time * 22.0 - 1.0)
	_legs(pose, rising, goes * 0.35, 0.0)
	pose.left_knee = 0.3 + late * 0.3
	pose.right_knee = 0.3 - late * 0.3
	pose.left_arm = 1.95 + late * 0.12
	pose.right_arm = 1.95 - late * 0.12
	pose.left_arm_swing = 0.25
	pose.right_arm_swing = 0.25
	pose.left_elbow = 0.4 + goes * 0.2
	pose.right_elbow = 0.4 - goes * 0.2
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.squash = 0.06


# Heels up behind
static func _kicks_heels(pose: Joints, _time: float, rising: float) -> void:
	var top := 1.0 - absf(rising)
	_legs(pose, rising, 0.0, 0.0)
	_arms(pose, rising, 1.0, 1.45, 0.3)
	pose.left_leg += 0.25 + top * 0.35
	pose.right_leg += 0.15 + top * 0.3
	pose.left_knee = 0.3 + top * 0.75
	pose.right_knee = 0.2 + top * 0.7
	pose.leg_spread = 0.1
	pose.lean = -0.08
	pose.chest_lean = top * -0.12
	pose.tail_lift = 0.2


# A long step through the air, arms against the legs
static func _strides(pose: Joints, _time: float, rising: float) -> void:
	_legs(pose, rising, 0.55, 0.0)
	pose.left_toes = 0.35
	pose.left_arm = 0.8
	pose.left_arm_swing = 0.75
	pose.left_elbow = 0.5 - rising * 0.25
	pose.right_arm = 0.75
	pose.right_arm_swing = -1.0
	pose.right_elbow = 0.8 + rising * 0.35
	pose.right_elbow_way = -0.3
	pose.lean = 0.1
	pose.twist = 0.15
	pose.chest_twist = -0.3
	pose.head_turn = 0.12
	pose.tail_lift = 0.12


# Arms out, and down as if on a sail
static func _sails(pose: Joints, time: float, rising: float) -> void:
	var flutters := sin(time * 15.0) * maxf(0.0, 0.4 - rising)
	_legs(pose, rising, 0.12, 0.35)
	pose.left_arm = 1.5 - rising * 0.35 + flutters * 0.12
	pose.right_arm = 1.5 - rising * 0.35 - flutters * 0.12
	pose.left_elbow = 0.35 + maxf(0.0, -rising) * 0.4 + flutters * 0.2
	pose.right_elbow = 0.35 + maxf(0.0, -rising) * 0.4 - flutters * 0.2
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.chest_lean = 0.1
	pose.nod = -0.1
	pose.tail_lift = 0.15


# --- Hovering

## Up and down a little, with its legs dangling.
static func _drifts(pose: Joints, time: float) -> void:
	pose.loose = 1.0
	pose.hop = 0.04 + sin(time * 1.9) * 0.055
	pose.sway = sin(time * 1.2) * 0.05
	pose.tail_curl = 0.0
	pose.tail_wag = 0.0
	pose.tail_lift = 0.04 + sin(time * 1.9 - 1.0) * 0.1
	pose.tail_swing = sin(time * 1.3) * 0.16
	pose.tail_tip = sin(time * 1.3 - 1.0) * 0.4


## Two feet that kick by turns, each knee a moment after its hip.
static func _kicks(pose: Joints, beat: float, middle: float, far: float, knee: float) -> void:
	var goes := sin(beat)
	var late := sin(beat - 1.1)
	pose.left_leg = middle + goes * far
	pose.right_leg = middle - goes * far
	pose.left_knee = knee * (0.5 + 0.5 * late)
	pose.right_knee = knee * (0.5 - 0.5 * late)
	pose.left_toes = -0.3 + late * 0.2
	pose.right_toes = -0.3 - late * 0.2


# Treading the air, with its paws out to the sides
static func _treads_air(pose: Joints, time: float, _effort: float) -> void:
	_drifts(pose, time)
	var paddle := sin(time * 3.4)
	var late := sin(time * 3.4 - 0.9)
	pose.lean = 0.1
	pose.nod = -0.08
	_kicks(pose, time * 3.4, -0.05, 0.4, 0.9)
	pose.right_arm = 1.15 + sin(time * 1.9 + 0.8) * 0.2
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = 0.05 - paddle * 0.25
	pose.right_arm_swing = 0.05 + paddle * 0.25
	pose.left_elbow = 0.5 + late * 0.35
	pose.right_elbow = 0.5 - late * 0.35


# Lying back as if in a hammock, paws on its belly, with one foot swinging
static func _lies_back(pose: Joints, time: float, _effort: float) -> void:
	_drifts(pose, time)
	pose.lean = -0.95
	pose.nod = 0.62
	Arms.both(pose, Arms.BELLY)
	var breathes := sin(time * 1.9)
	pose.left_elbow += breathes * 0.07
	pose.right_elbow += sin(time * 1.9 - 0.4) * 0.07
	pose.left_leg = -0.5
	pose.left_knee = 0.35
	pose.right_leg = -0.15 + sin(time * 2.4) * 0.28
	pose.right_knee = 0.4 - sin(time * 2.4 - 0.9) * 0.35
	pose.tail_lift = -0.5


# Sitting on nothing, legs crossed, paws on its knees
static func _sits_on_nothing(pose: Joints, time: float, _effort: float) -> void:
	_drifts(pose, time)
	pose.lean = -0.05
	pose.right_leg = -1.3
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.42
	pose.left_toes = sin(time * 2.1) * 0.15
	pose.right_toes = sin(time * 2.1 + 1.4) * 0.15
	pose.right_arm = 0.75
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.45
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_elbow = 0.55 + sin(time * 0.95 - 0.5) * 0.2
	pose.right_elbow = 0.55 - sin(time * 0.95 - 0.5) * 0.2
	pose.tilt = sin(time * 0.95) * 0.08


# Upright in the air as in water: both arms push down, and its feet go apart and together
static func _swims_on_the_spot(pose: Joints, time: float, _effort: float) -> void:
	_drifts(pose, time)
	var push := 0.5 - 0.5 * cos(time * 2.6)
	var late := 0.5 - 0.5 * cos(time * 2.6 - 0.9)
	pose.hop += push * 0.03
	pose.lean = 0.06
	pose.left_arm = 1.5 - push * 0.75
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -0.2
	pose.right_arm_swing = -0.2
	pose.left_elbow = 0.85 - late * 0.6
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = 0.6
	pose.right_elbow_way = 0.6
	pose.left_leg_out = 0.4 - late * 0.35
	pose.right_leg_out = pose.left_leg_out
	pose.left_leg = -0.25 + late * 0.35
	pose.right_leg = pose.left_leg
	pose.left_knee = 0.8 - late * 0.7
	pose.right_knee = pose.left_knee
	pose.left_toes = -0.4
	pose.right_toes = -0.4
	pose.nod = -0.04 + push * 0.05


# --- Flying

## Legs and tail that trail behind a body that lies in the air.
static func _trails(pose: Joints, time: float) -> void:
	pose.loose = 1.0
	pose.bell_tuck = 0.6
	pose.hop = sin(time * 2.1) * 0.03
	pose.tail_curl = 0.0
	pose.tail_wag = 0.0
	pose.tail_flat = 0.4
	pose.tail_lift = -0.3 + sin(time * 5.0) * 0.04
	pose.tail_swing = sin(time * 2.6) * 0.12
	pose.tail_tip = sin(time * 2.6 - 1.2) * 0.45


# Arms out like a plane, wobbling a bit
static func _glides(pose: Joints, time: float, _effort: float) -> void:
	_trails(pose, time)
	var wobble := sin(time * 1.7)
	var late := sin(time * 1.7 - 0.9)
	pose.lean = 1.12
	pose.nod = -1.02
	pose.left_arm = 1.45 + wobble * 0.16
	pose.right_arm = 1.45 - wobble * 0.16
	pose.right_arm_swing = 0.12
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_elbow = 0.3 + late * 0.22 + sin(time * 11.0) * 0.03
	pose.right_elbow = 0.3 - late * 0.22 + sin(time * 11.0 + 1.0) * 0.03
	# Paws swept back by the air
	pose.left_elbow_way = PI
	pose.right_elbow_way = PI
	pose.roll = wobble * 0.12
	_kicks(pose, time * 5.2, 0.05, 0.16, 0.45)
	pose.leg_spread = 0.1


# Swimming through the air like a frog
static func _swims_like_a_frog(pose: Joints, time: float, _effort: float) -> void:
	_trails(pose, time)
	var push := _pushed(time * 0.85)
	var late := _pushed(time * 0.85 - 0.09)
	pose.lean = 1.08 + push * 0.08
	pose.nod = -1.0 + push * 0.06
	pose.right_arm = 0.55 + sin(push * PI) * 0.85
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -1.75 + push * 1.85
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_elbow = 0.3 + sin(late * PI) * 0.75
	pose.right_elbow = pose.left_elbow
	pose.right_leg = 0.15 - (1.0 - push) * 0.75
	pose.left_leg = pose.right_leg
	pose.left_knee = (1.0 - late) * 1.1
	pose.right_knee = pose.left_knee
	pose.left_toes = -0.4
	pose.right_toes = -0.4
	pose.left_leg_out = sin(late * PI) * 0.4
	pose.right_leg_out = pose.left_leg_out
	pose.leg_spread = 0.12 + (1.0 - push) * 0.35
	pose.surge = sin(time * 0.85 * PI * 2.0 - 0.9) * 0.09
	pose.squash = (push - 0.5) * 0.06


# Out and back with a push, then slowly to the front again: from 0 to 1 and back in each round
static func _pushed(rounds: float) -> float:
	var stroke := fposmod(rounds, 1.0)
	return (1.0 - cos((stroke / 0.4) * PI)) / 2.0 if stroke < 0.4 else (1.0 + cos(((stroke - 0.4) / 0.6) * PI)) / 2.0


# Doggy-paddling
static func _paddles(pose: Joints, time: float, _effort: float) -> void:
	_trails(pose, time)
	var paddle := time * 7.0
	var late := sin(paddle - 1.2)
	pose.lean = 0.92
	pose.nod = -0.86
	pose.right_arm = 0.5
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -1.0 + sin(paddle) * 0.6
	pose.right_arm_swing = -1.0 - sin(paddle) * 0.6
	pose.left_elbow = 0.65 + late * 0.45
	pose.right_elbow = 0.65 - late * 0.45
	_kicks(pose, paddle + PI, -0.05, 0.4, 0.8)
	pose.chest_twist = sin(paddle) * 0.1


# With its arms for wings: a slow beat, wrists last
static func _flaps(pose: Joints, time: float, _effort: float) -> void:
	_trails(pose, time)
	var beat := time * 5.4
	var goes := sin(beat)
	var late := sin(beat - 1.2)
	pose.lean = 1.0
	pose.nod = -0.92
	pose.hop += cos(beat) * 0.02
	pose.left_arm = 1.45 + goes * 0.42
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = 0.1
	pose.right_arm_swing = 0.1
	pose.left_elbow = 0.05 - late * 0.6
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	_kicks(pose, time * 2.7, 0.0, 0.14, 0.5)
	pose.chest_lean = goes * 0.05


# --- In a hurry

# Feet that flutter behind it
static func _streams(pose: Joints, time: float) -> void:
	_trails(pose, time)
	pose.lean = 1.38
	pose.nod = -1.24
	_kicks(pose, time * 11.0, 0.04, 0.07, 0.3)
	pose.tail_lift -= 0.12
	pose.tail_shake = 0.03


# One paw ahead, off to save the day
static func _one_paw_ahead(pose: Joints, time: float, _effort: float) -> void:
	_streams(pose, time)
	# Beside its head, which would hide it otherwise
	pose.left_arm = 2.3 + sin(time * 9.0) * 0.03
	pose.left_arm_swing = -0.35
	pose.left_elbow = 0.12 + sin(time * 1.6) * 0.1
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.stretch = 0.3
	pose.right_arm = 0.5
	pose.right_arm_swing = 0.3 + sin(time * 1.6) * 0.06
	pose.right_elbow = 0.75 + sin(time * 1.6 - 0.9) * 0.18
	pose.chest_twist = -0.16


# Both paws ahead
static func _both_paws_ahead(pose: Joints, time: float, _effort: float) -> void:
	_streams(pose, time)
	pose.left_arm = 2.25 + sin(time * 9.0) * 0.03
	pose.right_arm = 2.25 + sin(time * 9.0 + 1.0) * 0.03
	pose.right_arm_swing = -0.35
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_elbow = 0.14 + sin(time * 1.9) * 0.12
	pose.right_elbow = 0.14 + sin(time * 1.9 - 1.0) * 0.12
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.stretch = 0.3


# Arms swept back like a jet
static func _swept_back(pose: Joints, time: float, _effort: float) -> void:
	_streams(pose, time)
	pose.right_arm = 0.85 + sin(time * 1.4) * 0.07
	pose.left_arm = 0.85 - sin(time * 1.4) * 0.07
	pose.right_arm_swing = 0.55
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_elbow = 0.4 + sin(time * 1.4 - 0.9) * 0.22 + sin(time * 13.0) * 0.03
	pose.right_elbow = 0.4 - sin(time * 1.4 - 0.9) * 0.22 + sin(time * 13.0 + 1.0) * 0.03
	pose.left_elbow_way = PI
	pose.right_elbow_way = PI


# From one side onto the other, one arm pulled in and the other one out
static func _spirals(pose: Joints, time: float, _effort: float) -> void:
	_streams(pose, time)
	var goes := sin(time * 1.3)
	var late := sin(time * 1.3 - 0.8)
	pose.roll = goes * 0.55
	pose.left_arm = 1.25 + goes * 0.45
	pose.right_arm = 1.25 - goes * 0.45
	pose.left_arm_swing = 0.2
	pose.right_arm_swing = 0.2
	pose.left_elbow = 0.5 - late * 0.35
	pose.right_elbow = 0.5 + late * 0.35
	pose.left_elbow_way = PI
	pose.right_elbow_way = PI
	pose.tail_swing = late * -0.3


# --- Falling

static func _falls_on_belly(pose: Joints, time: float, _effort: float) -> void:
	_trails(pose, time)
	pose.lean = 1.2
	pose.nod = -1.0
	pose.left_arm = 1.7 + sin(time * 13.0) * 0.12
	pose.right_arm = 1.7 + sin(time * 13.0 + 2.0) * 0.12
	pose.left_arm_swing = 0.4 + sin(time * 10.0) * 0.1
	pose.right_arm_swing = 0.4 - sin(time * 10.0) * 0.1
	pose.left_elbow = 0.45 + sin(time * 13.0 - 1.1) * 0.25
	pose.right_elbow = 0.45 + sin(time * 13.0 + 0.9) * 0.25
	pose.left_elbow_way = PI * 0.8
	pose.right_elbow_way = PI * 0.8
	_kicks(pose, time * 12.0, 0.25, 0.14, 0.7)
	pose.leg_spread = 0.5
	pose.tail_shake = 0.08


# On its back, with everything up in the air
static func _falls_on_back(pose: Joints, time: float, _effort: float) -> void:
	_trails(pose, time)
	pose.lean = -1.15
	pose.nod = 0.7
	pose.left_arm = 1.2 + sin(time * 13.0) * 0.15
	pose.right_arm = 1.2 + sin(time * 13.0 + 2.0) * 0.15
	pose.left_arm_swing = -1.2 + sin(time * 10.0) * 0.15
	pose.right_arm_swing = -1.2 - sin(time * 10.0) * 0.15
	pose.left_elbow = 0.4 + sin(time * 13.0 - 1.1) * 0.25
	pose.right_elbow = 0.4 + sin(time * 13.0 + 0.9) * 0.25
	pose.left_leg = -0.9 + sin(time * 12.0) * 0.2
	pose.right_leg = -0.9 + sin(time * 12.0 + 2.0) * 0.2
	pose.left_knee = 0.35 + sin(time * 12.0 - 1.0) * 0.25
	pose.right_knee = 0.35 + sin(time * 12.0 + 1.0) * 0.25
	pose.leg_spread = 0.35
	pose.tail_shake = 0.08


# Upright, with arms that go round and round for something to hold on to
static func _rows_with_arms(pose: Joints, time: float, _effort: float) -> void:
	_drifts(pose, time)
	var beat := time * 11.0
	pose.lean = 0.25 + sin(time * 3.0) * 0.1
	pose.nod = 0.1
	pose.left_arm = 1.45 + sin(beat) * 0.35
	pose.right_arm = 1.45 - sin(beat) * 0.35
	pose.left_arm_swing = cos(beat) * 0.5
	pose.right_arm_swing = -cos(beat) * 0.5
	pose.left_elbow = 0.45 + sin(beat - 1.2) * 0.3
	pose.right_elbow = 0.45 - sin(beat - 1.2) * 0.3
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	_kicks(pose, time * 10.0, -0.1, 0.55, 1.0)
	pose.tail_shake = 0.08
