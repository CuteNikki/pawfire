class_name Gaits
extends RefCounted
## All the ways to walk and to run. Each changes a pose for a moment in its steps, `stride` in radians, where the left foot is right below
## its hip at 0 and the right one half a turn later. `effort` is how fast it goes, from 0 to 1 for a run. See `Stride` for what the feet do.

const FAST := 6.4
## How much later than its shoulder an elbow swings, and the shoulders than the hips, in radians of a step.
const ELBOW_LATE := 0.6
const CHEST_LATE := 0.3
## How much of what its body does a head doesn't join in.
const HEAD_CALM := 0.8

# How far ahead a foot lands and how far behind it leaves the ground, how far its toes are up then and its heel, how high it's lifted and
# how far its knee folds, how high the body jumps, how far it's slower and faster, how many rounds for a usual one, and how much later the
# right foot is
static var STROLLS := Stride.new(0.09, 0.17, 0.35, 0.7, 0.045, 0.5, 0.03)
static var SPRINGS := Stride.new(0.09, 0.17, 0.3, 0.85, 0.06, 0.7, 0.075, 0.035)
static var BALANCES := Stride.new(0.1, 0.13, 0.1, 0.6, 0.06, 0.35, 0.02)
static var SWAGGERS := Stride.new(0.1, 0.16, 0.4, 0.6, 0.04, 0.4, 0.022)
static var MARCHES := Stride.new(0.11, 0.13, 0.35, 0.4, 0.085, 0.25, 0.035)
static var WADDLES := Stride.new(0.07, 0.1, 0.15, 0.25, 0.04, 0.0, 0.015)
static var TIPTOES := Stride.new(0.04, 0.12, 0.0, 0.35, 0.045, 0.45, 0.02, 0.01, 1.5).on_toes(0.28)
static var SHUFFLES := Stride.new(0.08, 0.15, 0.1, 0.45, 0.024, 0.2, 0.012)
static var SKIPS := Stride.new(0.12, 0.17, 0.25, 0.8, 0.06, 0.75, 0.12, 0.05, 0.5)
static var RUNS := Stride.new(0.12, 0.2, 0.25, 0.9, 0.06, 1.0, 0.055, 0.03)
static var SPRINTS := Stride.new(0.13, 0.22, 0.05, 1.0, 0.075, 0.9, 0.05, 0.03)
static var BOUNDS := Stride.new(0.1, 0.16, 0.3, 0.9, 0.05, 0.6, 0.2, 0.05, 0.77, 0.0)
static var HOPS := Stride.new(0.1, 0.15, 0.25, 0.8, 0.03, 0.45, 0.11, 0.04, 0.85, 0.0)
static var GALLOPS := Stride.new(0.09, 0.15, 0.2, 0.9, 0.06, 0.8, 0.13, 0.012, 0.8, 0.16)
static var SCURRIES := Stride.new(0.06, 0.1, 0.1, 0.5, 0.035, 0.4, 0.012, 0.01, 1.6)
static var PRANCES := Stride.new(0.1, 0.16, 0.1, 0.55, 0.075, 0.6, 0.07, 0.03, 0.9)
static var PROWLS := Stride.new(0.12, 0.16, 0.1, 0.6, 0.035, 0.45, 0.01, 0.015)


## Ways to walk and to run, by what `Poses.ways_of` calls them: for anyone, and in bad weather. Some animals have ways of their own, and leave
## out what doesn't suit them, see `KINDS`.
static var SETS: Dictionary[StringName, Array] = {
	&"walk": [
		stroll, _bounces, _balances, _swaggers, skip, _marches, _waddles, _wanders, _tiptoes, _shuffles, _struts, _swings_along, _looks_about,
	],
	&"run": [run, skip, _trails, bound, _flies_curves, _sprints, _gallops, _cheers_along],
	&"walk rain": [_huddled, _covered, stroll, _hurried, _bounces],
	&"run rain": [_run_covered, run, _trails, _ducked],
	&"walk storm": [_braced, _covered, _huddled, _shielded, _hurried],
	&"run storm": [_run_braced, _run_covered, _ducked, _trails],
	&"walk blizzard": [_braced, _shielded, _huddled, _held_on],
	&"run blizzard": [_run_braced, _shielded, _ducked],
	&"walk hopper": [_hops, stroll, skip, _bounces, bound, _looks_about, _swings_along],
	&"run hopper": [bound, run, skip, _hops, _cheers_along, _trails],
	&"walk prowler": [_prowls, stroll, _swaggers, _balances, _tiptoes, _wanders, skip, _struts, _looks_about, _bounces],
	&"run prowler": [run, _sprints, _trails, bound, _gallops, skip, _flies_curves],
	&"walk heavy": [_lumbers, stroll, _waddles, _shuffles, _wanders, _marches, _swings_along, _bounces],
	&"run heavy": [_gallops, run, _flies_curves, _cheers_along, _trails, skip],
	&"walk waddler": [_waddles, stroll, _bounces, _swings_along, _looks_about, _wanders, _shuffles, skip],
	&"run waddler": [run, _cheers_along, skip, _flies_curves, _gallops, bound],
	&"walk light": [_prances, stroll, skip, _bounces, _struts, _balances, _looks_about, _marches],
	&"run light": [_prances, _gallops, run, _sprints, skip, _cheers_along],
	&"walk quick": [_scurries, stroll, _tiptoes, _bounces, skip, _looks_about, _swings_along],
	&"run quick": [_scurries, run, _sprints, skip, bound, _cheers_along],
}
const KINDS: Dictionary[String, StringName] = {
	bunny = &"hopper", cat = &"prowler", fox = &"prowler", bear = &"heavy", otter = &"waddler", axolotl = &"waddler", raccoon = &"waddler",
	redPanda = &"waddler", deer = &"light", sheep = &"light", mouse = &"quick",
}
static var _names: Dictionary[StringName, Dictionary] = _named()

static func _named() -> Dictionary[StringName, Dictionary]:
	var found: Dictionary[StringName, Dictionary] = {}
	for gait: StringName in [&"walk", &"run"]:
		found[gait] = {}
		for species: String in KINDS: found[gait][species] = StringName("%s %s" % [gait, KINDS[species]])
	return found


## What the ways of an animal to walk or run are called.
static func of(gait: StringName, species: String) -> StringName: return _names[gait].get(species, gait)

# --- What they have in common

## Its hips over the foot that's on the ground, turning with its legs, and its shoulders against them, a moment later.
static func body(pose: Joints, stride: float, turns: float, sways: float, shifts: float) -> void:
	pose.twist = sin(stride) * turns
	pose.chest_twist = sin(stride - CHEST_LATE) * turns * -2.4
	pose.shift = cos(stride) * shifts
	pose.sway = cos(stride) * -sways
	pose.chest_sway = cos(stride - CHEST_LATE) * sways * 1.5
	# Each landing goes through its back
	pose.chest_lean += cos((stride - CHEST_LATE) * 2.0) * 0.03


## Arms that swing by `far` around `swing`, against the legs. Each folds further on its way ahead and falls open on its way back, a moment
## after its shoulder: from `fold` on by up to `more`.
static func arms(pose: Joints, stride: float, out: float, swing: float, far: float, fold: float, more: float) -> void:
	var goes := sin(stride)
	var late := sin(stride - ELBOW_LATE)
	pose.left_arm = out + goes * 0.05
	pose.right_arm = out - goes * 0.05
	pose.left_arm_swing = swing - goes * far
	pose.right_arm_swing = swing + goes * far
	pose.left_elbow = fold + more * (0.5 + 0.5 * late)
	pose.right_elbow = fold + more * (0.5 - 0.5 * late)
	# Ahead of the body more than beside it
	pose.left_elbow_way = -0.3
	pose.right_elbow_way = -0.3


## Looks where it goes, whatever its body does. After everything else about that.
static func head(pose: Joints, calm := HEAD_CALM) -> void:
	pose.nod -= (pose.lean + pose.chest_lean) * calm
	pose.head_turn -= (pose.twist + pose.chest_twist) * calm
	pose.tilt -= (pose.sway + pose.chest_sway) * calm


# --- Ways to walk

## At ease, which most others begin with.
static func stroll(pose: Joints, stride: float, effort: float) -> void:
	STROLLS.go(pose, stride, effort * FAST)
	body(pose, stride, 0.11, 0.035, 0.016)
	arms(pose, stride, 0.3, 0.06, 0.62, 0.12, 0.62)
	pose.lean = effort * 0.13
	head(pose)


# A spring in its step
static func _bounces(pose: Joints, stride: float, effort: float) -> void:
	var up := SPRINGS.go(pose, stride, effort * FAST)
	body(pose, stride, 0.13, 0.04, 0.016)
	arms(pose, stride, 0.55, -0.1, 0.75, 0.5, 0.8)
	pose.left_arm += up * 0.18
	pose.right_arm += up * 0.18
	pose.lean = effort * 0.1
	pose.chest_lean += 0.03 - up * 0.08
	head(pose)
	pose.tilt += sin(stride) * 0.08
	pose.tail_lift += 0.06 + up * 0.1


# Arms out, one foot ahead of the other as if there were only a rope
static func _balances(pose: Joints, stride: float, effort: float) -> void:
	BALANCES.go(pose, stride, effort * FAST)
	body(pose, stride, 0.1, 0.05, 0.03)
	var goes := sin(stride)
	var wobble := cos(stride - 0.4) * 0.22 + sin(stride * 0.31) * 0.12
	pose.left_leg_out = -0.17
	pose.right_leg_out = -0.17
	pose.left_arm = 1.3 + wobble
	pose.right_arm = 1.3 - wobble
	pose.left_arm_swing = 0.05 - goes * 0.12
	pose.right_arm_swing = 0.05 + goes * 0.12
	pose.left_elbow = 0.4 + 0.3 * cos(stride - 1.2)
	pose.right_elbow = 0.4 - 0.3 * cos(stride - 1.2)
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.chest_sway += wobble * 0.2
	pose.lean = effort * 0.06
	head(pose)
	pose.look_nod += 0.08


# Shoulders and hips along
static func _swaggers(pose: Joints, stride: float, effort: float) -> void:
	SWAGGERS.go(pose, stride, effort * FAST)
	body(pose, stride, 0.2, 0.09, 0.034)
	arms(pose, stride, 0.6, 0.06, 0.6, 0.55, 0.6)
	pose.left_leg_turn = 0.25
	pose.right_leg_turn = 0.25
	pose.lean = effort * 0.02
	pose.chest_lean -= 0.05
	head(pose, 0.7)
	pose.tail_wag += cos(stride) * 0.35


## Skipping: a hop on every step, one knee up and the other paw ahead.
static func skip(pose: Joints, stride: float, effort: float) -> void:
	var up := SKIPS.go(pose, stride, effort * FAST, 0.8 + effort * 0.35)
	var side := sin(stride / 2.0)
	arms(pose, stride / 2.0, 0.6, -0.1, 1.05, 0.45, 0.95)
	pose.left_arm += up * 0.3
	pose.right_arm += up * 0.3
	pose.lean = effort * 0.08
	pose.twist = side * 0.12
	pose.chest_twist = sin(stride / 2.0 - CHEST_LATE) * -0.3
	pose.shift = cos(stride / 2.0) * 0.016
	pose.chest_lean += 0.05 - up * 0.13
	head(pose, 0.75)
	pose.tilt += side * 0.1
	pose.tail_lift = 0.08 + up * 0.18
	pose.tail_wag = side * 0.4


# Marching, knees and chin up
static func _marches(pose: Joints, stride: float, effort: float) -> void:
	MARCHES.go(pose, stride, effort * FAST)
	body(pose, stride, 0.06, 0.02, 0.014)
	arms(pose, stride, 0.38, -0.2, 0.8, 0.55, 0.95)
	pose.chest_lean -= 0.07
	head(pose)
	pose.nod -= 0.06
	pose.tail_lift = 0.16


# From one side to the other, with its paws held away
static func _waddles(pose: Joints, stride: float, effort: float) -> void:
	WADDLES.go(pose, stride, effort * FAST)
	var side := cos(stride)
	var late := cos(stride - 0.7)
	pose.left_leg_turn = 0.4
	pose.right_leg_turn = 0.4
	pose.shift = side * 0.03
	pose.sway = side * -0.13
	pose.chest_sway = late * -0.05
	pose.twist = sin(stride) * 0.16
	pose.chest_twist = sin(stride - CHEST_LATE) * -0.12
	pose.left_arm = 0.85 - late * 0.18
	pose.right_arm = 0.85 + late * 0.18
	pose.left_arm_swing = 0.2 + sin(stride) * 0.12
	pose.right_arm_swing = 0.2 - sin(stride) * 0.12
	# Wrists up and flapping
	pose.left_elbow = 0.55 + cos(stride - 1.5) * 0.3
	pose.right_elbow = 0.55 - cos(stride - 1.5) * 0.3
	pose.left_elbow_way = 1.2
	pose.right_elbow_way = 1.2
	head(pose, 0.6)
	pose.tail_wag = side * 0.5


# In no hurry, paws behind its back
static func _wanders(pose: Joints, stride: float, effort: float) -> void:
	STROLLS.go(pose, stride, effort * FAST, 0.8)
	body(pose, stride, 0.1, 0.05, 0.02)
	Arms.both(pose, Arms.BEHIND)
	var goes := sin(stride - 0.4)
	pose.left_elbow += goes * 0.14
	pose.right_elbow -= goes * 0.14
	pose.left_arm_swing += sin(stride) * 0.09
	pose.right_arm_swing -= sin(stride) * 0.09
	pose.chest_lean += 0.05
	head(pose)
	pose.look_turn += sin(stride * 0.17) * 0.35
	pose.look_nod += sin(stride * 0.11) * 0.08
	pose.tail_wag = sin(stride * 0.5) * 0.3


# On its toes, so that nobody hears it, with its paws up
static func _tiptoes(pose: Joints, stride: float, effort: float) -> void:
	TIPTOES.go(pose, stride, effort * FAST)
	pose.rise += 0.006
	var quick := stride * TIPTOES.rate
	body(pose, quick, 0.06, 0.025, 0.01)
	var goes := sin(quick)
	var late := sin(quick - ELBOW_LATE)
	pose.left_arm = 0.62 + late * 0.06
	pose.right_arm = 0.62 - late * 0.06
	pose.left_arm_swing = -0.45 - goes * 0.2
	pose.right_arm_swing = -0.45 + goes * 0.2
	pose.left_elbow = 1.25 + late * 0.25
	pose.right_elbow = 1.25 - late * 0.25
	pose.left_elbow_way = 0.25
	pose.right_elbow_way = 0.25
	pose.lean = 0.07
	pose.chest_lean += 0.06
	head(pose)
	pose.look_turn += sin(stride * 0.23) * 0.25
	pose.tail_lift = 0.2


# Hardly awake: feet that stay close to the ground, and arms that only hang there
static func _shuffles(pose: Joints, stride: float, effort: float) -> void:
	SHUFFLES.go(pose, stride, effort * FAST)
	body(pose, stride, 0.08, 0.06, 0.024)
	arms(pose, stride - 0.4, 0.22, -0.18, 0.24, 0.22, 0.34)
	pose.lean = effort * 0.1
	pose.chest_lean += 0.14 + sin(stride * 0.5) * 0.03
	head(pose, 0.55)
	pose.nod += 0.05
	pose.tilt += sin(stride * 0.5 - 0.6) * 0.09
	pose.tail_lift = -0.18


# Chest out and chin up, elbows wide
static func _struts(pose: Joints, stride: float, effort: float) -> void:
	SWAGGERS.go(pose, stride, effort * FAST, 1.2)
	body(pose, stride, 0.14, 0.04, 0.02)
	Arms.both(pose, Arms.HIP)
	var goes := sin(stride)
	var late := sin(stride - ELBOW_LATE)
	pose.left_arm_swing -= goes * 0.12
	pose.right_arm_swing += goes * 0.12
	pose.left_elbow += late * 0.12
	pose.right_elbow -= late * 0.12
	pose.lean = -0.03
	pose.chest_lean -= 0.12
	head(pose)
	pose.nod -= 0.1
	pose.tail_lift = 0.2
	pose.tail_wag = goes * 0.3


# Both arms to one side and then to the other, like on a day off
static func _swings_along(pose: Joints, stride: float, effort: float) -> void:
	SPRINGS.go(pose, stride, effort * FAST, 0.8)
	body(pose, stride, 0.1, 0.05, 0.02)
	var goes := sin(stride)
	var late := sin(stride - ELBOW_LATE)
	pose.left_arm = 0.55 + goes * 0.4
	pose.right_arm = 0.55 - goes * 0.4
	pose.left_arm_swing = -0.25 - goes * 0.12
	pose.right_arm_swing = -0.25 + goes * 0.12
	pose.left_elbow = 0.55 - late * 0.4
	pose.right_elbow = 0.55 + late * 0.4
	pose.left_elbow_way = -0.9
	pose.right_elbow_way = -0.9
	pose.chest_twist = late * 0.24
	pose.lean = effort * 0.08
	head(pose)
	pose.tilt += goes * 0.08
	pose.tail_wag = late * 0.45


# Curious about what's left and right of it, with a paw that's ready
static func _looks_about(pose: Joints, stride: float, effort: float) -> void:
	stroll(pose, stride, effort)
	var looks := sin(stride * 0.21) + sin(stride * 0.13 + 1.0) * 0.5
	pose.look_turn += looks * 0.5
	pose.chest_twist += looks * 0.12
	pose.look_tilt += sin(stride * 0.13) * 0.1
	pose.left_arm_swing = lerpf(pose.left_arm_swing, -0.4, 0.6)
	pose.left_elbow += 0.6
	pose.tail_tip = looks * 0.3


# --- Ways to run

## Elbows at its sides, and going well.
static func run(pose: Joints, stride: float, effort: float) -> void:
	RUNS.go(pose, stride, effort * FAST)
	body(pose, stride, 0.13, 0.03, 0.01)
	arms(pose, stride, 0.5, 0.04, 0.72, 0.85, 0.6)
	pose.lean = effort * 0.2
	head(pose)


# As fast as it can, nearly lying in the air
static func _sprints(pose: Joints, stride: float, effort: float) -> void:
	SPRINTS.go(pose, stride, effort * FAST)
	body(pose, stride, 0.17, 0.03, 0.01)
	arms(pose, stride, 0.42, 0.0, 0.78, 1.0, 0.5)
	pose.lean = effort * 0.3
	pose.chest_lean += 0.1
	head(pose, 0.9)
	pose.tail_flat = 0.8


# Paws trailing behind, head first
static func _trails(pose: Joints, stride: float, effort: float) -> void:
	RUNS.go(pose, stride, effort * FAST, 0.7)
	body(pose, stride, 0.07, 0.02, 0.008)
	var flutters := sin(stride * 2.0)
	var late := sin(stride * 2.0 - 1.1)
	pose.lean = effort * 0.3
	pose.chest_lean += 0.12
	pose.left_arm = 0.55 + flutters * 0.07
	pose.right_arm = 0.55 - flutters * 0.07
	pose.left_arm_swing = 1.05
	pose.right_arm_swing = 1.05
	pose.left_elbow = 0.35 + late * 0.22
	pose.right_elbow = 0.35 - late * 0.22
	# Up from there, as the wind has them
	pose.left_elbow_way = PI - 0.4
	pose.right_elbow_way = PI - 0.4
	head(pose, 0.75)
	pose.tail_lift = 0.05


## Bounding like a bunny, both feet at once: it slows down where it lands, pushes off and shoots ahead.
static func bound(pose: Joints, stride: float, effort: float) -> void: _hops_with(BOUNDS, pose, stride, effort, effort)


# The same without a hurry, paws ready in front of its chest
static func _hops(pose: Joints, stride: float, effort: float) -> void:
	_hops_with(HOPS, pose, stride, effort, 1.0)
	var up := pose.hop / HOPS.hops
	pose.left_arm = 0.4 + up * 0.15
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -0.5 - up * 0.25
	pose.right_arm_swing = pose.left_arm_swing
	pose.left_elbow = 1.35 - cos(stride * HOPS.rate - 0.9) * 0.3
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = 0.1
	pose.right_elbow_way = 0.1


static func _hops_with(feet: Stride, pose: Joints, stride: float, effort: float, more: float) -> void:
	var up := feet.go(pose, stride, effort * FAST, more)
	# Ahead for the landing, and behind when it pushes off
	var round_ := stride * feet.rate
	var goes := sin(round_ - 0.3)
	var late := sin(round_ - 1.0)
	pose.left_arm = 0.7 + up * 0.25
	pose.right_arm = pose.left_arm
	pose.left_arm_swing = -0.2 + goes * 0.85
	pose.right_arm_swing = pose.left_arm_swing
	pose.left_elbow = 0.75 - late * 0.45
	pose.right_elbow = pose.left_elbow
	pose.left_elbow_way = 0.2
	pose.right_elbow_way = 0.2
	pose.lean = effort * (0.14 + goes * 0.09)
	pose.chest_lean = 0.08 + cos(round_ - 0.2) * 0.12
	head(pose, 0.9)
	pose.tail_lift = 0.1 + up * 0.2


# Arms out, a plane that flies its curves
static func _flies_curves(pose: Joints, stride: float, effort: float) -> void:
	RUNS.go(pose, stride, effort * FAST, 0.85)
	body(pose, stride, 0.08, 0.02, 0.008)
	var curve := sin(stride / 5.0)
	var flutters := sin(stride - ELBOW_LATE) * 0.1
	pose.left_arm = 1.42 + curve * 0.35 + sin(stride) * 0.06
	pose.right_arm = 1.42 - curve * 0.35 - sin(stride) * 0.06
	pose.left_arm_swing = 0.12
	pose.right_arm_swing = 0.12
	pose.left_elbow = 0.32 - cos(stride / 5.0 - 0.9) * 0.2 + flutters
	pose.right_elbow = 0.32 + cos(stride / 5.0 - 0.9) * 0.2 - flutters
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.lean = effort * 0.18
	pose.sway += curve * 0.08
	pose.chest_sway += curve * 0.16
	pose.chest_twist += curve * 0.1
	head(pose, 0.7)


# Da-dum, da-dum: always the same foot first
static func _gallops(pose: Joints, stride: float, effort: float) -> void:
	var up := GALLOPS.go(pose, stride, effort * FAST)
	var round_ := stride * GALLOPS.rate
	var goes := sin(round_)
	var late := sin(round_ - ELBOW_LATE)
	pose.twist = -0.22
	pose.chest_twist = 0.1 - late * 0.1
	pose.left_arm = 0.7 + up * 0.2
	pose.right_arm = 0.62 + up * 0.2
	pose.left_arm_swing = -0.35 + goes * 0.55
	pose.right_arm_swing = 0.1 + sin(round_ - 0.5) * 0.5
	pose.left_elbow = 0.95 - late * 0.35
	pose.right_elbow = 0.85 - sin(round_ - 1.3) * 0.4
	pose.lean = effort * 0.16 + goes * 0.05
	pose.chest_lean = 0.05 + cos(round_ - 0.4) * 0.09
	head(pose, 0.9)
	pose.tail_lift = 0.1 + up * 0.18


# Both paws up in the air with joy
static func _cheers_along(pose: Joints, stride: float, effort: float) -> void:
	var up := RUNS.go(pose, stride, effort * FAST, 1.25)
	body(pose, stride, 0.1, 0.04, 0.014)
	var waves := sin(stride)
	var late := sin(stride - 0.9)
	pose.left_arm = 1.62 + waves * 0.2
	pose.right_arm = 1.62 - waves * 0.2
	pose.left_arm_swing = 0.15
	pose.right_arm_swing = 0.15
	pose.left_elbow = 0.6 + late * 0.38
	pose.right_elbow = 0.6 - late * 0.38
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.lean = effort * 0.12
	pose.chest_lean -= 0.04 + up * 0.04
	head(pose)
	pose.tail_lift = 0.15


# --- What only some animals do

# Low and quiet, one foot right ahead of the other: cats and foxes
static func _prowls(pose: Joints, stride: float, effort: float) -> void:
	PROWLS.go(pose, stride, effort * FAST)
	body(pose, stride, 0.17, 0.05, 0.026)
	pose.rise -= 0.008
	pose.left_leg_out = -0.17
	pose.right_leg_out = -0.17
	arms(pose, stride, 0.34, -0.38, 0.5, 0.6, 0.55)
	pose.lean = 0.1
	pose.chest_lean += 0.12
	head(pose, 0.95)
	pose.tail_flat = 0.6
	pose.tail_swing = sin(stride * 0.5) * 0.3
	pose.tail_tip = sin(stride * 0.5 - 1.0) * 0.4


# Heavy shoulders that roll from side to side: bears
static func _lumbers(pose: Joints, stride: float, effort: float) -> void:
	WADDLES.go(pose, stride, effort * FAST, 1.2)
	body(pose, stride, 0.12, 0.1, 0.036)
	arms(pose, stride - 0.35, 0.75, -0.12, 0.5, 0.35, 0.5)
	pose.left_leg_turn = 0.3
	pose.right_leg_turn = 0.3
	pose.lean = 0.05
	pose.chest_lean += 0.08
	pose.chest_twist *= 1.35
	head(pose, 0.65)


# Light on its feet, knees up and toes first: deer
static func _prances(pose: Joints, stride: float, effort: float) -> void:
	var up := PRANCES.go(pose, stride, effort * FAST)
	var round_ := stride * PRANCES.rate
	body(pose, round_, 0.07, 0.02, 0.01)
	arms(pose, round_, 0.42, -0.35, 0.45, 0.95, 0.6)
	pose.chest_lean -= 0.06 + up * 0.03
	head(pose)
	pose.nod -= 0.05
	pose.tail_lift = 0.2 + up * 0.1


# Many small quick steps, paws at its chest: mice
static func _scurries(pose: Joints, stride: float, effort: float) -> void:
	SCURRIES.go(pose, stride, effort * FAST)
	var quick := stride * SCURRIES.rate
	body(pose, quick, 0.07, 0.02, 0.007)
	var goes := sin(quick)
	var late := sin(quick - ELBOW_LATE)
	pose.left_arm = 0.4
	pose.right_arm = 0.4
	pose.left_arm_swing = -0.6 - goes * 0.16
	pose.right_arm_swing = -0.6 + goes * 0.16
	pose.left_elbow = 1.35 + late * 0.22
	pose.right_elbow = 1.35 - late * 0.22
	pose.left_elbow_way = -0.1
	pose.right_elbow_way = -0.1
	pose.lean = 0.12
	pose.chest_lean += 0.08
	head(pose, 0.9)
	pose.tail_flat = 0.5


# --- In bad weather

# Shoulders up, and arms around itself
static func _huddled(pose: Joints, stride: float, effort: float) -> void:
	SHUFFLES.go(pose, stride, effort * FAST, 1.5)
	body(pose, stride, 0.08, 0.03, 0.014)
	Arms.fold(pose)
	# Rubbing them to get warm
	pose.left_elbow += sin(stride) * 0.12
	pose.right_elbow -= sin(stride - 0.5) * 0.12
	pose.lean = effort * 0.1
	pose.chest_lean += 0.14
	head(pose, 0.7)
	pose.squash = -0.035
	pose.tail_lift = -0.12


# One paw for a roof
static func _covered(pose: Joints, stride: float, effort: float) -> void:
	stroll(pose, stride, effort)
	pose.right_head = 1.0
	pose.paw_height = Fidgets.HAT
	pose.chest_lean += 0.1
	pose.nod += 0.02
	pose.squash = -0.03
	pose.tail_lift = -0.1


# Small quick steps, with its arms close: nearly there
static func _hurried(pose: Joints, stride: float, effort: float) -> void:
	SCURRIES.go(pose, stride, effort * FAST, 1.2)
	var quick := stride * SCURRIES.rate
	body(pose, quick, 0.07, 0.02, 0.008)
	arms(pose, quick, 0.2, -0.4, 0.4, 0.9, 0.5)
	pose.lean = effort * 0.2 + 0.1
	head(pose, 0.7)
	pose.squash = -0.04
	pose.tail_lift = -0.15


# Out of here, with both of them up there
static func _run_covered(pose: Joints, stride: float, effort: float) -> void:
	run(pose, stride, effort)
	pose.left_head = 1.0
	pose.right_head = 1.0
	pose.paw_height = Fidgets.HAT
	pose.lean = effort * 0.24
	pose.chest_lean += 0.1


# Head first, and arms behind it
static func _ducked(pose: Joints, stride: float, effort: float) -> void:
	_trails(pose, stride, effort)
	pose.lean = effort * 0.3
	pose.chest_lean += 0.08
	pose.nod = -0.16
	pose.left_arm_swing = 0.75 - sin(stride) * 0.15
	pose.right_arm_swing = 0.75 + sin(stride) * 0.15
	pose.tail_flat = 0.6


# Leaning into the wind, one heavy step after the other
static func _braced(pose: Joints, stride: float, effort: float) -> void:
	SHUFFLES.go(pose, stride, effort * FAST, 1.6)
	body(pose, stride, 0.1, 0.06, 0.02)
	arms(pose, stride, 0.4, -0.55, 0.28, 0.75, 0.45)
	pose.lean = 0.2 + effort * 0.1 + sin(stride * 0.37) * 0.04
	pose.chest_lean += 0.12
	pose.nod = -0.1
	pose.head_turn -= (pose.twist + pose.chest_twist) * HEAD_CALM
	pose.squash = -0.05
	pose.tail_flat = 0.7
	pose.tail_lift = -0.05


# The same, with an arm to see where it's going
static func _shielded(pose: Joints, stride: float, effort: float) -> void:
	_braced(pose, stride, effort)
	pose.right_head = 1.0
	pose.paw_height = Fidgets.BROW
	pose.look_turn += 0.12
	pose.left_arm = 0.7
	pose.left_arm_swing = 0.2 - sin(stride) * 0.35


# Whatever is on its head stays there
static func _held_on(pose: Joints, stride: float, effort: float) -> void:
	_braced(pose, stride, effort)
	pose.right_head = 1.0
	pose.paw_height = Fidgets.HAT
	pose.nod = 0.04
	pose.left_arm = 0.6
	pose.left_arm_swing = -0.2 - sin(stride) * 0.35


static func _run_braced(pose: Joints, stride: float, effort: float) -> void:
	run(pose, stride, effort)
	pose.lean = effort * 0.36
	pose.chest_lean += 0.12
	pose.nod = -0.24
	pose.left_arm = 0.35
	pose.right_arm = 0.35
	pose.tail_flat = 0.8
