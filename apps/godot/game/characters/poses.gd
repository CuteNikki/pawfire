class_name Poses
extends RefCounted
## All the ways to do everything: each changes a pose, for a moment in seconds, or in steps while walking.

## How much of a little jump is spent on the ground, landing and pushing off again.
const GROUNDED := 0.24
## How much of a bound is spent on the ground.
const PUSH := 0.3
## How quickly a paw goes over someone's fur, or up and down on it, and how long it takes to follow, in seconds.
const PATS_STROKE := 8.0
const PATS_PAT := 6.0
const PATS_BEHIND := 0.07
## How long someone is beside themselves with joy for somebody else, in seconds.
const JOY_FROM := 0.15
const JOY_FADES := 1.7
const JOY_UNTIL := 2.3
## How quickly paws paddle, and beat the water in deep water, and how far they are behind what they're told.
const PADDLE_SWIMS := 7.0
const PADDLE_STRUGGLES := 13.0
const PADDLE_BEHIND := 0.06
## What happens in deep water, in seconds: up from the first dip, struggling, going down, and gone.
const SINKING_UP := 0.45
const SINKING_DOWN := 1.9
const SINKING_GONE := 3.4

## How long a landing takes, and how much longer the hardest one, in seconds.
const LANDS := 0.45
const LANDS_HARD := 0.55

## How much longer an arm gets to wave next to its head instead of below it, by its own length.
const WAVES_HIGH := 0.6
## Which way an elbow folds for the paw to go up or down from there, if the arm is held out to its side.
const ELBOW_UP := PI / 2.0
const ELBOW_DOWN := -PI / 2.0
## How much of the way from one side to the other it takes for a paw to go up in the disco.
const DISCO_SNAPS := 0.45
## A wave through both arms: how often a second it goes from one paw to the other, how wide it is, and how far it goes on beyond a paw,
## all by how far apart those are.
const RIPPLES := 0.8
const RIPPLE_WIDE := 0.36
const RIPPLE_ENDS := 0.2
## How far the upper and the lower part of an arm turn for it, in radians, and how much less the lower one does up than down, as there's
## a head.
const RIPPLE_UPPER := 0.75
const RIPPLE_LOWER := 1.15
const RIPPLE_ROOM := 0.3

## Staying where it is, up there.
static var HOVERING: Array[Callable] = [_hovering_1, _hovering_2, _hovering_3]

## Getting along at an easy pace.
static var FLYING: Array[Callable] = [_flying_1, _flying_2, _flying_3]

## In a hurry.
static var SOARING: Array[Callable] = [_soaring_1, _soaring_2, _soaring_3]

## Dropping out of the sky, belly first and with everything stretched out.
static var FALLING: Array[Callable] = [_falling_1, _falling_2]

static var SIDE_TAKES: Array[Callable] = [lie_on_side, _side_2, _side_3]

## What tails do on their own, whatever the rest of the cat is up to. Moves that need the tail change it again.
## While walking, `time` counts steps as it does for the legs.
static var TAILS := {
	&"idle": [sway, question, flick, sweep, _tail_idle_5],
	&"walk": [_tail_walk_1, _tail_walk_2, _tail_walk_3],
	&"run": [_tail_run_1, _tail_run_2],
	&"sit": [sway, flick, _tail_sit_3, _tail_sit_4, question],
	# Reaching for the butterfly
	&"guest": [_tail_guest_1, flick],
}

## The different ways to do everything, described for one side: half of the time they're mirrored. What they do while they only stand
## or sit there is in `Fidgets`, and `ways_of` has both.
static var POSES: Dictionary[StringName, Array] = {
	&"walk": [step, _walk_2, _walk_3, _walk_4, skip, _walk_6, _walk_7],
	&"run": [step, skip, _run_3, bound, _run_5],
	&"walk rain": [_walk_huddled, _walk_covered, step, _walk_hurried, _walk_2],
	&"run rain": [_run_covered, step, _run_3, _run_ducked],
	&"walk storm": [_walk_braced, _walk_covered, _walk_huddled, _walk_shielded, _walk_hurried],
	&"run storm": [_run_braced, _run_covered, _run_ducked, _run_3],
	&"walk blizzard": [_walk_braced, _walk_shielded, _walk_huddled, _walk_held_on],
	&"run blizzard": [_run_braced, _walk_shielded, _run_ducked],
	&"jump": [_jump_1, _jump_2, _jump_3, _jump_4, _jump_5],
	&"hover": HOVERING,
	&"fly": FLYING,
	&"soar": SOARING,
	&"fall": FALLING,
	&"wave": [_wave_1, _wave_2, _wave_3, _wave_4, _wave_5],
	&"bow": [_bow_1, _bow_2],
	&"yes": [_yes_1, _yes_2],
	&"no": [_no_1, _no_2],
	&"shrug": [_shrug_1, _shrug_2],
	&"kiss": [_kiss_1, _kiss_2],
	&"love": [_love_1, _love_2],
	&"shy": [_shy_1, _shy_2],
	&"gasp": [_gasp_1, _gasp_2],
	&"cry": [_cry_1, _cry_2],
	&"grumpy": [_grumpy_1, _grumpy_2],
	&"stretch": [_stretch_1, _stretch_2],
	&"sleep": [sleep, _sleep_2],
	&"cheer": [_cheer_1, _cheer_2, _cheer_3],
	&"laugh": [_laugh_1, _laugh_2, _laugh_3],
	&"dance": [_dance_1, _dance_2, _dance_3, _dance_4, _dance_5, _dance_6, _dance_7, _dance_8, _dance_9],
	&"openArms": [open_arms, _open_arms_2, _open_arms_3],
	&"pat": [_pat_1, _pat_2],
	&"hug": [hug, _hug_2, _hug_3],
	&"lie": [lie, _lie_2, _lie_3],
	&"lieLeft": SIDE_TAKES,
	&"lieRight": SIDE_TAKES,
	&"lieBack": [lie_on_back, _lie_back_2, _lie_back_3, _lie_back_4],
}


## All ways to do something. Only asked for once both classes are there: neither of them may need the other one to be made.
static func ways_of(action: StringName) -> Array: return POSES[action] if action in POSES else Fidgets.SETS[action]


static func beat_of(time: float) -> float:
	return time * PI * 2.0


## Little jumps, `height` high, one for every half turn of `phase`: squashed on the ground, stretched on the way up
## and down. Returns how far up it is, up to 1.
static func bounce(pose: Joints, phase: float, height: float) -> float:
	# From -0.5 to 0.5, with the landing in the middle
	var part: float = phase / PI - round(phase / PI)
	if absf(part) < GROUNDED / 2.0:
		pose.hop = 0.0
		pose.squash -= cos((part / GROUNDED) * PI) * 0.1
		return 0.0
	# From 1 when it leaves the ground, to 0 at the top, and back
	var fall := (0.5 - absf(part)) / (0.5 - GROUNDED / 2.0)
	var up := 1.0 - fall * fall
	pose.hop = up * height
	pose.squash += fall * 0.06
	return up


## Nobody gets ahead evenly on their feet: every landing slows them down, and every push speeds them up again.
## `phase` is that of the jumps, or the steps, and `reach` how far they get ahead and behind, in metres.
static func surge(pose: Joints, phase: float, reach: float) -> void:
	pose.surge = sin(phase * 2.0) * -reach


## What every way of walking has in common.
static func step(pose: Joints, stride: float, effort: float) -> void:
	var swing := sin(stride) * (0.45 + effort * 0.55)
	pose.left_leg = swing
	pose.right_leg = -swing
	pose.left_arm_swing = -swing * 0.9
	pose.right_arm_swing = swing * 0.9
	pose.right_arm = 0.45 + effort * 0.25
	pose.left_arm = pose.right_arm
	pose.hop = absf(sin(stride)) * (0.025 + effort * 0.04)
	pose.lean = effort * 0.2
	pose.nod = effort * -0.12
	# The hips go along with the legs, and the shoulders with the arms
	pose.twist = sin(stride) * (0.08 + effort * 0.06)
	pose.chest_twist = sin(stride) * -(0.2 + effort * 0.12)
	pose.shift = sin(stride) * 0.012
	pose.sway = sin(stride) * 0.04
	pose.chest_sway = sin(stride) * -0.05
	surge(pose, stride, 0.03)


## Skipping: a hop on every step, one knee up and the other paw ahead.
static func skip(pose: Joints, stride: float, effort: float) -> void:
	# Every hop takes as long as two steps
	var side := sin(stride / 2.0)
	var up := bounce(pose, stride / 2.0, 0.05 + effort * 0.15)
	surge(pose, stride / 2.0, 0.07 + effort * 0.08)
	pose.left_leg = maxf(0.0, side) * -1.15 + maxf(0.0, -side) * 0.5
	pose.right_leg = maxf(0.0, -side) * -1.15 + maxf(0.0, side) * 0.5
	pose.right_arm = 0.6 + up * 0.35
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = side * 1.05
	pose.right_arm_swing = -side * 1.05
	pose.lean = effort * 0.08
	pose.twist = side * -0.1
	pose.chest_twist = side * 0.3
	pose.chest_lean = 0.05 - up * 0.13
	pose.tilt = side * 0.1
	pose.tail_lift = 0.08 + up * 0.18
	pose.tail_wag = side * 0.4


## Bounding like a bunny, both feet at once: it slows down where it lands, pushes off and shoots ahead.
static func bound(pose: Joints, stride: float, effort: float) -> void:
	var part := fmod((stride / (PI * 2.6)), 1.0)
	var landed := part < PUSH
	var time := part / PUSH if landed else (part - PUSH) / (1.0 - PUSH)
	# From 1 at the landing to -1 when it pushes off, and back in the air
	var ahead := 1.0 - 2.0 * time if landed else 2.0 * smooth(0.0, 1.0, time) - 1.0
	var up := 0.0 if landed else 4.0 * time * (1.0 - time)
	pose.hop = up * effort * 0.34
	pose.surge = ((ahead if landed else 2.0 * time - 1.0)) * effort * 0.3
	pose.squash = sin(time * PI) * -0.16 if landed else 0.09 * (1.0 - time)
	# The feet stay behind while they push, and reach ahead for the landing
	pose.right_leg = 0.1 - ahead * 0.85
	pose.left_leg = pose.right_leg
	pose.right_arm = 0.75
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.15 + ahead * 0.75
	pose.left_arm_swing = pose.right_arm_swing
	pose.lean = effort * (0.16 - ahead * 0.1)
	pose.chest_lean = 0.05 + ahead * 0.12
	pose.nod = -0.1 - ahead * 0.06
	pose.tail_lift = 0.05 + up * 0.25


## With its paws beside its hips. Any further in or ahead they would be inside the legs.
static func sit(pose: Joints, _time: float, _effort: float) -> void:
	pose.rest = 1.0
	pose.right_leg = -1.55
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.3
	pose.right_arm = 0.72
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.15
	pose.left_arm_swing = pose.right_arm_swing
	pose.lean = -0.06


## On its belly, with its chin on the ground and its paws beside its shoulders: ahead is where the head is.
static func lie(pose: Joints, _time: float, _effort: float) -> void:
	pose.rest = 1.0
	pose.lean = 1.34
	pose.nod = -1.3
	pose.bell_tuck = 1.0
	pose.right_arm = 1.1
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -1.25
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_leg = 0.12
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.15
	pose.tail_lift = -0.22


## On its left side, with its head on the ground.
static func lie_on_side(pose: Joints, _time: float, _effort: float) -> void:
	pose.rest = 1.0
	pose.roll = -PI / 2.0
	# The head is wider than the body, which would hang in the air without a bit of give
	pose.lean = 1.45
	pose.head_shift = -0.075
	pose.head_sink = 0.045
	# One paw under its cheek, where there'd be a gap otherwise
	pose.left_arm = 0.35
	pose.right_arm = 0.1
	pose.left_arm_swing = -1.8
	pose.right_arm_swing = -1.1
	pose.left_leg = -0.55
	pose.right_leg = -0.3
	pose.tail_lift = -0.1


# Curled up
static func _side_2(pose: Joints, time: float, _effort: float) -> void:
	lie_on_side(pose, time, 0.0)
	pose.nod = 0.22
	pose.left_leg = -1.15
	pose.right_leg = -0.95
	pose.right_arm_swing = -1.35
	pose.tail_lift = -0.3


# Stretched out, with a lazy paw
static func _side_3(pose: Joints, time: float, _effort: float) -> void:
	lie_on_side(pose, time, 0.0)
	pose.right_arm = 0.35
	pose.right_arm_swing = -0.9 + sin(time * 1.3) * 0.25
	pose.left_leg = 0.1
	pose.right_leg = -0.15 + sin(time * 1.3 + 1.0) * 0.12
	pose.tail_roll = sin(time * 1.6) * 0.35


## On its back, with its paws on its tummy.
static func lie_on_back(pose: Joints, _time: float, _effort: float) -> void:
	pose.rest = 1.0
	pose.roll = PI
	pose.lean = 1.57
	pose.head_ahead = 0.085
	pose.head_sink = 0.03
	pose.nod = 0.12
	pose.right_arm = 0.12
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.75
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_leg = -0.35
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.35
	# Between its legs, where there's room
	pose.tail_lift = -1.3


## Now and then, for a moment: up to 1 and back, `length` seconds long, every `every` seconds.
static func now_and_then(time: float, every: float, length: float) -> float:
	var part := (fmod(time, every)) / length
	return sin(part * PI) if part < 1.0 else 0.0


## Swishing gently, which goes with anything.
static func sway(pose: Joints, time: float, _effort: float) -> void:
	pose.tail_wag = sin(time * 1.7) * 0.2


## Up in the air, all the way from its root, but clear of the back.
static func raise(pose: Joints) -> void:
	pose.tail_lift = 0.34
	pose.tail_curl = -0.5


## Up, with the tip bent over like a question mark: a happy cat.
static func question(pose: Joints, time: float, _effort: float) -> void:
	raise(pose)
	pose.tail_wag = sin(time * 1.3) * 0.12 - 0.12
	pose.tail_tip = 0.85 + sin(time * 2.1) * 0.2


## Held still, but for the tip.
static func flick(pose: Joints, time: float, _effort: float) -> void:
	pose.tail_wag = sin(time * 0.9) * 0.1
	pose.tail_tip = now_and_then(time, 1.9, 0.35) * 0.9 - now_and_then(time + 1.5, 1.9, 0.35) * 0.9


## All of it from one side to the other, close to the ground.
static func sweep(pose: Joints, time: float, _effort: float) -> void:
	pose.tail_flat = 0.6
	pose.tail_lift = 0.03
	pose.tail_swing = sin(time * 1.5) * 0.24
	pose.tail_tip = sin(time * 1.5 - 1.0) * 0.35


# Straight up and trembling: so happy to see you
static func _tail_idle_5(pose: Joints, time: float, _effort: float) -> void:
	raise(pose)
	pose.tail_shake = 0.02 + now_and_then(time, 2.4, 1.4) * 0.05


static func _tail_walk_1(pose: Joints, stride: float, effort: float) -> void:
	pose.tail_wag = sin(stride) * 0.25
	pose.tail_lift = effort * 0.14


static func _tail_walk_2(pose: Joints, stride: float, _effort: float) -> void:
	question(pose, stride / 4.0, 0.0)


# Swinging along with the hips
static func _tail_walk_3(pose: Joints, stride: float, _effort: float) -> void:
	pose.tail_flat = 0.35
	pose.tail_swing = sin(stride) * -0.2
	pose.tail_tip = sin(stride - 1.0) * -0.35


# Streaming behind
static func _tail_run_1(pose: Joints, stride: float, _effort: float) -> void:
	pose.tail_flat = 0.85
	pose.tail_lift = 0.07 + sin(stride) * 0.06
	pose.tail_swing = sin(stride / 2.0) * 0.12
	pose.tail_tip = sin(stride / 2.0 - 1.2) * 0.4


# Up like a flag
static func _tail_run_2(pose: Joints, stride: float, _effort: float) -> void:
	raise(pose)
	pose.tail_curl += sin(stride) * 0.12
	pose.tail_wag = sin(stride) * 0.25


# Around its paws, with the tip tapping
static func _tail_sit_3(pose: Joints, time: float, _effort: float) -> void:
	pose.tail_flat = 1.0
	pose.tail_lift = 0.02
	pose.tail_swing = 0.72
	pose.tail_tip = now_and_then(time, 2.3, 0.3) * -0.5 - now_and_then(time + 1.9, 2.3, 0.3) * 0.4


# Sweeping the ground
static func _tail_sit_4(pose: Joints, time: float, _effort: float) -> void:
	pose.tail_flat = 1.0
	pose.tail_lift = 0.045
	pose.tail_swing = sin(time * 1.4) * 0.24
	pose.tail_tip = sin(time * 1.4 - 1.0) * 0.3


static func _tail_guest_1(pose: Joints, time: float, _effort: float) -> void:
	raise(pose)
	pose.tail_curl += sin(time * 3.0) * 0.12
	pose.tail_tip = sin(time * 6.0) * 0.25


## Reaching for the head of someone to its right, and leaning away, or its own head would be in the way.
static func reach_out(pose: Joints, time: float, _effort: float) -> void:
	pose.right_reach = smooth(0.1, 0.5, time) * (1.0 - smooth(2.6, 2.95, time))
	pose.sway = pose.right_reach * -0.2
	pose.chest_sway = pose.right_reach * -0.23
	pose.tilt = pose.right_reach * -0.2
	pose.left_arm = 0.5
	pose.left_arm_swing = 0.2
	pose.tail_wag = sin(time * 5.0) * 0.3


## Come here!
static func open_arms(pose: Joints, time: float, _effort: float) -> void:
	pose.right_arm = 1.42 + sin(time * 3.0) * 0.08
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.5
	pose.left_arm_swing = pose.right_arm_swing
	pose.chest_lean = 0.06
	pose.nod = -0.08
	pose.tail_wag = sin(time * 6.0) * 0.35


## Tummy to tummy with their heads together. Both do exactly the same, so that they fit all the time. Their heads are
## bigger than their tummies, so they lean back a little.
static func hug(pose: Joints, time: float, _effort: float) -> void:
	# Every now and then a little tighter
	var squeeze := 0.5 - cos(time * 3.0) * 0.5
	pose.lean = -0.14
	pose.chest_lean = -0.18 + squeeze * 0.02
	pose.nod = 0.06
	pose.tilt = 0.07
	# One arm higher than the other's, and one lower
	pose.right_arm = 0.62 - squeeze * 0.02
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -0.68
	pose.right_arm_swing = -0.92
	# Elbows out, and paws on the other one's sides
	pose.left_elbow = 0.76 + squeeze * 0.04
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = ELBOW_DOWN
	pose.right_elbow_way = ELBOW_DOWN
	pose.stretch = 0.7
	pose.squash = squeeze * -0.02
	pose.tail_wag = sin(time * 4.0) * 0.3


## Up to 1 at `from`, and back down to 0 at `to`, `ease` seconds each.
static func held(from: float, to: float, time: float, ease: float = 0.35) -> float:
	return smooth(from, from + ease, time) * (1.0 - smooth(to - ease, to, time))


## Curled up on its side, breathing slowly.
static func sleep(pose: Joints, time: float, _effort: float) -> void:
	lie_on_side(pose, time, 0.0)
	var breath := sin(time * 1.3)
	pose.nod = 0.2 + breath * 0.02
	pose.left_leg = -1.1
	pose.right_leg = -0.92
	pose.right_arm_swing = -1.32
	pose.squash = breath * 0.022
	pose.tail_lift = -0.3


## What a paw does for a pat, by which way of doing it that is, and how often it has done so.
static func pats_until(style: int, time: float) -> int:
	# Each stroke begins where the last one turned around
	var turned := 0.5 if style == 0 else 0.0
	return floori(((time - PATS_BEHIND) * (PATS_STROKE if style == 0 else PATS_PAT)) / PI - turned)


# A spring in its step
static func _walk_2(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.hop *= 1.7
	pose.surge *= 1.7
	pose.tilt = sin(stride) * 0.09
	pose.tail_lift += 0.06


# Arms out, like on a tightrope
static func _walk_3(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.left_arm = 1.15 + sin(stride) * 0.22
	pose.right_arm = 1.15 - sin(stride) * 0.22
	pose.left_arm_swing *= 0.3
	pose.right_arm_swing *= 0.3


# Shoulders and hips along
static func _walk_4(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.twist *= 1.9
	pose.chest_twist *= 1.7
	pose.sway *= 1.8
	pose.shift *= 2.0
	pose.tail_wag *= 1.5


# Marching, knees and chin up
static func _walk_6(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	var side := sin(stride)
	pose.left_leg = maxf(0.0, side) * 0.3 - maxf(0.0, -side) * 1.05
	pose.right_leg = maxf(0.0, -side) * 0.3 - maxf(0.0, side) * 1.05
	pose.left_arm_swing = side * -0.95
	pose.right_arm_swing = side * 0.95
	pose.lean = 0.0
	pose.chest_lean = -0.08
	pose.nod = -0.06
	pose.tail_lift = 0.16


# Waddling like a penguin
static func _walk_7(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	var side := sin(stride)
	pose.left_leg *= 0.6
	pose.right_leg *= 0.6
	pose.shift = side * 0.03
	pose.sway = side * 0.12
	pose.chest_sway = side * 0.08
	pose.tilt = side * -0.1
	pose.right_arm = 0.85
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.25
	pose.left_arm_swing = pose.right_arm_swing
	pose.tail_wag = side * 0.5


# Paws trailing behind, head first
static func _run_3(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.lean = effort * 0.3
	pose.chest_lean = 0.12
	pose.nod = -0.32
	pose.left_arm = 0.55 + sin(stride * 2.0) * 0.06
	pose.right_arm = 0.55 - sin(stride * 2.0) * 0.06
	pose.right_arm_swing = 1.15
	pose.left_arm_swing = pose.right_arm_swing
	pose.chest_twist *= 0.4
	pose.tail_lift = 0.05


# Arms out, a plane that flies its curves
static func _run_5(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	var curve := sin(stride / 5.0)
	pose.left_arm = 1.5 + curve * 0.35
	pose.right_arm = 1.5 - curve * 0.35
	pose.right_arm_swing = 0.15
	pose.left_arm_swing = pose.right_arm_swing
	pose.sway += curve * 0.08
	pose.chest_sway = curve * 0.16
	pose.chest_twist = curve * 0.1
	pose.tilt = curve * -0.08


# Shoulders up, and arms around itself
static func _walk_huddled(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	Arms.fold(pose)
	pose.chest_twist *= 0.5
	pose.chest_lean = 0.14
	pose.nod = 0.06
	pose.squash = -0.035
	pose.tail_lift = -0.12


# One paw for a roof
static func _walk_covered(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.right_head = 1.0
	pose.paw_height = Fidgets.HAT
	pose.chest_lean = 0.1
	pose.nod = 0.06
	pose.squash = -0.03
	pose.tail_lift = -0.1


# Small quick steps, with its arms close: nearly there
static func _walk_hurried(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.left_arm = 0.12
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -0.45 - sin(stride) * 0.5
	pose.right_arm_swing = -0.45 + sin(stride) * 0.5
	pose.lean += 0.1
	pose.nod = 0.1
	pose.squash = -0.04
	pose.tail_lift = -0.15


# Out of here, with both of them up there
static func _run_covered(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.left_head = 1.0
	pose.right_head = 1.0
	pose.paw_height = Fidgets.HAT
	pose.lean = effort * 0.24
	pose.chest_lean = 0.12
	pose.nod = -0.08


# Head first, and arms behind it
static func _run_ducked(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.lean = effort * 0.32
	pose.chest_lean = 0.2
	pose.nod = -0.12
	pose.left_arm = 0.5
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = 0.75 - sin(stride) * 0.12
	pose.right_arm_swing = 0.75 + sin(stride) * 0.12
	pose.tail_flat = 0.6


# Leaning into the wind, one heavy step after the other
static func _walk_braced(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.lean = 0.2 + effort * 0.1 + sin(stride * 0.37) * 0.04
	pose.chest_lean = 0.12
	pose.nod = -0.1
	pose.squash = -0.05
	pose.sway *= 1.6
	pose.left_arm = 0.4
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -0.55 - sin(stride) * 0.25
	pose.right_arm_swing = -0.55 + sin(stride) * 0.25
	pose.left_elbow = 0.9
	pose.right_elbow = pose.left_elbow
	pose.tail_flat = 0.7
	pose.tail_lift = -0.05


# The same, with an arm to see where it's going
static func _walk_shielded(pose: Joints, stride: float, effort: float) -> void:
	_walk_braced(pose, stride, effort)
	pose.right_head = 1.0
	pose.paw_height = Fidgets.BROW
	pose.look_turn += 0.12
	pose.left_arm = 0.7
	pose.left_arm_swing = 0.25 - sin(stride) * 0.3


# Whatever is on its head stays there
static func _walk_held_on(pose: Joints, stride: float, effort: float) -> void:
	_walk_braced(pose, stride, effort)
	pose.right_head = 1.0
	pose.paw_height = Fidgets.HAT
	pose.nod = 0.04
	pose.left_arm = 0.6
	pose.left_arm_swing = -0.2 - sin(stride) * 0.3


static func _run_braced(pose: Joints, stride: float, effort: float) -> void:
	step(pose, stride, effort)
	pose.lean = effort * 0.36
	pose.chest_lean = 0.14
	pose.nod = -0.22
	pose.left_arm = 0.3
	pose.right_arm = pose.left_arm
	pose.tail_flat = 0.8


static func _jump_1(pose: Joints, _time: float, _effort: float) -> void:
	pose.left_arm = 1.7
	pose.right_arm = 1.7
	pose.left_leg = -0.5
	pose.right_leg = 0.5
	pose.squash = 0.06
	pose.tail_lift = 0.18


# Tucked up
static func _jump_2(pose: Joints, _time: float, _effort: float) -> void:
	pose.right_leg = -0.95
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.2
	pose.right_arm = 1.2
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.4
	pose.left_arm_swing = pose.right_arm_swing
	pose.tail_lift = 0.22


# One paw ahead, off to save the day
static func _jump_3(pose: Joints, _time: float, _effort: float) -> void:
	pose.left_arm = 2.2
	pose.left_arm_swing = -0.5
	pose.right_arm = 0.7
	pose.right_arm_swing = 0.5
	pose.left_leg = 0.65
	pose.right_leg = 0.15
	pose.lean = 0.16
	pose.sway = 0.08
	pose.tail_lift = 0.1


# Both paws up, wiggling its feet
static func _jump_4(pose: Joints, time: float, _effort: float) -> void:
	pose.right_arm = 2.15
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.35
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_leg = sin(time * 22.0) * 0.35
	pose.right_leg = -pose.left_leg
	pose.squash = 0.08


# Heels up behind
static func _jump_5(pose: Joints, _time: float, _effort: float) -> void:
	pose.left_leg = 0.85
	pose.right_leg = 0.7
	pose.right_arm = 1.45
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.4
	pose.left_arm_swing = pose.right_arm_swing
	pose.lean = -0.08
	pose.tail_lift = 0.2


# Out to the side and forward, as straight up the head would hide it
static func _wave_1(pose: Joints, time: float, _effort: float) -> void:
	var wave := sin(beat_of(time) * 2.2)
	# Out to its side, and up from the elbow on, which hardly moves
	pose.right_arm = 1.7 + wave * 0.06
	pose.right_arm_swing = 0.3
	pose.right_elbow = 0.42 + wave * 0.42
	pose.right_elbow_way = ELBOW_UP * 0.8
	pose.raised_stretch = 0.35
	pose.left_elbow = 0.4
	pose.shift = 0.03
	pose.sway = 0.03
	# Its head makes room for the paw
	pose.chest_sway = -0.12 + wave * 0.03
	pose.chest_twist = 0.12
	pose.tilt = -0.13 - wave * 0.03
	# The tail joins in
	raise(pose)
	pose.tail_wag = wave * -0.45


# With both, from one side to the other
static func _wave_2(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.2)
	pose.left_arm = 2.05 + side * 0.4
	pose.right_arm = 2.05 - side * 0.4
	pose.right_arm_swing = 0.35
	pose.raised_stretch = WAVES_HIGH
	pose.left_arm_swing = pose.right_arm_swing
	pose.shift = side * -0.035
	pose.sway = side * -0.06
	pose.chest_sway = side * 0.17
	pose.tilt = side * 0.08


# On its toes, to be seen from far away
static func _wave_3(pose: Joints, time: float, _effort: float) -> void:
	var wave := sin(beat_of(time) * 2.6)
	bounce(pose, beat_of(time) * 1.3, 0.09)
	pose.right_arm = 2.25 + wave * 0.4
	pose.right_arm_swing = 0.4
	pose.raised_stretch = WAVES_HIGH
	pose.left_arm = 0.6
	pose.chest_sway = 0.1 + wave * 0.04
	pose.chest_lean = -0.06
	pose.tail_wag = sin(beat_of(time) * 1.3) * 0.35


# Only a little one, next to its cheek
static func _wave_4(pose: Joints, time: float, _effort: float) -> void:
	var wave := sin(beat_of(time) * 3.2) * held(0.15, 2.0, time, 0.25)
	pose.right_arm = 1.25 + wave * 0.12
	pose.right_arm_swing = -0.95 + wave * 0.18
	pose.left_arm_swing = 0.55
	pose.tilt = -0.16 + wave * 0.02
	pose.chest_lean = 0.05
	pose.twist = sin(time * 3.0) * 0.08
	pose.left_leg = held(0.2, 2.0, time) * 0.3
	pose.tail_wag = wave * 0.3


# All of it goes along, slowly, as if someone was on a ship
static func _wave_5(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 0.9)
	pose.right_arm = 2.05 + side * 0.55
	pose.right_arm_swing = 0.35
	pose.raised_stretch = WAVES_HIGH
	pose.left_arm = 0.7
	pose.shift = side * -0.03
	pose.sway = side * -0.04
	pose.chest_sway = 0.06 + side * -0.16
	pose.tilt = side * -0.1
	pose.hop = held(0.2, 2.0, time) * 0.03
	raise(pose)


# One paw on its belly, and the other one out of the way
static func _bow_1(pose: Joints, time: float, _effort: float) -> void:
	var down := held(0.1, 2.0, time, 0.5)
	pose.lean = down * 0.24
	pose.chest_lean = down * 0.5
	pose.nod = down * 0.22
	pose.right_arm = 0.3
	pose.right_arm_swing = -0.95
	pose.left_arm = 0.4 + down * 0.8
	pose.left_arm_swing = down * 0.6
	pose.tail_lift = down * 0.22


# Paws out and one foot back, as with a dress
static func _bow_2(pose: Joints, time: float, _effort: float) -> void:
	var down := held(0.1, 2.0, time, 0.45)
	pose.right_arm = 0.5 + down * 0.55
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.15
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_leg = down * 0.5
	pose.squash = down * -0.08
	pose.chest_lean = down * 0.22
	pose.nod = down * 0.2
	pose.tilt = down * 0.14
	pose.tail_wag = sin(time * 5.0) * 0.25


static func _yes_1(pose: Joints, time: float, _effort: float) -> void:
	var nod := maxf(0.0, sin(beat_of(time) * 1.9)) * held(0.0, 1.6, time, 0.15)
	pose.nod = nod * 0.34 - 0.06
	pose.chest_lean = nod * 0.09
	pose.right_arm = 0.35
	pose.left_arm = pose.right_arm


# With all of it
static func _yes_2(pose: Joints, time: float, _effort: float) -> void:
	var nod := bounce(pose, beat_of(time) * 1.15, 0.05)
	pose.nod = 0.26 - nod * 0.36
	pose.chest_lean = 0.12 - nod * 0.14
	pose.right_arm = 0.45
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.95 + nod * 0.3
	pose.left_arm_swing = pose.right_arm_swing
	pose.tail_lift = 0.1 + nod * 0.15


static func _no_1(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.5) * held(0.0, 1.8, time, 0.15)
	pose.head_turn = side * 0.42
	pose.chest_twist = side * -0.08
	pose.nod = 0.05
	pose.right_arm = 0.3
	pose.left_arm = pose.right_arm


# Paws going along: no no no
static func _no_2(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.8) * held(0.0, 1.8, time, 0.15)
	pose.head_turn = side * -0.36
	pose.right_arm = 0.55 + side * 0.3
	pose.left_arm = pose.right_arm
	pose.right_arm = 0.55 - side * 0.3
	pose.right_arm_swing = -1.25
	pose.left_arm_swing = pose.right_arm_swing
	pose.chest_lean = -0.06
	pose.tail_wag = side * 0.3


static func _shrug_1(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.05, 1.7, time)
	pose.right_arm = 0.3 + up * 0.95
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = up * -0.55
	pose.left_arm_swing = pose.right_arm_swing
	pose.squash = up * -0.03
	pose.nod = up * 0.06
	pose.tilt = up * 0.24
	pose.chest_sway = up * -0.05


# Who knows? Looking to either side
static func _shrug_2(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.05, 1.7, time)
	pose.left_arm = 0.3 + up * (0.95 + sin(time * 7.0) * 0.12)
	pose.right_arm = 0.3 + up * (0.95 - sin(time * 7.0) * 0.12)
	pose.right_arm_swing = up * -0.45
	pose.left_arm_swing = pose.right_arm_swing
	pose.head_turn = sin(time * 3.6) * 0.3 * up
	pose.chest_lean = up * -0.08
	pose.tilt = up * -0.1


# From the mouth, and off it goes
static func _kiss_1(pose: Joints, time: float, _effort: float) -> void:
	var away := smooth(0.75, 1.15, time)
	var up := held(0.0, 2.1, time, 0.3)
	pose.right_arm = up * (0.1 + away * 1.0)
	pose.right_arm_swing = up * (-2.05 + away * 0.75)
	pose.stretch = up * (1.0 - away) * 0.35
	pose.chest_lean = up * (-0.04 + away * 0.18)
	pose.nod = up * (0.02 - away * 0.12)
	pose.tilt = away * up * 0.14
	pose.left_arm = 0.35
	pose.left_arm_swing = away * up * 0.5
	pose.left_leg = away * up * 0.5
	raise(pose)


# One with either paw
static func _kiss_2(pose: Joints, time: float, _effort: float) -> void:
	var away := smooth(0.7, 1.15, time)
	var up := held(0.0, 2.1, time, 0.3)
	pose.right_arm = up * (0.05 + away * 1.25)
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = up * (-2.0 + away * 0.9)
	pose.left_arm_swing = pose.right_arm_swing
	pose.stretch = up * (1.0 - away) * 0.35
	pose.chest_lean = up * (0.02 + away * 0.1)
	pose.hop = during(0.7, 1.2, time) * 0.07
	raise(pose)


# Paws at its cheeks, swaying
static func _love_1(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.0, 2.7, time)
	var side := sin(time * 3.4)
	pose.right_arm = up * 2.5
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = up * 1.1
	pose.left_arm_swing = pose.right_arm_swing
	pose.shift = side * 0.03
	pose.sway = side * 0.05
	pose.chest_sway = side * 0.1
	pose.tilt = side * 0.12
	raise(pose)
	pose.tail_wag = side * 0.4


# Paws at its heart, and up on its toes
static func _love_2(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.0, 2.7, time)
	bounce(pose, beat_of(time) * 1.2, 0.035)
	pose.right_arm = 0.2 * up
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -1.15 * up
	pose.left_arm_swing = pose.right_arm_swing
	pose.tilt = sin(time * 2.6) * 0.16
	pose.chest_twist = sin(time * 2.6) * 0.16
	pose.nod = -0.04
	raise(pose)
	pose.tail_tip = 0.7


# Turning from side to side, with a foot that doesn't know where to go
static func _shy_1(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(time * 3.0)
	pose.right_arm = 0.26
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.8
	pose.left_arm_swing = pose.right_arm_swing
	pose.twist = side * 0.2
	pose.chest_twist = side * 0.16
	pose.nod = 0.15
	pose.tilt = 0.14
	pose.left_leg = 0.3 + sin(time * 6.0) * 0.12
	pose.tail_lift = -0.15
	pose.tail_swing = 0.4


# Hiding its face, and having a look after all
static func _shy_2(pose: Joints, time: float, _effort: float) -> void:
	var hidden := held(0.0, 2.6, time) * (1.0 - during(1.1, 1.9, time) * 0.7)
	pose.right_arm = hidden * 0.25
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = hidden * -2.42
	pose.left_arm_swing = pose.right_arm_swing
	pose.stretch = hidden * 0.85
	pose.nod = hidden * 0.16
	pose.chest_lean = 0.05
	pose.twist = sin(time * 3.4) * 0.08
	pose.squash = hidden * -0.04
	pose.tail_lift = -0.2


# A jump back
static func _gasp_1(pose: Joints, time: float, _effort: float) -> void:
	var start := 1.0 - smooth(0.25, 1.7, time)
	pose.hop = during(0.0, 0.35, time) * 0.16
	pose.surge = smooth(0.0, 0.3, time) * -0.08 * start
	pose.lean = start * -0.12
	pose.chest_lean = start * -0.14
	pose.right_arm = 0.4 + start * 1.15
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = start * -0.35
	pose.left_arm_swing = pose.right_arm_swing
	pose.tail_lift = start * 0.35
	pose.tail_puff = start * 0.7


# Paws at its cheeks
static func _gasp_2(pose: Joints, time: float, _effort: float) -> void:
	var start := held(0.0, 1.8, time, 0.18)
	pose.hop = during(0.0, 0.3, time) * 0.08
	pose.right_arm = start * 2.45
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = start * 1.1
	pose.left_arm_swing = pose.right_arm_swing
	pose.nod = start * -0.12
	pose.chest_lean = start * -0.1
	pose.tail_lift = start * 0.3
	pose.tail_puff = start * 0.7


# Rubbing its eyes
static func _cry_1(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.0, 3.1, time)
	var rub := sin(time * 11.0)
	pose.left_arm = up * (0.3 + rub * 0.09)
	pose.right_arm = up * (0.3 - rub * 0.09)
	pose.left_arm_swing = up * (-2.42 + rub * 0.08)
	pose.right_arm_swing = up * (-2.42 - rub * 0.08)
	pose.stretch = up * 0.85
	pose.chest_lean = up * 0.12
	pose.nod = up * 0.14
	pose.squash = sin(time * 14.0) * 0.012 - up * 0.04
	pose.tail_lift = -0.28


# Head back, for everyone to hear
static func _cry_2(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.0, 3.1, time)
	var sob := sin(time * 9.0)
	pose.nod = up * (-0.3 + sob * 0.03)
	pose.chest_lean = up * (-0.08 + sob * 0.025)
	pose.right_arm = 0.3 + up * (0.2 + sob * 0.05)
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = up * 0.2
	pose.left_arm_swing = pose.right_arm_swing
	pose.squash = up * sob * 0.02
	pose.tail_lift = -0.28


# Stomping
static func _grumpy_1(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.1)
	var foot := pow(absf(side), 0.6)
	pose.left_leg = foot * -0.75 if side > 0.0 else 0.0
	pose.right_leg = foot * -0.75 if side < 0.0 else 0.0
	pose.sway = side * -0.05
	pose.squash = (1.0 - foot) * -0.05
	pose.right_arm = 0.45
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = 0.25 - side * 0.3
	pose.right_arm_swing = 0.25 + side * 0.3
	pose.chest_lean = 0.13
	pose.nod = 0.06
	pose.tail_swing = side * 0.6
	pose.tail_lift = -0.05


# Arms crossed, not looking, one foot tapping
static func _grumpy_2(pose: Joints, time: float, _effort: float) -> void:
	var away := held(0.0, 2.5, time)
	pose.right_arm = away * -0.1
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = away * -1.05
	pose.right_arm_swing = away * -0.85
	pose.twist = away * 0.22
	pose.head_turn = away * 0.4
	pose.nod = away * -0.1
	pose.left_leg = away * -0.28 * maxf(0.0, sin(time * 15.0))
	pose.tail_swing = sin(time * 6.0) * 0.6


# Paws up as high as they go
static func _stretch_1(pose: Joints, time: float, _effort: float) -> void:
	var up := held(0.1, 2.6, time, 0.7)
	var shake := sin(time * 26.0) * 0.02 * held(0.9, 2.0, time, 0.3)
	pose.left_arm = 0.3 + up * (2.0 + shake)
	pose.right_arm = 0.3 + up * (2.0 - shake)
	pose.right_arm_swing = up * 0.45
	pose.left_arm_swing = pose.right_arm_swing
	pose.stretch = up * 0.25
	pose.squash = up * 0.08
	pose.chest_lean = up * -0.16
	pose.nod = up * -0.14
	raise(pose)
	pose.tail_lift = 0.05 + up * 0.3


# To one side, and to the other
static func _stretch_2(pose: Joints, time: float, _effort: float) -> void:
	var side := held(0.0, 1.4, time, 0.45) - held(1.25, 2.7, time, 0.45)
	pose.left_arm = 0.5 + maxf(0.0, side) * 1.75
	pose.right_arm = 0.5 + maxf(0.0, -side) * 1.75
	pose.left_arm_swing = maxf(0.0, side) * 0.35
	pose.right_arm_swing = maxf(0.0, -side) * 0.35
	pose.stretch = absf(side) * 0.2
	pose.shift = side * 0.04
	pose.sway = side * -0.05
	pose.chest_sway = side * -0.3
	pose.tilt = side * -0.16
	pose.tail_wag = side * 0.4


# Dreaming of running
static func _sleep_2(pose: Joints, time: float, _effort: float) -> void:
	sleep(pose, time, 0.0)
	var dream := now_and_then(time, 7.0, 1.6)
	pose.left_leg += sin(time * 17.0) * 0.14 * dream
	pose.right_leg -= sin(time * 17.0) * 0.14 * dream
	pose.right_arm_swing += sin(time * 15.0) * 0.12 * dream
	pose.tail_swing = sin(time * 9.0) * 0.25 * dream


# Paws up, and higher with every jump
static func _cheer_1(pose: Joints, time: float, _effort: float) -> void:
	var up := bounce(pose, beat_of(time) * 1.1, 0.22)
	pose.right_arm = 1.8 + up * 0.5
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.25 + up * 0.3
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_leg = up * 0.35
	pose.right_leg = up * -0.15
	pose.chest_lean = 0.08 - up * 0.18
	pose.nod = -0.02 - up * 0.16
	pose.tail_lift = up * 0.15


# One paw after the other
static func _cheer_2(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.4)
	bounce(pose, beat_of(time) * 1.4, 0.12)
	pose.left_arm = 1.4 + side * 0.85
	pose.right_arm = 1.4 - side * 0.85
	pose.right_arm_swing = 0.4
	pose.left_arm_swing = pose.right_arm_swing
	pose.shift = side * 0.025
	pose.chest_sway = side * 0.15
	pose.chest_twist = side * -0.14
	pose.nod = -0.1
	# Round and round
	pose.tail_flat = 0.5
	pose.tail_lift = 0.16 + cos(beat_of(time) * 1.4) * 0.16
	pose.tail_swing = side * 0.3


# Kicking its feet up
static func _cheer_3(pose: Joints, time: float, _effort: float) -> void:
	var up := bounce(pose, beat_of(time), 0.26)
	pose.right_arm = 1.5 + up * 0.7
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.4
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_leg = up * -0.7
	pose.right_leg = up * 0.6
	pose.chest_twist = up * 0.18
	pose.chest_lean = 0.08 - up * 0.16
	pose.nod = up * -0.1
	pose.tail_lift = up * 0.2


# Holding its belly, shoulders shaking
static func _laugh_1(pose: Joints, time: float, _effort: float) -> void:
	var shake := sin(beat_of(time) * 4.0)
	pose.chest_lean = -0.1 + shake * 0.05
	pose.nod = -0.22 - shake * 0.05
	pose.squash = shake * 0.02
	pose.right_arm = 0.2
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.85 - shake * 0.08
	pose.left_arm_swing = pose.right_arm_swing
	pose.chest_sway = sin(beat_of(time) * 0.7) * 0.07
	pose.shift = sin(beat_of(time) * 0.7) * -0.015


# Doubled over
static func _laugh_2(pose: Joints, time: float, _effort: float) -> void:
	var shake := sin(beat_of(time) * 3.4)
	var down := 0.5 - cos(beat_of(time) * 0.8) * 0.5
	pose.lean = 0.08 + down * 0.1
	pose.chest_lean = 0.12 + down * 0.24 + shake * 0.045
	pose.nod = down * 0.1 + shake * 0.05
	pose.squash = down * -0.05
	pose.right_arm = 0.15
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.8 - down * 0.15
	pose.left_arm_swing = pose.right_arm_swing


# Slapping its leg
static func _laugh_3(pose: Joints, time: float, _effort: float) -> void:
	var slap := absf(sin(beat_of(time) * 1.5))
	var shake := sin(beat_of(time) * 3.4)
	pose.tilt = 0.14
	pose.nod = -0.14 + shake * 0.05
	pose.shift = -0.025
	pose.chest_sway = 0.1 + slap * 0.05
	pose.chest_lean = 0.2 - slap * 0.12 + shake * 0.03
	pose.chest_twist = slap * 0.12
	pose.right_arm = 0.35 + slap * 0.15
	pose.right_arm_swing = -0.3 - slap * 0.75
	pose.left_arm = 0.2
	pose.left_arm_swing = -0.8


# From one foot to the other
static func _dance_1(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.05)
	bounce(pose, beat_of(time) * 1.05, 0.07)
	pose.shift = side * 0.03
	pose.sway = side * 0.02
	pose.twist = side * 0.12
	pose.chest_sway = side * 0.16
	pose.chest_twist = side * 0.25
	pose.tilt = side * -0.2
	pose.left_arm = 1.35 + side * 0.7
	pose.right_arm = 1.35 - side * 0.7
	pose.left_leg = side * 0.35
	pose.right_leg = side * -0.35
	pose.tail_wag = side * 0.45


# Twisting, with its paws in front
static func _dance_2(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.5)
	bounce(pose, beat_of(time) * 1.5, 0.02)
	pose.twist = side * 0.28
	pose.chest_twist = side * 0.36
	pose.right_arm = 0.5
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -0.9 - side * 0.5
	pose.right_arm_swing = -0.9 + side * 0.5
	pose.tilt = side * 0.1
	pose.tail_wag = side * -0.5


# Kicks
static func _dance_3(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 0.9)
	var kick := bounce(pose, beat_of(time) * 0.9, 0.09)
	pose.left_leg = maxf(0.0, side) * -0.95
	pose.right_leg = maxf(0.0, -side) * -0.95
	pose.shift = side * -0.03
	pose.chest_twist = side * 0.22
	pose.lean = kick * -0.03
	pose.chest_lean = kick * -0.1
	pose.right_arm = 1.2
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = side * 0.5
	pose.right_arm_swing = side * -0.5
	pose.tail_wag = side * 0.35


# Paws in the air
static func _dance_4(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.05)
	bounce(pose, beat_of(time) * 1.05, 0.05)
	pose.left_arm = 2.05 + side * 0.25
	pose.right_arm = 2.05 - side * 0.25
	pose.right_arm_swing = 0.45
	pose.left_arm_swing = pose.right_arm_swing
	pose.shift = side * 0.035
	pose.sway = side * 0.03
	pose.chest_sway = side * 0.19
	pose.tilt = side * -0.12
	pose.tail_wag = side * 0.5


# Pointing to one side and the other
static func _dance_5(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 0.8)
	bounce(pose, beat_of(time) * 1.6, 0.05)
	# There in no time, and then it stays for the beat
	var points := smooth(-DISCO_SNAPS, DISCO_SNAPS, side)
	pose.left_arm = lerpf(1.2, 2.1, points)
	pose.right_arm = lerpf(2.1, 1.2, points)
	pose.left_arm_swing = 0.1
	pose.right_arm_swing = 0.1
	# The one that doesn't point is on its hip, with the elbow out
	pose.left_elbow = lerpf(1.92, 0.1, points)
	pose.right_elbow = lerpf(0.1, 1.92, points)
	pose.left_elbow_way = ELBOW_DOWN * 0.25
	pose.right_elbow_way = pose.left_elbow_way
	pose.stretch = 0.35
	pose.shift = side * -0.045
	pose.sway = side * -0.06
	pose.twist = side * -0.08
	pose.chest_twist = side * -0.22
	pose.chest_sway = side * 0.2
	pose.tilt = side * -0.02
	pose.tail_wag = side * 0.4


# Hips first
static func _dance_6(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.05)
	bounce(pose, beat_of(time) * 1.05, 0.025)
	pose.shift = side * -0.05
	pose.sway = side * -0.12
	pose.twist = side * 0.2
	pose.chest_sway = side * 0.26
	pose.chest_twist = side * -0.42
	pose.tilt = side * -0.14
	pose.left_arm = 1.2 + side * 0.65
	pose.right_arm = 1.2 - side * 0.65
	pose.left_arm_swing = side * 0.45
	pose.right_arm_swing = side * -0.45
	pose.left_leg = maxf(0.0, side) * -0.35
	pose.right_leg = maxf(0.0, -side) * -0.35
	pose.tail_wag = side * 0.5


# Twisting: the shoulders one way, the hips the other
static func _dance_7(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 1.5)
	var down := 0.5 - cos(beat_of(time) * 0.375) * 0.5
	pose.twist = side * 0.55
	pose.chest_twist = side * -1.0
	pose.shift = side * 0.025
	pose.squash = -0.02 - down * 0.09
	pose.chest_lean = 0.04 + down * 0.12
	pose.nod = down * -0.12
	pose.right_arm = 0.55
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -0.95 - side * 0.5
	pose.right_arm_swing = -0.95 + side * 0.5
	pose.tilt = side * 0.08
	pose.tail_wag = side * -0.5


# Clapping, once on either side
static func _dance_8(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(beat_of(time) * 0.8)
	var clap := pow(absf(sin(beat_of(time) * 0.8)), 3.0)
	bounce(pose, beat_of(time) * 1.6, 0.04)
	pose.shift = side * 0.035
	pose.sway = side * 0.04
	pose.chest_twist = side * 0.3
	pose.chest_sway = side * 0.1
	pose.tilt = side * -0.14
	pose.left_arm = 0.85 - clap * 0.75
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -1.3
	pose.right_arm_swing = pose.left_arm_swing
	pose.left_leg = maxf(0.0, -side) * -0.35
	pose.right_leg = maxf(0.0, side) * -0.35
	pose.tail_wag = side * 0.45


# A wave that goes from one paw through elbows and shoulders to the other, and back
static func _dance_9(pose: Joints, time: float, _effort: float) -> void:
	bounce(pose, beat_of(time) * 0.8, 0.03)
	var at := pingpong(time * RIPPLES, 1.0) * (1.0 + 2.0 * RIPPLE_ENDS) - RIPPLE_ENDS
	# How high it lifts each of these
	var paw := _rippled(at)
	var elbow := _rippled(at - 0.2)
	var shoulder := _rippled(at - 0.4)
	var other_shoulder := _rippled(at - 0.6)
	var other_elbow := _rippled(at - 0.8)
	var other_paw := _rippled(at - 1.0)
	pose.left_arm = 1.35 + (elbow - shoulder) * RIPPLE_UPPER
	pose.right_arm = 1.35 + (other_elbow - other_shoulder) * RIPPLE_UPPER
	# From where the upper part goes to where the lower one does
	pose.left_elbow = _folded(paw - elbow) - (elbow - shoulder) * RIPPLE_UPPER
	pose.right_elbow = _folded(other_paw - other_elbow) - (other_elbow - other_shoulder) * RIPPLE_UPPER
	pose.left_elbow_way = ELBOW_UP
	pose.right_elbow_way = ELBOW_UP
	pose.stretch = 0.35
	pose.chest_sway = (shoulder - other_shoulder) * 0.26
	var side := 1.0 - at * 2.0
	pose.sway = side * -0.07
	pose.shift = side * 0.035
	pose.tilt = side * 0.09
	pose.head_turn = side * 0.3
	pose.tail_wag = side * -0.45


# How high that wave is so far from its middle
static func _rippled(off: float) -> float: return 0.5 + 0.5 * cos(minf(absf(off) / RIPPLE_WIDE, 1.0) * PI)


# How far an elbow folds if the paw is so much higher than it
static func _folded(higher: float) -> float: return higher * (RIPPLE_LOWER - RIPPLE_ROOM * higher)


# On its toes with excitement
static func _open_arms_2(pose: Joints, time: float, _effort: float) -> void:
	open_arms(pose, time, 0.0)
	bounce(pose, time * 7.0, 0.035)


# Tilting its head: please?
static func _open_arms_3(pose: Joints, time: float, _effort: float) -> void:
	open_arms(pose, time, 0.0)
	pose.tilt = sin(time * 1.8) * 0.16
	pose.chest_sway = sin(time * 1.8) * 0.06


# Stroking
static func _pat_1(pose: Joints, time: float, _effort: float) -> void:
	reach_out(pose, time, 0.0)
	pose.reach_side = sin(time * PATS_STROKE) * 0.09


# Pat, pat, pat
static func _pat_2(pose: Joints, time: float, _effort: float) -> void:
	reach_out(pose, time, 0.0)
	pose.reach_up = absf(sin(time * PATS_PAT)) * 0.09


# Patting each other's back
static func _hug_2(pose: Joints, time: float, _effort: float) -> void:
	hug(pose, time, 0.0)
	pose.right_arm += absf(sin(time * 7.0)) * 0.2
	pose.tail_wag = sin(time * 7.0) * 0.35


# Too happy to keep both feet on the ground
static func _hug_3(pose: Joints, time: float, _effort: float) -> void:
	hug(pose, time, 0.0)
	var up := smooth(0.7, 1.1, time) * (1.0 - smooth(3.1, 3.5, time))
	pose.left_leg = up * 0.95
	pose.tail_lift = up * 0.2


# Flat out, with its paws along its sides
static func _lie_2(pose: Joints, time: float, _effort: float) -> void:
	lie(pose, time, 0.0)
	pose.nod = -1.2
	pose.right_arm = 0.5
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.15
	pose.left_arm_swing = pose.right_arm_swing
	pose.tail_roll = sin(time * 1.1) * 0.4


# Kicking its feet
static func _lie_3(pose: Joints, time: float, _effort: float) -> void:
	lie(pose, time, 0.0)
	pose.left_leg = 0.48 + sin(time * 5.0) * 0.3
	pose.right_leg = 0.48 - sin(time * 5.0) * 0.3
	pose.look_tilt += sin(time * 1.6) * 0.08


# Like a star
static func _lie_back_2(pose: Joints, time: float, _effort: float) -> void:
	lie_on_back(pose, time, 0.0)
	pose.right_arm = 1.75
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.0
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_leg = -0.1
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.6


# Wiggling its feet in the air
static func _lie_back_3(pose: Joints, time: float, _effort: float) -> void:
	lie_on_back(pose, time, 0.0)
	pose.left_leg = -1.2 + sin(time * 4.5) * 0.3
	pose.right_leg = -1.2 - sin(time * 4.5) * 0.3
	pose.tilt = sin(time * 1.5) * 0.1


# Reaching for something up there
static func _lie_back_4(pose: Joints, time: float, _effort: float) -> void:
	lie_on_back(pose, time, 0.0)
	pose.left_arm_swing = -1.5 + sin(time * 3.2) * 0.35
	pose.right_arm_swing = -1.5 - sin(time * 3.2) * 0.35
	pose.left_leg = -0.8


## Sitting on an edge, with its legs hanging down and swinging a little. Changes the pose.
static func dangle(pose: Joints, time: float) -> void:
	pose.dangle = 1.0
	pose.left_leg += 0.6 + sin(time * 2.6) * 0.16
	pose.right_leg += 0.6 + sin(time * 2.6 + PI) * 0.16
	pose.leg_spread = 0.12


## One paw at its cheek, which leans into it. Changes the pose.
static func scratch(pose: Joints, time: float) -> void:
	Fidgets.touch_head(pose, 0.0, 1.0, Fidgets.EAR + sin(time * 24.0) * 0.07)
	pose.chest_sway -= 0.05


## Little steps, to turn around on the spot. `amount` goes up to 1. Changes the pose.
static func shuffle(pose: Joints, time: float, amount: float) -> void:
	var foot := sin(time * 13.0)
	pose.left_leg += maxf(0.0, foot) * -0.5 * amount
	pose.right_leg += maxf(0.0, -foot) * -0.5 * amount
	pose.shift += foot * -0.012 * amount
	pose.sway += foot * 0.03 * amount
	pose.hop += absf(foot) * 0.018 * amount


## A burning tail comes before anything else: paws flapping, and hopping from one foot to the other.
static func flail(pose: Joints, time: float, standing: bool) -> void:
	var flap := sin(time * 26.0)
	pose.left_arm = 1.75 + flap * 0.4
	pose.right_arm = 1.75 - flap * 0.4
	pose.right_arm_swing = 0.3
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_elbow = 0.5 + flap * 0.3
	pose.right_elbow = 0.5 - flap * 0.3
	pose.left_elbow_way = ELBOW_UP
	pose.right_elbow_way = ELBOW_UP
	raise(pose)
	if not standing:
		return
	var foot := sin(time * 17.0)
	pose.left_leg = maxf(0.0, foot) * -0.75
	pose.right_leg = maxf(0.0, -foot) * -0.75
	pose.hop = absf(foot) * 0.06


## Keeps what hangs from its left paw off its body. Changes the pose.
static func arm_out(pose: Joints) -> void:
	pose.left_arm = maxf(pose.left_arm, 1.05)
	pose.left_arm_swing = minf(maxf(pose.left_arm_swing, -0.6), 0.5)


## How often its left paw has begun to pull through the water, and how often either of them has beaten it.
static func strokes_until(time: float) -> int:
	return floori((time * PADDLE_SWIMS) / (PI * 2.0) + 0.25)


static func beats_until(time: float) -> int:
	return floori(((time - PADDLE_BEHIND) * PADDLE_STRUGGLES) / PI + 0.5)


## Paws resting on the ring around its belly, or paddling beside it. Changes the pose.
static func arms_over_ring(pose: Joints, paddles: bool, paddling: float, speed: float) -> void:
	pose.left_arm = maxf(pose.left_arm, 1.05)
	pose.right_arm = maxf(pose.right_arm, 1.05)
	if not paddles:
		return
	var stroke := minf(1.0, speed / 2.0)
	pose.right_arm = 1.15
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -0.25 + sin(paddling * PADDLE_SWIMS) * 0.55 * stroke
	pose.right_arm_swing = -0.25 - sin(paddling * PADDLE_SWIMS) * 0.55 * stroke


## Back on the ground after a real jump, `time` seconds ago, for whoever stays there. `hard` is from 0 to 1 how far it fell, and
## `chance` from 0 to 1 decides how it goes. Changes the pose.
static func land(pose: Joints, time: float, hard: float, chance: float) -> void:
	var over := LANDS + hard * LANDS_HARD
	if time > over: return
	var down := smooth(0.0, 0.07, time) * (1.0 - smooth(over * 0.25, over, time))
	pose.squash -= down * (0.05 + hard * 0.07)
	# Out of whatever they were folded to
	pose.left_elbow = lerpf(pose.left_elbow, 0.35, down)
	pose.right_elbow = lerpf(pose.right_elbow, 0.35, down)
	pose.stretch *= 1.0 - down
	pose.leg_spread += down * 0.2
	if chance < 0.4 or hard < 0.25:
		# Knees and arms take it
		pose.chest_lean += down * (0.14 + hard * 0.16)
		pose.left_arm = lerpf(pose.left_arm, 0.95, down)
		pose.right_arm = lerpf(pose.right_arm, 0.95, down)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, 0.35, down)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, 0.35, down)
	elif chance < 0.75:
		# Nearly over: arms going round until it stands
		var wobble := sin(time * 16.0) * (1.0 - smooth(0.1, over, time))
		pose.lean += wobble * 0.13
		pose.nod -= wobble * 0.1
		pose.left_arm = lerpf(pose.left_arm, 1.5, down)
		pose.right_arm = lerpf(pose.right_arm, 1.5, down)
		pose.left_arm_swing += wobble * 0.9
		pose.right_arm_swing -= wobble * 0.9
	else:
		# One paw on the ground, as a hero would
		pose.squash -= down * 0.24
		pose.lean += down * 0.7
		pose.chest_lean += down * 0.48
		# With that shoulder down, as an arm is only as long as it is
		pose.chest_sway += down * 0.12
		pose.nod -= down * 0.95
		pose.right_elbow = lerpf(pose.right_elbow, 0.05, down)
		pose.left_arm = lerpf(pose.left_arm, 1.4, down)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, 0.9, down)
		pose.right_arm = lerpf(pose.right_arm, 0.1, down)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, -1.2, down)
		pose.right_leg += down * 0.55


## Carried by a floatie: bobbing along, legs kicking behind it. Changes the pose.
static func swim(pose: Joints, time: float, speed: float) -> void:
	var stroke := minf(1.0, speed / 2.0)
	var kick := sin(time * (2.4 + stroke * 9.0)) * (0.22 + stroke * 0.3)
	pose.left_leg = 0.15 + stroke * 0.55 + kick
	pose.right_leg = 0.15 + stroke * 0.55 - kick
	pose.surge = 0.0
	pose.shift = 0.0
	pose.twist = pose.shift
	pose.lean = 0.04 + stroke * 0.22
	pose.nod = -0.04 - stroke * 0.18
	pose.hop = sin(time * 1.9) * 0.022
	pose.sway = sin(time * 1.4) * 0.05


## From 0 to 1 between two moments, slowly at first and in the end.
static func smooth(from: float, to: float, time: float) -> float:
	var t := minf(1.0, maxf(0.0, (time - from) / (to - from)))
	return t * t * (3.0 - 2.0 * t)


## Up from 0 to 1 and back down again, between two moments.
static func during(from: float, to: float, time: float) -> float:
	return sin(PI * smooth(from, to, time))


## How hard it splashes around at a moment, up to 1.
static func splashing(time: float) -> float:
	return smooth(0.15, SINKING_UP, time) * (1.0 - smooth(SINKING_DOWN - 0.2, SINKING_DOWN + 0.35, time))


## How far down the cat is at a moment, in metres below where it can just breathe.
static func sink_depth(time: float, deepest: float) -> float:
	var dip := during(0.0, SINKING_UP, time) * 0.42 - splashing(time) * 0.27
	var bob := sin((time - SINKING_UP) * 6.5) * 0.07 * smooth(0.0, SINKING_UP, time)
	# A little lower every time, and then slowly at first
	var tired := smooth(SINKING_UP, SINKING_DOWN, time) * 0.1
	# On its back it's as low as it was standing, so it has to come up for its paws to be seen
	var back := smooth(SINKING_DOWN - 0.1, SINKING_DOWN + 0.45, time) * 0.5
	var gone := smooth(SINKING_DOWN + 0.45, SINKING_GONE + 0.15, time)
	return dip + (bob + tired - back) * (1.0 - gone) + deepest * gone


## In deep water: paws beating the surface and feet kicking, until it tips over backwards and the last to be seen are
## its paws, reaching up.
## Changes the pose.
static func struggle(pose: Joints, time: float) -> void:
	var strength := splashing(time)
	var last := smooth(SINKING_DOWN, SINKING_DOWN + 0.55, time)
	var beat := sin(time * PADDLE_STRUGGLES)
	# Beating the water beside its head, and then straight up as it lies back
	var wave := sin(time * 9.0) * 0.2 * last
	pose.left_arm = 2.05 + beat * 0.5 * strength - last * 1.75 + wave
	pose.right_arm = 2.05 - beat * 0.5 * strength - last * 1.75 - wave
	pose.left_arm_swing = -0.5 - last * 1.0
	pose.right_arm_swing = -0.5 - last * 1.15
	pose.left_leg = sin(time * 10.0) * 0.75 * strength + last * 0.35
	pose.right_leg = -sin(time * 10.0) * 0.75 * strength - last * 0.2
	pose.lean = -0.1 + sin(time * 4.1) * 0.07 * strength - last * 1.1
	pose.twist = sin(time * 5.0) * 0.28 * strength
	pose.sway = sin(time * 6.5) * 0.16 * strength
	pose.chest_sway = beat * 0.08 * strength
	pose.look_turn = sin(time * 3.4) * 0.45 * strength
	pose.look_nod = -0.12
	pose.nod = -0.18
	pose.stretch = strength * 0.5 + last * 0.9
	pose.tail_lift = 0.15
	pose.tail_wag = sin(time * 9.0) * 0.5 * strength


## Legs and tail that trail behind a body that lies in the air.
static func trail(pose: Joints, time: float) -> void:
	pose.loose = 1.0
	pose.bell_tuck = 0.6
	pose.hop = sin(time * 2.1) * 0.03
	pose.tail_curl = 0.0
	pose.tail_wag = pose.tail_curl
	pose.tail_flat = 0.4
	pose.tail_lift = -0.3 + sin(time * 5.0) * 0.04
	pose.tail_swing = sin(time * 2.6) * 0.12
	pose.tail_tip = sin(time * 2.6 - 1.2) * 0.45


## Up and down a little, with its legs dangling.
static func drift(pose: Joints, time: float) -> void:
	pose.loose = 1.0
	pose.hop = 0.04 + sin(time * 1.9) * 0.055
	pose.sway = sin(time * 1.2) * 0.05
	pose.tail_curl = 0.0
	pose.tail_wag = pose.tail_curl
	pose.tail_lift = 0.04 + sin(time * 1.9 - 1.0) * 0.1
	pose.tail_swing = sin(time * 1.3) * 0.16
	pose.tail_tip = sin(time * 1.3 - 1.0) * 0.4


# Treading the air, with its paws out to the sides
static func _hovering_1(pose: Joints, time: float, _effort: float) -> void:
	drift(pose, time)
	var paddle := sin(time * 3.4)
	pose.lean = 0.1
	pose.nod = -0.08
	pose.left_leg = 0.12 + paddle * 0.38
	pose.right_leg = 0.12 - paddle * 0.38
	pose.right_arm = 1.15 + sin(time * 1.9 + 0.8) * 0.25
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = 0.1 - paddle * 0.2
	pose.right_arm_swing = 0.1 + paddle * 0.2


# Lying back as if in a hammock, with one foot swinging
static func _hovering_2(pose: Joints, time: float, _effort: float) -> void:
	drift(pose, time)
	pose.lean = -0.95
	pose.nod = 0.62
	pose.right_arm = 0.3
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.75
	pose.left_arm_swing = pose.right_arm_swing
	pose.left_leg = -0.5
	pose.right_leg = -0.15 + sin(time * 2.4) * 0.28
	pose.tail_lift = -0.5


# Sitting on nothing, legs crossed, paws on its knees
static func _hovering_3(pose: Joints, time: float, _effort: float) -> void:
	drift(pose, time)
	pose.lean = -0.05
	pose.right_leg = -1.3
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.42
	pose.right_arm = 0.75
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.45
	pose.left_arm_swing = pose.right_arm_swing
	pose.tilt = sin(time * 0.95) * 0.08


# Arms out like a plane, wobbling a bit
static func _flying_1(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	var wobble := sin(time * 1.7)
	pose.lean = 1.12
	pose.nod = -1.02
	pose.left_arm = 1.5 + wobble * 0.16
	pose.right_arm = 1.5 - wobble * 0.16
	pose.right_arm_swing = 0.12
	pose.left_arm_swing = pose.right_arm_swing
	pose.roll = wobble * 0.12
	var kick := sin(time * 5.2) * 0.14
	pose.left_leg = 0.12 + kick
	pose.right_leg = 0.12 - kick
	pose.leg_spread = 0.1


# Swimming through the air like a frog
static func _flying_2(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	var stroke := fmod((time * 0.85), 1.0)
	# Out and back with a push, then slowly to the front again
	var push := (1.0 - cos((stroke / 0.4) * PI)) / 2.0 if stroke < 0.4 else (1.0 + cos(((stroke - 0.4) / 0.6) * PI)) / 2.0
	pose.lean = 1.08 + push * 0.08
	pose.nod = -1.0 + push * 0.06
	pose.right_arm = 0.55 + sin(push * PI) * 0.85
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -1.75 + push * 1.85
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_leg = 0.15 - (1.0 - push) * 0.75
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.12 + (1.0 - push) * 0.35
	pose.surge = sin(time * 0.85 * PI * 2.0 - 0.9) * 0.09
	pose.squash = (push - 0.5) * 0.06


# Doggy-paddling
static func _flying_3(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	var paddle := time * 7.0
	pose.lean = 0.92
	pose.nod = -0.86
	pose.right_arm = 0.5
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -1.0 + sin(paddle) * 0.6
	pose.right_arm_swing = -1.0 - sin(paddle) * 0.6
	pose.left_leg = 0.05 - sin(paddle) * 0.4
	pose.right_leg = 0.05 + sin(paddle) * 0.4
	pose.chest_twist = sin(paddle) * 0.1


# One paw ahead, off to save the day
static func _soaring_1(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	pose.lean = 1.36
	pose.nod = -1.22
	# Beside its head, which would hide it otherwise
	pose.left_arm = 2.3 + sin(time * 9.0) * 0.03
	pose.left_arm_swing = -0.35
	pose.stretch = 0.55
	pose.right_arm = 0.42
	pose.right_arm_swing = 0.3
	pose.left_leg = 0.05 + sin(time * 11.0) * 0.05
	pose.right_leg = -0.12 - sin(time * 11.0) * 0.05
	pose.chest_twist = -0.16
	pose.tail_lift -= 0.12
	pose.tail_shake = 0.03


# Both paws ahead
static func _soaring_2(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	pose.lean = 1.38
	pose.nod = -1.24
	pose.left_arm = 2.25 + sin(time * 9.0) * 0.03
	pose.right_arm = 2.25 + sin(time * 9.0 + 1.0) * 0.03
	pose.right_arm_swing = -0.35
	pose.left_arm_swing = pose.right_arm_swing
	pose.stretch = 0.55
	pose.left_leg = 0.08 + sin(time * 11.0) * 0.05
	pose.right_leg = 0.08 - sin(time * 11.0) * 0.05
	pose.tail_lift -= 0.12
	pose.tail_shake = 0.03


# Arms swept back like a jet
static func _soaring_3(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	pose.lean = 1.38
	pose.nod = -1.24
	pose.right_arm = 0.85 + sin(time * 8.0) * 0.03
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.55
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_leg = 0.08 + sin(time * 11.0) * 0.04
	pose.left_leg = pose.right_leg
	pose.tail_lift -= 0.12
	pose.tail_shake = 0.03


static func _falling_1(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	pose.lean = 1.2
	pose.nod = -1.0
	pose.left_arm = 1.75 + sin(time * 13.0) * 0.12
	pose.right_arm = 1.75 + sin(time * 13.0 + 2.0) * 0.12
	pose.left_arm_swing = 0.5 + sin(time * 10.0) * 0.1
	pose.right_arm_swing = 0.5 - sin(time * 10.0) * 0.1
	pose.left_leg = 0.45 + sin(time * 12.0) * 0.12
	pose.right_leg = 0.45 + sin(time * 12.0 + 2.0) * 0.12
	pose.leg_spread = 0.5
	pose.tail_shake = 0.08


# On its back, with everything up in the air
static func _falling_2(pose: Joints, time: float, _effort: float) -> void:
	trail(pose, time)
	pose.lean = -1.15
	pose.nod = 0.7
	pose.left_arm = 1.2 + sin(time * 13.0) * 0.15
	pose.right_arm = 1.2 + sin(time * 13.0 + 2.0) * 0.15
	pose.left_arm_swing = -1.2 + sin(time * 10.0) * 0.15
	pose.right_arm_swing = -1.2 - sin(time * 10.0) * 0.15
	pose.left_leg = -0.9 + sin(time * 12.0) * 0.2
	pose.right_leg = -0.9 + sin(time * 12.0 + 2.0) * 0.2
	pose.leg_spread = 0.35
	pose.tail_shake = 0.08


## Adds what a cat is doing to its pose, one part of the body after the other rather than all as one: moves start in the
## hips, and everything else follows a little later.
static func perform(take: Callable, pose: Joints, time: float) -> void:
	_before.copy(pose)
	take.call(pose, time, 0.0)
	take.call(_late.copy(_before), maxf(0.0, time - 0.045), 0.0)
	pose.chest_lean = _late.chest_lean
	pose.chest_sway = _late.chest_sway
	pose.chest_twist = _late.chest_twist
	take.call(_late.copy(_before), maxf(0.0, time - 0.08), 0.0)
	pose.left_arm = _late.left_arm
	pose.right_arm = _late.right_arm
	pose.nod = _late.nod
	pose.tilt = _late.tilt
	pose.head_turn = _late.head_turn
	take.call(_late.copy(_before), maxf(0.0, time - 0.11), 0.0)
	pose.left_arm_swing = _late.left_arm_swing
	pose.right_arm_swing = _late.right_arm_swing
	take.call(_late.copy(_before), maxf(0.0, time - 0.12), 0.0)
	# The lower part of an arm follows the upper one
	pose.left_elbow = _late.left_elbow
	pose.right_elbow = _late.right_elbow
	pose.left_elbow_way = _late.left_elbow_way
	pose.right_elbow_way = _late.right_elbow_way
	pose.tail_wag = _late.tail_wag
	pose.tail_lift = _late.tail_lift
	pose.tail_swing = _late.tail_swing


static var _before := Joints.new()
static var _late := Joints.new()


## Enjoying a paw on its head, whatever else it's doing, and bowing down to it. `from` is the way to whoever that is,
## in radians to the left. Changes the pose.
static func enjoy(pose: Joints, time: float, from: float) -> void:
	pose.look_nod = 0.14
	pose.look_turn = 0.0
	pose.look_tilt = sin(time * 8.0) * 0.07
	if absf(pose.lean) > 1.0: return
	# Backwards nobody bows
	var ahead := maxf(0.0, cos(from))
	var left := sin(from)
	pose.chest_lean += ahead * 0.34
	pose.chest_sway -= left * 0.34
	if pose.rest > 0.0: return
	# Far enough down that nobody has to reach up past their own head
	pose.lean += ahead * 0.3
	pose.sway -= left * 0.3
	pose.squash -= 0.08
	raise(pose)
	pose.tail_shake = 0.03


## Happy for someone else: hopping on its feet or on its seat, and clapping if its paws are free. Changes the pose.
static func rejoice(pose: Joints, time: float, joy: float, standing: bool, claps: bool) -> void:
	var amount := joy * smooth(0.0, JOY_FROM, time) * (1.0 - smooth(JOY_FADES, JOY_UNTIL, time))
	if amount <= 0.0: return
	var swing := sin(time * 9.0)
	var up := absf(swing) * amount
	if standing: pose.hop += up * 0.1
	pose.squash += (absf(swing) - 0.5) * 0.09 * amount
	pose.chest_sway += swing * 0.07 * amount
	pose.look_tilt += swing * 0.06 * amount
	pose.tail_wag += sin(time * 12.0) * 0.4 * amount
	if not claps: return
	var clap := minf(1.0, amount * 1.6)
	var open := 0.5 - cos(time * 18.0) / 2.0
	pose.left_head *= 1.0 - clap
	pose.right_head *= 1.0 - clap
	Arms.clap(pose, open, clap)
