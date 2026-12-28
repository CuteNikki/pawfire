class_name Airs
extends RefCounted
## All the ways to jump, to hover, to fly and to fall. Each changes a pose. For a jump, `time` is how long it has been in the air, in
## seconds, and `rising` goes from 1 on its way up to -1 on its way down. For the others it's their own time.

## How fast someone rises for `rising` to be 1, in m/s.
const RISES := 4.0
## From how many m/s on someone takes off with one foot, and not with both.
const LEAPS_FROM := 1.0

## By what `Poses.ways_of` calls them: a jump, staying where it is up there, getting along at an easy pace and in a hurry, and dropping out of
## the sky with everything stretched out.
static var SETS: Dictionary[StringName, Array] = {
	&"jump": [_springs, _opens_up, _tucks_up, _saves_the_day, _wiggles, _kicks_heels, _sails],
	&"jump walking": [_steps_over, _skips_up, _clicks_heels],
	&"jump running": [_strides, _hurdles, _soars_over],
	&"jump hopper": [_bounds, _twists],
	&"hover": [_treads_air, _lies_back, _sits_on_nothing, _swims_on_the_spot],
	&"fly": [_glides, _swims_like_a_frog, _paddles, _flaps],
	&"soar": [_one_paw_ahead, _both_paws_ahead, _swept_back, _spirals],
	&"fall": [_falls_on_belly, _falls_on_back, _rows_with_arms],
}


## What the ways to jump are called for someone of that species who came along at that speed.
static func leap(species: String, speed: float, runs_from: float) -> StringName:
	if Gaits.KINDS.get(species) == &"hopper": return &"jump hopper"
	if speed > runs_from: return &"jump running"
	return &"jump walking" if speed > LEAPS_FROM else &"jump"


# --- Jumps: off with its toes, a moment at the top where everything floats, and feet that reach for the ground

## From where on while it rises it still pushes, and from where on while it falls it reaches for the ground, as `rising` goes.
const PUSHES := 0.3
const REACHES := -0.2
## How much later the right leg does what the left one does, as `rising` goes.
const LEG_LATE := 0.25
## When arms are up after the start, and the lower half of them, in seconds.
const ARMS_UP := Vector2(0.0, 0.15)
const ELBOWS_OPEN := Vector2(0.03, 0.22)
## How far out feet are that reach for the ground, and arms meanwhile, in radians.
const REACHES_OUT := 0.28
const FALLS_ARMS := 1.55


## How much it pushes, floats and reaches at that moment, which is 1 together.
static func _part(rising: float) -> Vector3:
	var push := smoothstep(PUSHES, 1.0, rising)
	var reach := smoothstep(REACHES, -1.0, rising)
	return Vector3(push, 1.0 - push - reach, reach)


# What legs do in one, `apart` for the left one ahead of the other, and `tucks` for how far they're pulled up
static func _legs(pose: Joints, rising: float, apart: float, tucks: float) -> void:
	for is_left: bool in [true, false]:
		var part := _part(rising if is_left else minf(1.0, rising + LEG_LATE))
		var ahead := apart if is_left else -apart
		var swing := part.x * 0.5 - part.y * tucks * 0.95 - part.z * 0.3 - ahead * (0.55 * part.x + part.y + 0.5 * part.z)
		var most := Stride.most_bent(swing)
		var knee := minf(most, part.y * (0.3 + tucks * 0.5 + maxf(0.0, -ahead) * 1.3) + part.z * 0.2)
		var toes := maxf(knee - most, part.x * -0.75 - part.y * 0.3 - part.z * 0.4)
		var lift := part.y * tucks * 0.045
		if is_left:
			pose.left_leg = swing
			pose.left_knee = knee
			pose.left_toes = toes
			pose.left_lift = lift
			pose.left_leg_out = part.z * REACHES_OUT
		else:
			pose.right_leg = swing
			pose.right_knee = knee
			pose.right_toes = toes
			pose.right_lift = lift
			pose.right_leg_out = part.z * REACHES_OUT


# The body over them: stretched on the way up, a little round at the top, and eyes on where it lands
static func _body(pose: Joints, rising: float) -> void:
	var part := _part(rising)
	pose.squash = part.x * 0.105 + part.z * 0.045
	pose.chest_lean = part.x * -0.2 + part.y * 0.06 + part.z * 0.12
	pose.lean = part.z * 0.08
	pose.nod = part.x * -0.14 + part.z * 0.22
	pose.tail_lift = 0.16 - part.x * 0.3 + part.z * 0.5


# Arms that are thrown up from behind, float there, and are blown up a little on the way down. Elbows follow
static func _arms(pose: Joints, time: float, rising: float, high: float, ahead: float) -> void:
	var up := smoothstep(ARMS_UP.x, ARMS_UP.y, time)
	var opens := smoothstep(ELBOWS_OPEN.x, ELBOWS_OPEN.y, time)
	var part := _part(rising)
	pose.left_arm = lerpf(lerpf(0.5, high, up), FALLS_ARMS, part.z)
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = lerpf(lerpf(0.6, -ahead, up), 0.15, part.z)
	pose.right_arm_swing = pose.left_arm_swing
	pose.left_elbow = lerpf(1.1, 0.2, opens) + part.z * 0.55
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = lerpf(0.0, Poses.ELBOW_UP, smoothstep(0.4, -0.2, rising))
	pose.right_elbow_way = pose.left_elbow_way


# Straight up, arms and all
static func _springs(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.12, 0.25)
	_body(pose, rising)
	_arms(pose, time, rising, 1.75, 0.1)


static func _opens_up(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.0, 0.0)
	_body(pose, rising)
	_arms(pose, time, rising, 1.5, 0.0)
	var part := _part(rising)
	pose.left_leg_out += part.y * 0.5
	pose.right_leg_out = pose.left_leg_out


static func _tucks_up(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.0, 1.0)
	_body(pose, rising)
	_arms(pose, time, rising, 1.05, 0.55)
	pose.leg_spread = 0.16
	pose.chest_lean += _part(rising).y * 0.1


# One paw ahead, off to save the day
static func _saves_the_day(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, -0.3, 0.0)
	_body(pose, rising)
	_arms(pose, time, rising, 0.7, -0.4)
	var up := smoothstep(ARMS_UP.x, ARMS_UP.y, time)
	pose.left_arm = lerpf(0.5, 2.0, up) - _part(rising).z * 0.5
	pose.left_arm_swing = lerpf(0.6, -0.5, up)
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow = 0.8 + sin(time * 9.0) * 0.12
	pose.lean += 0.14
	pose.sway = 0.07


# Both paws up, wiggling its feet
static func _wiggles(pose: Joints, time: float, rising: float) -> void:
	var much := _part(rising).y
	var goes := sin(time * 20.0) * much
	var late := sin(time * 20.0 - 1.0) * much
	_legs(pose, rising, goes * 0.32, 0.0)
	_body(pose, rising)
	_arms(pose, time, rising, 1.85, -0.2)
	pose.left_knee = maxf(0.0, pose.left_knee + late * 0.25)
	pose.right_knee = maxf(0.0, pose.right_knee - late * 0.25)
	pose.left_arm += late * 0.12
	pose.right_arm -= late * 0.12
	pose.left_elbow += goes * 0.2
	pose.right_elbow -= goes * 0.2
	pose.chest_sway = goes * 0.06


# Heels up behind
static func _kicks_heels(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.0, 0.0)
	_body(pose, rising)
	_arms(pose, time, rising, 1.4, -0.35)
	var top := _part(rising).y
	pose.left_leg += top * 0.5
	pose.right_leg += top * 0.4
	pose.left_knee += top * 0.85
	pose.right_knee += top * 0.75
	pose.left_toes -= top * 0.3
	pose.right_toes -= top * 0.3
	pose.leg_spread = 0.08
	pose.chest_lean -= top * 0.2


# Arms out, and down as if on a sail
static func _sails(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.1, 0.45)
	_body(pose, rising)
	_arms(pose, time, rising, 1.45, 0.0)
	var flutters := sin(time * 15.0) * _part(rising).z
	pose.left_arm += flutters * 0.12
	pose.right_arm -= flutters * 0.12
	pose.left_elbow += flutters * 0.2
	pose.right_elbow -= flutters * 0.2


# --- From a walk or a run: off with one foot and onto the other, the left one ahead

# Arms go against the legs, and up a little in the air. `far` is how far they swing.
static func _arms_against(pose: Joints, time: float, rising: float, far: float, high: float) -> void:
	var goes := smoothstep(ARMS_UP.x, ARMS_UP.y, time)
	var opens := smoothstep(ELBOWS_OPEN.x, ELBOWS_OPEN.y, time)
	var part := _part(rising)
	pose.left_arm = lerpf(lerpf(0.5, high, goes), FALLS_ARMS, part.z * 0.8)
	pose.right_arm = lerpf(lerpf(0.5, high * 0.9, goes), FALLS_ARMS, part.z * 0.8)
	pose.left_arm_swing = far * goes * (1.0 - part.z * 0.7)
	pose.right_arm_swing = -far * 1.25 * goes * (1.0 - part.z * 0.7)
	pose.left_elbow = lerpf(0.7, 0.35, opens) + part.z * 0.4
	pose.right_elbow = lerpf(0.4, 0.8, opens) - part.z * 0.2
	pose.left_elbow_way = Poses.ELBOW_UP * part.z
	pose.right_elbow_way = Poses.ELBOW_UP * part.z * 0.6


# An easy step over something
static func _steps_over(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.42, 0.25)
	_body(pose, rising)
	_arms_against(pose, time, rising, 0.55, 0.85)
	pose.chest_twist = _part(rising).y * -0.18


# One knee up, as in a skip
static func _skips_up(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.3, 0.55)
	_body(pose, rising)
	_arms_against(pose, time, rising, 0.8, 1.1)
	var top := _part(rising).y
	pose.right_leg += top * 0.45
	pose.right_knee += top * 0.3
	pose.chest_twist = top * -0.12
	pose.tilt = top * 0.08


# Heels together at the side
static func _clicks_heels(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.1, 0.1)
	_body(pose, rising)
	_arms(pose, time, rising, 1.5, 0.0)
	var top := _part(rising).y
	pose.left_leg_out += top * 0.62
	pose.right_leg_out += top * -0.3
	pose.sway = top * 0.14
	pose.chest_sway = top * -0.2
	pose.tilt = top * 0.1


# --- In a run

# A long step through the air
static func _strides(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.8, 0.1)
	_body(pose, rising)
	_arms_against(pose, time, rising, 0.85, 1.0)
	var part := _part(rising)
	pose.lean += 0.12 + part.x * 0.08
	pose.nod -= 0.1 + part.x * 0.06
	pose.chest_twist = part.y * -0.26
	pose.head_turn = part.y * 0.12


# Low over a hurdle, with the other leg drawn up behind
static func _hurdles(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.62, 0.35)
	_body(pose, rising)
	_arms_against(pose, time, rising, 0.6, 1.25)
	var part := _part(rising)
	pose.right_leg_out += part.y * 0.42
	pose.lean += 0.1 + part.y * 0.12
	pose.nod -= 0.08 + part.y * 0.12
	pose.chest_twist = part.y * -0.15


# Arms out like wings
static func _soars_over(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, rising, 0.5, 0.0)
	_body(pose, rising)
	_arms(pose, time, rising, 1.5, -0.25)
	var part := _part(rising)
	pose.left_arm += part.y * 0.12
	pose.lean += 0.14 + part.y * 0.1
	pose.nod -= 0.1 + part.y * 0.1


# --- Those who hop anyway: off with both feet, which are far behind for a moment and then far ahead

static func _bounds(pose: Joints, time: float, rising: float) -> void:
	_legs(pose, minf(1.0, rising + 0.15), 0.0, 0.35)
	_body(pose, rising)
	_arms(pose, time, rising, 0.8, 0.75)
	var part := _part(rising)
	pose.lean += part.x * 0.16 - part.z * 0.12
	pose.nod += part.x * -0.12 + part.z * 0.1
	pose.left_leg -= part.z * 0.2
	pose.right_leg -= part.z * 0.2


# With a twist, as bunnies do when they're happy
static func _twists(pose: Joints, time: float, rising: float) -> void:
	_bounds(pose, time, rising)
	var top := _part(rising).y
	pose.twist = top * 0.5
	pose.chest_twist = top * -0.55
	pose.chest_sway = top * 0.12
	pose.left_leg_out += top * 0.3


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
