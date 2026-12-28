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

## How quickly someone steps from one foot to the other to turn around, in radians a second, and how far a foot turns at most.
const SHUFFLES := 12.0
const SHUFFLE_FAR := 0.45
## How long it takes to come to rest after a walk, in seconds.
const SETTLES := 0.9
## How long a landing takes, and how much longer the hardest one, in seconds.
const LANDS := 0.55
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
## or sit there is in `Fidgets`, the emotes are in `Emotes`, what gets them from one place to another in `Gaits` and `Airs`, and `ways_of`
## has them all.
static var POSES: Dictionary[StringName, Array] = {
	&"sleep": [sleep, _sleep_2, _sleep_3, _sleep_4],
	&"dance": [_dance_1, _dance_2, _dance_3, _dance_4, _dance_5, _dance_6, _dance_7, _dance_8, _dance_9],
	&"openArms": [open_arms, _open_arms_2, _open_arms_3],
	# Strokes and pats by turns, which is what `pats_until` and the sounds go by
	&"pat": [_pat_1, _pat_2, _pat_3, _pat_4],
	&"hug": [hug, _hug_2, _hug_3],
	&"lie": [lie, _lie_2, _lie_3],
	&"lieLeft": SIDE_TAKES,
	&"lieRight": SIDE_TAKES,
	&"lieBack": [lie_on_back, _lie_back_2, _lie_back_3, _lie_back_4],
}


## All ways to do something. Only asked for once both classes are there: neither of them may need the other one to be made.
static func ways_of(action: StringName) -> Array:
	if action in POSES: return POSES[action]
	if action in Gaits.SETS: return Gaits.SETS[action]
	if action in Airs.SETS: return Airs.SETS[action]
	return Emotes.SETS[action] if action in Emotes.SETS else Fidgets.SETS[action]


static func beat_of(time: float) -> float:
	return time * PI * 2.0


## Little jumps, `height` high, one for every half turn of `phase`: a little lower on the ground, stretched on the way up
## and down. Returns how far up it is, up to 1.
static func bounce(pose: Joints, phase: float, height: float) -> float:
	# From -0.5 to 0.5, with the landing in the middle
	var part: float = phase / PI - round(phase / PI)
	if absf(part) < GROUNDED / 2.0:
		pose.hop = 0.0
		pose.squash -= cos((part / GROUNDED) * PI) * 0.055
		pose.chest_lean += cos((part / GROUNDED) * PI) * 0.05
		return 0.0
	# From 1 when it leaves the ground, to 0 at the top, and back
	var fall := (0.5 - absf(part)) / (0.5 - GROUNDED / 2.0)
	var up := 1.0 - fall * fall
	pose.hop = up * height
	pose.squash += fall * 0.04
	return up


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
	pose.right_arm_swing = -1.0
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


## When a paw comes down from a head again, in seconds.
const LETS_GO := 2.55

## How far a paw is on its way to a head, from 0 to 1.
static func reach_at(time: float) -> float: return smooth(0.15, 0.7, time) * (1.0 - smooth(LETS_GO, 2.95, time))


## Reaching for the head of someone to its right, and leaning away, or its own head would be in the way.
static func reach_out(pose: Joints, time: float, _effort: float) -> void:
	pose.right_reach = reach_at(time)
	pose.sway = pose.right_reach * -0.06
	pose.chest_sway = pose.right_reach * -0.14
	# With that shoulder over to them and its head out of the way
	pose.hop = pose.right_reach * 0.02
	pose.twist = pose.right_reach * 0.3
	pose.chest_twist = pose.right_reach * 0.35
	pose.head_turn = pose.right_reach * -0.5
	pose.lean = pose.right_reach * 0.14
	pose.chest_lean = pose.right_reach * 0.1
	pose.tilt = pose.right_reach * -0.2
	pose.nod = pose.right_reach * -0.2
	pose.left_arm = 0.5
	pose.left_arm_swing = 0.2
	pose.left_elbow = 0.5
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


## The same with glasses on one of them or on both: their heads stay further apart, and those are tilted past each other.
static func beside_glasses(pose: Joints) -> void:
	pose.lean -= 0.07
	pose.tilt += 0.15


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
	var turned := 0.5 if style % 2 == 0 else 0.0
	return floori(((time - PATS_BEHIND) * (PATS_STROKE if style % 2 == 0 else PATS_PAT)) / PI - turned)


# Dreaming of running
static func _sleep_2(pose: Joints, time: float, _effort: float) -> void:
	sleep(pose, time, 0.0)
	var dream := now_and_then(time, 7.0, 1.6)
	pose.left_leg += sin(time * 17.0) * 0.14 * dream
	pose.right_leg -= sin(time * 17.0) * 0.14 * dream
	pose.right_arm_swing += sin(time * 15.0) * 0.12 * dream
	pose.tail_swing = sin(time * 9.0) * 0.25 * dream


# A deep breath and a sigh every now and then, and its tail around itself
static func _sleep_3(pose: Joints, time: float, _effort: float) -> void:
	sleep(pose, time, 0.0)
	var sigh := now_and_then(time, 8.0, 2.4)
	pose.squash += sigh * 0.05
	pose.chest_lean += sigh * -0.05
	pose.nod += sigh * -0.06
	pose.tail_swing = 0.35 + sin(time * 0.8) * 0.12
	pose.tail_tip = 0.5


# Kneading its pillow in a dream, one paw after the other
static func _sleep_4(pose: Joints, time: float, _effort: float) -> void:
	sleep(pose, time, 0.0)
	var dream := now_and_then(time + 3.0, 9.0, 3.6)
	var kneads := sin(time * 5.0) * dream
	pose.right_arm_swing += kneads * 0.12
	pose.left_arm_swing -= kneads * 0.12
	pose.tail_tip = 0.3 + sin(time * 2.2) * 0.3 * dream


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
	pose.squash = -0.02 - down * 0.035
	pose.leg_spread = down * 0.3
	pose.chest_lean = 0.04 + down * 0.2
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
	pose.reach_side = sin(time * PATS_STROKE) * 0.06


# Pat, pat, pat
static func _pat_2(pose: Joints, time: float, _effort: float) -> void:
	reach_out(pose, time, 0.0)
	pose.reach_up = absf(sin(time * PATS_PAT)) * 0.06


# Round and round, as if to mess up its fur
static func _pat_3(pose: Joints, time: float, _effort: float) -> void:
	reach_out(pose, time, 0.0)
	pose.reach_side = sin(time * PATS_STROKE) * 0.045
	pose.reach_up = cos(time * PATS_STROKE) * 0.035
	pose.hop += absf(sin(time * PATS_STROKE / 2.0)) * 0.015 * pose.right_reach


# With one foot up and the other paw at its heart
static func _pat_4(pose: Joints, time: float, _effort: float) -> void:
	reach_out(pose, time, 0.0)
	pose.reach_up = absf(sin(time * PATS_PAT)) * 0.045
	Arms.left(pose, Arms.BELLY, pose.right_reach)
	pose.left_leg = pose.right_reach * 0.55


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


## Little steps, to turn around on the spot: one foot stays where it is on the ground while the body turns over it, and the other one is
## lifted to where it stands next. `turning` is how fast, in radians a second, and `amount` goes up to 1. Changes the pose.
static func shuffle(pose: Joints, time: float, turning: float, amount: float) -> void:
	var step := time * SHUFFLES
	var foot := sin(step)
	var far := clampf(turning * PI / SHUFFLES / 2.0, -SHUFFLE_FAR, SHUFFLE_FAR) * amount
	pose.left_leg_turn -= cos(step) * far
	pose.right_leg_turn -= cos(step) * far
	pose.left_lift += maxf(0.0, foot) * 0.04 * amount
	pose.right_lift += maxf(0.0, -foot) * 0.04 * amount
	pose.left_toes -= maxf(0.0, foot) * 0.3 * amount
	pose.right_toes -= maxf(0.0, -foot) * 0.3 * amount
	pose.shift += foot * -0.018 * amount
	pose.sway += foot * 0.035 * amount
	pose.rise -= (0.01 - absf(foot) * 0.012) * amount
	# Shoulders and head are there first, and the paws last
	pose.chest_twist += clampf(turning * 0.05, -0.25, 0.25) * amount
	pose.look_turn += clampf(turning * 0.06, -0.3, 0.3) * amount
	pose.left_elbow += (0.2 + 0.15 * sin(step - 0.9)) * amount
	pose.right_elbow += (0.2 - 0.15 * sin(step - 0.9)) * amount
	pose.left_arm += clampf(turning * 0.04, -0.1, 0.25) * amount
	pose.right_arm += clampf(turning * -0.04, -0.1, 0.25) * amount


## What's left of a walk that ended `time` seconds ago: the body goes on for a moment and comes back, and arms swing out. `hard` is from 0
## to 1 how fast it was. Changes the pose.
static func settle(pose: Joints, time: float, hard: float) -> void:
	if time > SETTLES: return
	var left := exp(-time * 5.0) * (1.0 - smooth(SETTLES * 0.6, SETTLES, time)) * hard
	var swing := sin(time * 10.0) * left
	var late := sin(time * 10.0 - 0.9) * left
	pose.lean += swing * 0.09
	pose.chest_lean += late * 0.13
	pose.nod -= (swing * 0.09 + late * 0.13) * 0.6
	pose.rise -= maxf(0.0, swing) * 0.03
	pose.tail_lift -= late * 0.25
	# Only arms that hang
	pose.left_arm_swing -= late * 0.55 * maxf(0.0, 1.0 - pose.left_elbow)
	pose.right_arm_swing -= late * 0.4 * maxf(0.0, 1.0 - pose.right_elbow)
	pose.left_elbow += left * 0.35
	pose.right_elbow += left * 0.35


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


## How far up arms are over a swim ring at most while its owner walks, in radians, and how much of their swing is left.
const OVER_RING := 1.3
const OVER_RING_SWINGS := 0.42

## Paws resting on the ring around its belly, or paddling beside it. Changes the pose.
static func arms_over_ring(pose: Joints, paddles: bool, paddling: float, speed: float, walks := false) -> void:
	pose.left_arm = maxf(pose.left_arm, 1.05)
	pose.right_arm = maxf(pose.right_arm, 1.05)
	# There's little room for them to swing
	if walks:
		pose.left_arm = minf(pose.left_arm, OVER_RING)
		pose.right_arm = minf(pose.right_arm, OVER_RING)
		pose.left_arm_swing *= OVER_RING_SWINGS
		pose.right_arm_swing *= OVER_RING_SWINGS
	if not paddles:
		return
	var stroke := minf(1.0, speed / 2.0)
	pose.right_arm = 1.15
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = -0.25 + sin(paddling * PADDLE_SWIMS) * 0.55 * stroke
	pose.right_arm_swing = -0.25 - sin(paddling * PADDLE_SWIMS) * 0.55 * stroke
	pose.left_elbow = (0.45 + sin(paddling * PADDLE_SWIMS - 1.1) * 0.35) * stroke
	pose.right_elbow = (0.45 - sin(paddling * PADDLE_SWIMS - 1.1) * 0.35) * stroke
	pose.left_elbow_way = 0.0
	pose.right_elbow_way = 0.0


## A knock that something gives in to and comes back from: 1 at its most, `after` so many seconds.
static func knock(time: float, after: float) -> float: return time / after * exp(1.0 - time / after) if time > 0.0 else 0.0


## How long each part takes until it gives the most to a landing, in seconds, one after the other, and how much longer after a long fall.
const KNEES_GIVE := 0.07
const CHEST_GIVES := 0.1
const ARMS_GIVE := 0.13
const GIVES_LONGER := 0.05

## Back on the ground after a real jump, `time` seconds ago: knees give first, then the back, then arms swing down, and paws last. `hard` is from
## 0 to 1 how far it fell, and `chance` what it does about a hard one if it doesn't walk on. `much` is how much of that there is, and changes the pose.
static func land(pose: Joints, time: float, hard: float, chance: float, walks: bool, much: float) -> void:
	var over := LANDS + hard * LANDS_HARD
	if time > over: return
	var longer := hard * GIVES_LONGER
	much *= (0.65 if walks else 1.0) * (1.0 - smooth(over * 0.6, over, time))
	var knees := knock(time, KNEES_GIVE + longer) * much
	var back := knock(time - 0.03, CHEST_GIVES + longer) * much
	var arms := knock(time - 0.05, ARMS_GIVE + longer) * much
	var paws := knock(time - 0.11, ARMS_GIVE + longer) * much
	pose.rise -= knees * (0.04 + hard * 0.014)
	pose.chest_lean += back * (0.15 + hard * 0.14)
	pose.lean += back * (0.04 + hard * 0.08)
	# Its head stays up first, and nods then
	pose.nod += arms * 0.12 - back * (0.14 + hard * 0.16)
	pose.left_arm += arms * 0.3
	pose.right_arm += arms * 0.3
	pose.left_elbow += paws * 0.45
	pose.right_elbow += paws * 0.45
	pose.tail_lift += back * 0.16 - paws * 0.12
	if walks: return
	var down := smooth(0.0, 0.1, time) * (1.0 - smooth(over * 0.25, over, time)) * much
	pose.left_leg_turn += down * 0.15
	pose.right_leg_turn += down * 0.15
	pose.left_arm_swing += arms * 0.25
	pose.right_arm_swing += arms * 0.25
	if chance < 0.4 or hard < 0.25:
		# One foot ahead
		pose.left_leg -= down * (0.16 + hard * 0.3)
		pose.right_leg += down * (0.14 + hard * 0.3)
	elif chance < 0.75:
		# Nearly over: arms going round until it stands
		var wobble := sin(time * 16.0) * (1.0 - smooth(0.1, over, time))
		pose.lean += wobble * 0.13
		pose.nod -= wobble * 0.1
		pose.left_arm = lerpf(pose.left_arm, 1.5, down)
		pose.right_arm = lerpf(pose.right_arm, 1.5, down)
		pose.left_arm_swing += wobble * 0.9
		pose.right_arm_swing -= wobble * 0.9
		pose.left_elbow += sin(time * 16.0 - 1.0) * 0.3 * down
		pose.right_elbow -= sin(time * 16.0 - 1.0) * 0.3 * down
		pose.left_toes += wobble * 0.3
		pose.right_toes += wobble * 0.3
	else:
		# One paw on the ground, as a hero would
		pose.lean += down * 0.86
		pose.chest_lean += down * 0.6
		# With that shoulder down, as an arm is only as long as it is
		pose.chest_sway += down * 0.3
		pose.nod -= down * 1.16
		pose.right_elbow = lerpf(pose.right_elbow, 0.05, down)
		pose.left_arm = lerpf(pose.left_arm, 1.4, down)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, 0.9, down)
		pose.right_arm = lerpf(pose.right_arm, 0.1, down)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, -1.5, down)
		pose.right_leg += down * 1.15
		pose.left_leg -= down * 0.85
		pose.hop -= down * 0.036


## How long coming down in water goes on, in seconds, how quickly it bobs up and down, in radians a second, and how much of that is left
## after a second, as a power.
const PLUNGES := 1.3
const BOBS := 10.0
const BOBS_LESS := 3.6

## Down into water that takes all of it, `time` seconds ago: nothing to land on, so arms go out and up, and whoever is carried goes under a little
## and comes up again. `deep` is from 0 to 1. Changes the pose.
static func plunge(pose: Joints, time: float, hard: float, deep: float, floats: bool) -> void:
	var much := deep * (1.0 - smooth(PLUNGES * 0.6, PLUNGES, time))
	var arms := knock(time, 0.2) * much
	var paws := knock(time - 0.07, 0.24) * much
	pose.left_arm += arms * (0.75 + hard * 0.3)
	pose.right_arm += arms * (0.75 + hard * 0.3)
	pose.left_arm_swing -= arms * 0.15
	pose.right_arm_swing -= arms * 0.15
	pose.left_elbow = lerpf(pose.left_elbow, 0.85, minf(paws, 1.0))
	pose.right_elbow = lerpf(pose.right_elbow, 0.85, minf(paws, 1.0))
	pose.left_elbow_way = lerpf(pose.left_elbow_way, ELBOW_UP, minf(paws, 1.0))
	pose.right_elbow_way = lerpf(pose.right_elbow_way, ELBOW_UP, minf(paws, 1.0))
	# Chin up, out of the splash
	pose.nod -= arms * 0.14
	pose.tail_lift += paws * 0.2
	if not floats:
		pose.rise -= knock(time, 0.12) * much * 0.014
		return
	var bob := sin(time * BOBS) * exp(-time * BOBS_LESS) * much
	pose.hop -= bob * (0.12 + hard * 0.08)
	pose.lean += sin(time * BOBS - 1.2) * exp(-time * BOBS_LESS) * much * 0.1
	pose.leg_spread += arms * 0.25


## Carried by a floatie: bobbing along, legs kicking behind it. Changes the pose.
static func swim(pose: Joints, time: float, speed: float) -> void:
	var stroke := minf(1.0, speed / 2.0)
	kick(pose, time, stroke)
	pose.surge = 0.0
	pose.rise = 0.0
	pose.shift = 0.0
	pose.twist = pose.shift
	pose.lean = 0.04 + stroke * 0.22
	pose.nod = -0.04 - stroke * 0.18
	pose.hop = sin(time * 1.9) * 0.022
	# Pushed together at the bottom, and long again on its way up
	pose.squash += cos(time * 1.9 + 0.6) * 0.018
	pose.sway = sin(time * 1.4) * 0.05


## Its legs while a floatie carries it, up to a `stroke` of 1 as fast as it swims: knees after hips, and toes last.
static func kick(pose: Joints, time: float, stroke: float) -> void:
	var beat := time * (2.4 + stroke * 9.0)
	var goes := sin(beat) * (0.22 + stroke * 0.26)
	var late := sin(beat - 1.1)
	pose.left_leg = 0.1 + stroke * 0.45 + goes
	pose.right_leg = 0.1 + stroke * 0.45 - goes
	pose.left_knee = 0.3 + late * 0.25
	pose.right_knee = 0.3 - late * 0.25
	pose.left_toes = -0.25 + sin(beat - 1.9) * 0.2
	pose.right_toes = -0.25 - sin(beat - 1.9) * 0.2
	# Nothing of a step is left
	pose.left_lift = 0.0
	pose.right_lift = 0.0
	pose.left_leg_out = 0.0
	pose.right_leg_out = 0.0
	pose.rise = 0.0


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


## Adds what a cat is doing to its pose, one part of the body after the other rather than all as one: moves start in the
## hips, and everything else follows a little later.
static func perform(take: Callable, pose: Joints, time: float) -> void:
	_before.copy(pose)
	take.call(pose, time, 0.0)
	take.call(_late.copy_followers(_before), maxf(0.0, time - 0.045), 0.0)
	pose.chest_lean = _late.chest_lean
	pose.chest_sway = _late.chest_sway
	pose.chest_twist = _late.chest_twist
	take.call(_late.copy_followers(_before), maxf(0.0, time - 0.08), 0.0)
	pose.left_arm = _late.left_arm
	pose.right_arm = _late.right_arm
	pose.nod = _late.nod
	pose.tilt = _late.tilt
	pose.head_turn = _late.head_turn
	take.call(_late.copy_followers(_before), maxf(0.0, time - 0.12), 0.0)
	pose.left_arm_swing = _late.left_arm_swing
	pose.right_arm_swing = _late.right_arm_swing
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
## in radians to the left. `share` of the way there. Changes the pose.
static func enjoy(pose: Joints, time: float, from: float, share: float) -> void:
	pose.look_nod = lerpf(pose.look_nod, 0.14, share)
	pose.look_turn = lerpf(pose.look_turn, 0.0, share)
	pose.look_tilt = lerpf(pose.look_tilt, sin(time * 8.0) * 0.07, share)
	if absf(pose.lean) > 1.0: return
	# Backwards nobody bows
	var ahead := maxf(0.0, cos(from)) * share
	var left := sin(from) * share
	pose.chest_lean += ahead * 0.34
	pose.chest_sway -= left * 0.34
	if pose.rest > 0.0: return
	# Not so far that their heads would touch
	pose.lean += ahead * 0.1
	pose.sway -= left * 0.1
	pose.squash -= 0.02 * share
	raise(pose)
	pose.tail_shake = lerpf(pose.tail_shake, 0.03, share)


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
