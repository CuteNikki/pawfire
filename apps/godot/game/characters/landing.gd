class_name Landing
extends RefCounted
## How someone catches a fall: feet first, then knees give, the body goes down with its back upright, and comes up again a little too far, with a
## step or two until its feet are home. Only now and then the back folds over the knees as well and all of it stays down there for a moment.
## All of it goes by how fast it came down, from hardly anything for a step off a log to paws on the ground after a fall from a roof.

## How fast someone comes down who hardly notices it, and who can't go down any further, in m/s, and from where on it takes paws, too.
## A jump on level ground ends at 6.8.
const SOFT := 1.5
const DEEPEST := 7.8
const HARD := Vector2(8.8, 10.8)
const NEEDS_PAWS := 0.12
## How far the hips, the back and the head lean then, and an arm that holds some of it, in radians.
const ON_PAWS := Vector3(0.83, 0.2, -0.74)
const PAW_AHEAD := -0.88
## And how much further it leans down a slope, and less up one, at most, in radians.
const CLIMBS := Vector2(0.15, 0.6)
## From how deep on it's all that someone does. Less than that only adds a little to it.
const COUNTS_FROM := 0.25
const UNNOTICED := 0.01
## How long it takes to go down, how long it stays there, and how long to come up again, in seconds: for a small one, and how much more for one
## that takes all of it, and for a hard one.
const DOWN := 0.07
## How soon a foot is where it comes down, in seconds.
const TOUCHES := 0.025
const STAYS := Vector3(0.02, 0.11, 0.18)
const RISES := Vector3(0.22, 0.2, 0.14)
## The same for knees that only give, which nobody stays down for: in one go down and up again.
const GIVES_DOWN := 0.11
const GIVES_STAYS := Vector3(0.0, 0.03, 0.18)
const GIVES_RISES := Vector3(0.2, 0.12, 0.14)
## How much of the fold is left for those, and of how far out feet are.
const UPRIGHT := 0.2
const FEET_CLOSER := 0.6
## The same for someone who goes on walking, who is up again after two steps.
const WALKS_STAYS := 0.08
const WALKS_RISES := 0.4
## And how far down that is, against someone who stands.
const WALKS_DEEP := 0.72
## How much later the back goes down, and the head, and how much later each is up again, in seconds.
const BACK_LATE := 0.025
const HEAD_LATE := 0.055
const HEAD_LAST := 0.09
## How long arms take until they are down behind it, and out again.
const ARMS_BACK := 0.13
const ARMS_OUT := 0.32
## When feet step home, as shares of the time that it takes to get up, and how high they're lifted for that, in metres.
const FIRST_FOOT := Vector2(0.35, 0.8)
const OTHER_FOOT := Vector2(0.7, 1.15)
const STEPS_UP := 0.03
const STEPS_KNEE := 0.35
## How much later the second foot lands of those who come down on one, in seconds.
const ONE_BY_ONE := 0.07
## How soon it changes between standing and walking on, in seconds.
const TURNS_INTO := 0.15
## From how deep on eyes are squeezed shut, and until when.
const SQUEEZES_FROM := 0.35
const SQUEEZES := 0.24
## When it shakes its head after a hard one, in seconds after it's on its way up.
const SHAKES := 0.55

## Those for landings that knees take, which are most of them, those with a back that folds, which are one of so many, and those that need paws.
## The first few of each do without: for someone who has something in them.
static var KNEES: Array[Callable] = [_on_both, _one_by_one, _arms_out, _bounces]
static var BENT: Array[Callable] = [_on_both, _one_by_one, _paws_out, _stumbles, _proud]
const RARELY := 8
static var HARD_WAYS: Array[Callable] = [_on_all_fours, _like_a_hero, _leg_out]
const WITHOUT_PAWS := 2

## Seconds since then, or `INF` if there's nothing left of it.
var ago := INF
## How deep it goes, and how much of it is taken by paws, both from 0 to 1.
var deep := 0.0
var hard := 0.0

var _way: Callable
# How much of the fold there is, and how long it goes down
var _folds := 1.0
var _down := DOWN
var _is_other_side := false
var _walks := 0.0
# How much higher the ground gets with each metre ahead
var _climbs := 0.0
var _stays := 0.0
var _rises := 0.0
# Shares of what's down right now
var _hips := 0.0
var _back := 0.0
var _head := 0.0
var _arms := 0.0
var _legs := Joints.new()
var _spot := Joints.new()


## Comes down at so many m/s. `seed_` decides how, and `has_paws` is whether they're free.
func begin(speed: float, seed_: int, walks: bool, has_paws: bool) -> void:
	deep = smoothstep(SOFT, DEEPEST, speed)
	ago = 0.0 if deep > UNNOTICED else INF
	hard = smoothstep(HARD.x, HARD.y, speed) if has_paws else 0.0
	var ways := HARD_WAYS if hard > NEEDS_PAWS else (BENT if (seed_ >> 16) % RARELY == 0 else KNEES)
	take(ways[seed_ % (ways.size() if has_paws or hard else WITHOUT_PAWS)], ways != KNEES)
	_is_other_side = (seed_ >> 8) % 2 == 1
	_walks = float(walks)


## Does it in one of the ways, with a back that folds over the knees or one that stays up.
func take(way: Callable, folds: bool) -> void:
	_way = way
	_folds = 1.0 if folds else UPRIGHT
	_down = DOWN if folds else GIVES_DOWN
	var stays := STAYS if folds else GIVES_STAYS
	var rises := RISES if folds else GIVES_RISES
	_stays = _down + stays.x + stays.y * deep + stays.z * hard
	_rises = rises.x + rises.y * deep + rises.z * hard


func stop() -> void: ago = INF


func is_on() -> bool: return ago < INF


# How far down something is that goes down so much later, and comes up so much later
func _share(late: float, last: float) -> float:
	var down := clampf((ago - late) / _down, 0.0, 1.0)
	down = 1.0 - (1.0 - down) * (1.0 - down)
	var stands := 1.0 - Poses.smooth(_stays, _stays + _rises, ago - last)
	# Two heavy steps: up a little after the first one, and down into the second
	var stays := _down + WALKS_STAYS * _folds
	var walks := (1.0 - Poses.smooth(stays, stays + WALKS_RISES, ago - last)) * WALKS_DEEP
	return down * lerpf(stands, walks, _walks) * minf(1.0, deep / COUNTS_FROM)


## Changes the pose. `much` is how much of it there is, and less where water takes some of it. `ground` is which way is up from there.
func play(pose: Joints, seconds: float, walks: bool, much: float, ground: Vector3) -> void:
	ago += seconds
	_climbs = -ground.z / ground.y
	_walks = move_toward(_walks, float(walks), seconds / TURNS_INTO)
	if ago > _stays + _rises * OTHER_FOOT.y + HEAD_LAST:
		stop()
		return
	_hips = _share(0.0, 0.0) * much
	_back = _share(BACK_LATE, 0.0) * much
	_head = _share(HEAD_LATE, HEAD_LAST) * much
	_arms = smoothstep(0.0, _down, ago) * (1.0 - Poses.smooth(_stays + _rises * 0.35, _stays + _rises * 1.1, ago)) * minf(1.0, deep * 1.6) * much
	if _is_other_side: pose.mirror()
	_legs.copy_legs(pose)
	Low.body(pose, deep, _hips, _back, _head, _folds)
	# Up a little too far, and its head last
	var over := Poses.during(_stays + _rises * 0.6, _stays + _rises * 1.25, ago) * deep * much * (1.0 - _walks)
	pose.rise += over * 0.012
	pose.chest_lean -= over * lerpf(0.04, 0.12, _folds)
	pose.nod -= over * 0.05
	_swing_arms(pose)
	var foot := Low.foot(deep) * (1.0 if _folds == 1.0 else FEET_CLOSER)
	_stand(pose, foot, foot)
	if _walks < 1.0 or hard: _way.call(self, pose)
	pose.tail_lift += (_hips * 0.5 - _head * 0.35) * deep * lerpf(0.6, 1.0, _folds)
	if _is_other_side: pose.mirror()


## What it looks like for a moment: eyes and mouth, or nothing.
func face() -> Array[StringName]:
	if not is_on() or deep < SQUEEZES_FROM: return []
	if ago < SQUEEZES + _stays * hard: return [&"squeezed", &"ouch" if hard > NEEDS_PAWS else &"smile"]
	return []


# Down past the body and behind it, and then out to the sides for balance
func _swing_arms(pose: Joints) -> void:
	var back := smoothstep(0.0, ARMS_BACK, ago) * (1.0 - smoothstep(ARMS_BACK, ARMS_OUT, ago - _stays * 0.5))
	var out := smoothstep(ARMS_BACK, ARMS_OUT, ago - _stays * 0.5)
	var arm := 0.55 + out * 0.55
	var swing := back * 0.95 - out * 0.3
	var elbow := 0.25 + back * 0.25 + out * 0.35
	# With an upright back they only swing back a little, and then ahead for balance
	if _folds < 1.0:
		arm = 0.42 + out * 0.2
		swing = back * 0.5 - out * 0.4
		elbow = 0.35 + out * 0.45
	arms(pose, _arms, arm, swing, elbow, out * 0.9 * _folds)


static func arms(pose: Joints, share: float, arm: float, swing: float, elbow: float, way: float) -> void:
	left_arm(pose, share, arm, swing, elbow, way)
	right_arm(pose, share, arm, swing, elbow, way)


## Palms down, or towards whatever a paw is put on.
static func palms(pose: Joints, share: float) -> void:
	pose.left_palm = lerpf(pose.left_palm, 1.0, share)
	pose.right_palm = lerpf(pose.right_palm, 1.0, share)


static func left_arm(pose: Joints, share: float, arm: float, swing: float, elbow: float, way: float) -> void:
	pose.left_arm = lerpf(pose.left_arm, arm, share)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, swing, share)
	pose.left_elbow = lerpf(pose.left_elbow, elbow, share)
	pose.left_elbow_way = lerpf(pose.left_elbow_way, way, share)


static func right_arm(pose: Joints, share: float, arm: float, swing: float, elbow: float, way: float) -> void:
	pose.right_arm = lerpf(pose.right_arm, arm, share)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, swing, share)
	pose.right_elbow = lerpf(pose.right_elbow, elbow, share)
	pose.right_elbow_way = lerpf(pose.right_elbow_way, way, share)


# Feet stay where they came down, and step home on the way up, one after the other. `late` is how much later the right one lands.
func _stand(pose: Joints, left: Vector4, right: Vector4, late := 0.0) -> void:
	var stands := 1.0 - _walks
	if stands <= 0.0: return
	Footwork.put(pose, true, left)
	Footwork.put(pose, false, right)
	_spot.copy_legs(pose)
	for is_left: bool in [true, false]:
		var when := FIRST_FOOT if is_left else OTHER_FOOT
		var home := Poses.smooth(_stays + _rises * when.x, _stays + _rises * when.y, ago)
		var lands := smoothstep(0.0, TOUCHES, ago - (0.0 if is_left else late))
		pose.leg_between(is_left, _legs, _spot, lands * (1.0 - home) * stands)
		var up := sin(home * PI) * minf(1.0, deep * 1.5) * stands + (1.0 - lands) * (0.0 if is_left else late / ONE_BY_ONE)
		if is_left:
			pose.left_lift += up * STEPS_UP
			pose.left_knee += up * STEPS_KNEE
		else:
			pose.right_lift += up * STEPS_UP
			pose.right_knee += up * STEPS_KNEE


# --- What legs can take. The left one is the one that does more

static func _on_both(_of: Landing, _pose: Joints) -> void: pass


# Arms out to both sides, which come down last
static func _arms_out(of: Landing, pose: Joints) -> void:
	var up := of._arms * smoothstep(0.0, ARMS_OUT * 0.6, of.ago)
	arms(pose, up, 1.15, 0.05, 0.35, Poses.ELBOW_UP)


# Knees give once more on the way up, only a little
static func _bounces(of: Landing, pose: Joints) -> void:
	var again := Poses.during(of._stays + of._rises * 0.55, of._stays + of._rises * 1.2 + HEAD_LAST, of.ago) * of.deep * (1.0 - of._walks)
	pose.rise -= again * 0.032
	pose.nod += again * 0.05
	arms(pose, of._arms * 0.7, 0.5, -0.35, 0.95, 0.1)


# Onto one foot ahead, and then the other one behind it
static func _one_by_one(of: Landing, pose: Joints) -> void:
	var deep_ := of.deep
	of._stand(pose, Vector4(0.03, 0.085, 0.3, 0.0) * deep_, Vector4(0.05, -0.05, 0.5, -0.45) * deep_, ONE_BY_ONE)
	pose.twist = lerpf(pose.twist, -0.22 * deep_, of._hips)
	pose.chest_twist = lerpf(pose.chest_twist, 0.3 * deep_, of._back)
	pose.sway = lerpf(pose.sway, -0.06 * deep_, of._hips)
	left_arm(pose, of._arms * 0.6, 0.7, 0.8, 0.5, 0.3)
	right_arm(pose, of._arms * 0.6, 0.8, -0.8, 0.7, 0.3)


# Knees wide, and both paws ahead of it to keep its balance
static func _paws_out(of: Landing, pose: Joints) -> void:
	var share := of._arms * smoothstep(0.0, ARMS_BACK, of.ago)
	arms(pose, share, 0.45, -1.25, 0.25, 0.4)
	pose.lean = lerpf(pose.lean, Low.LEANS * 0.6 * of.deep, of._hips)
	pose.surge = lerpf(pose.surge, -0.025 * of.deep, of._hips)


# Too far ahead, with arms that go around until it has caught itself
static func _stumbles(of: Landing, pose: Joints) -> void:
	var much := Poses.during(0.02, of._stays + of._rises * 1.1, of.ago) * of.deep * (1.0 - of._walks)
	var around := (of.ago - ARMS_BACK) * 15.0
	of._stand(pose, Vector4(0.03, 0.1, 0.2, 0.0) * of.deep, Vector4(0.04, -0.06, 0.3, -0.7) * of.deep, ONE_BY_ONE)
	pose.surge += much * 0.045
	pose.lean += much * 0.2
	pose.nod -= much * 0.16
	pose.left_arm = lerpf(pose.left_arm, 1.2, of._arms)
	pose.right_arm = lerpf(pose.right_arm, 1.2, of._arms)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, sin(around) * 0.8, of._arms)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, sin(around + 2.4) * 0.8, of._arms)


# And up with its chest out and arms in the air, as if there had been points for it
static func _proud(of: Landing, pose: Joints) -> void:
	var up := Poses.held(of._stays + of._rises * 0.3, of._stays + of._rises * 1.15 + HEAD_LAST, of.ago, of._rises * 0.4) * minf(1.0, of.deep * 1.5) * (1.0 - of._walks)
	arms(pose, up, 1.85, 0.1, 0.4, Poses.ELBOW_UP)
	pose.chest_lean -= up * 0.16
	pose.nod -= up * 0.12


# --- What needs paws

# How long it stays on its paws, and a shake of its head once it's up
func _paws_down(pose: Joints) -> float:
	var up := ago - _stays - _rises * 0.5
	var shakes := Poses.held(0.0, SHAKES, up, 0.15) * hard * (1.0 - _walks)
	pose.head_turn += sin(up * 26.0) * 0.3 * shakes
	return smoothstep(0.0, ARMS_BACK, ago) * (1.0 - Poses.smooth(_stays - 0.03, _stays + _rises * 0.4, ago)) * hard


static func _on_all_fours(of: Landing, pose: Joints) -> void:
	var down := of._paws_down(pose)
	of._bend_over(pose, down)
	arms(pose, down, 0.35, PAW_AHEAD, 0.0, 0.0)
	palms(pose, down)


# One paw on the ground and the other one behind it, as a hero would
static func _like_a_hero(of: Landing, pose: Joints) -> void:
	var down := of._paws_down(pose)
	of._stand(pose, Vector4(0.06, 0.08, 0.5, 0.0) * of.deep, Vector4(0.03, -0.085, 0.2, -0.8) * of.deep)
	of._bend_over(pose, down)
	pose.chest_sway += down * 0.1
	left_arm(pose, down, 1.3, 0.9, 0.2, 0.0)
	right_arm(pose, down, 0.15, PAW_AHEAD, 0.0, 0.0)
	pose.right_palm = lerpf(pose.right_palm, 1.0, down)


# Both paws ahead and one leg far out
static func _leg_out(of: Landing, pose: Joints) -> void:
	var down := of._paws_down(pose)
	of._stand(pose, Vector4(0.1, 0.0, 0.7, 0.0) * of.deep, Vector4(0.03, 0.03, 0.3, 0.0) * of.deep)
	of._bend_over(pose, down)
	pose.shift -= down * 0.05
	pose.sway -= down * 0.1
	arms(pose, down, 0.35, PAW_AHEAD, 0.0, 0.0)
	palms(pose, down)


# So far that paws get to the ground, with the head held up above it
func _bend_over(pose: Joints, down: float) -> void:
	pose.lean = lerpf(pose.lean, ON_PAWS.x - clampf(_climbs, -CLIMBS.x, CLIMBS.y), down)
	pose.chest_lean = lerpf(pose.chest_lean, ON_PAWS.y, down)
	pose.nod = lerpf(pose.nod, ON_PAWS.z, down)
