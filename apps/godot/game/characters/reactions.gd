class_name Reactions
extends RefCounted
## What someone does when something around them has their attention, on top of looking there. See `Happenings` for what that is.

## How long it takes to begin and to end, in seconds.
const EASES := 0.35
const LEAST := 0.01
## How far a heel comes up for someone who bobs along with a dance, in radians, and how far down its knees let it, in metres.
const BOBS_HEEL := 0.45
const BOBS_DOWN := 0.018
## How far to the side, down and up an arm points, in radians, and how far aside it stays at least, for what's ahead and what's high up.
const POINTS_ASIDE := 1.4
const POINTS_DOWN := 0.5
const POINTS_UP := 1.1
const PAST_CHEST := 0.45
const PAST_HEAD := 1.1

## Whether nobody trembles or starts, as the player asked for less motion.
static var is_calm := false
## How much of a hop, a shake or a turn is left then.
const CALM := 0.2


static func liveliness() -> float: return CALM if is_calm else 1.0


## Changes the pose of someone who stands or sits. `way` is where it is, in radians to their left and up, `time` for how long they
## have been at it, and `lasts` for how long they will be, both in seconds. `beat` is how far the phrase of everybody who dances is, as in
## `Choreography`, or below 0 without one.
static func play(manner: StringName, pose: Joints, time: float, lasts: float, way: Vector2, is_standing: bool, has_free_paws: bool, beat := -1.0) -> void:
	var much := Poses.held(0.0, lasts, time, EASES)
	if much < LEAST: return
	match manner:
		&"leans": _lean(pose, much, is_standing)
		&"points": _point(pose, time, much, way, has_free_paws)
		&"waves": _wave(pose, time, much, way.x, has_free_paws)
		&"hides": _hide(pose, time, lasts, has_free_paws)
		&"backs off": _back_off(pose, time, lasts, is_standing, has_free_paws)
		&"ducks": _duck(pose, time, much, is_standing, has_free_paws)
		&"feels": _feel(pose, time, much, has_free_paws)
		&"hops": _hop(pose, time, much, is_standing, has_free_paws)
		&"sniffs": _sniff(pose, time, much, has_free_paws)
		&"dips": _dip(pose, time, much, is_standing)
		&"braces": _brace(pose, time, much, way.x, is_standing, has_free_paws)
		&"bobs": _bob(pose, beat if beat >= 0.0 else time, much, is_standing, has_free_paws)


# Towards it, up on its toes
static func _lean(pose: Joints, much: float, is_standing: bool) -> void:
	pose.chest_lean += much * 0.1
	pose.nod -= much * 0.08
	if not is_standing: return
	pose.lean += much * 0.07
	pose.hop += much * 0.02


## The arm on that side goes there, with a paw that says it twice.
static func _point(pose: Joints, time: float, much: float, way: Vector2, has_free_paws: bool) -> void:
	if not has_free_paws: return
	var up := much * Poses.smooth(0.15, 0.5, time)
	var jabs := Poses.during(0.6, 0.95, time) + Poses.during(1.0, 1.35, time)
	# Seen from the chest, which may be turned and lean already
	var side := 1.0 if way.x > 0.0 else -1.0
	var ahead := clampf((way.x - pose.twist - pose.chest_twist) * side, 0.0, POINTS_ASIDE)
	var high := clampf(way.y + pose.lean + pose.chest_lean, -POINTS_DOWN, POINTS_UP) - jabs * 0.18
	var to := Vector3(sin(ahead) * cos(high), sin(high), cos(ahead) * cos(high))
	# Past the head, which is wider than the shoulders
	to.x = maxf(to.x, lerpf(PAST_CHEST, PAST_HEAD, Poses.smooth(0.0, POINTS_UP, high)))
	to = to.normalized()
	_raise_arm(pose, way.x > 0.0, up, asin(to.x), atan2(-to.z, -to.y), 0.12 * (1.0 - jabs), Poses.ELBOW_UP)
	pose.raised_stretch = maxf(pose.raised_stretch, up * Poses.WAVES_HIGH)
	pose.hop += jabs * 0.012 * float(pose.rest == 0.0)


static func _wave(pose: Joints, time: float, much: float, way: float, has_free_paws: bool) -> void:
	if not has_free_paws: return
	var its := Arms.RAISED
	_raise_arm(pose, way > 0.0, much, its.out, its.swing, its.elbow + sin(time * 13.0) * its.elbow, its.way)
	pose.raised_stretch = maxf(pose.raised_stretch, much * its.stretch)
	# Out of the way of that arm
	var aside := much if way > 0.0 else -much
	pose.chest_sway += aside * 0.12
	pose.tilt += aside * 0.14
	pose.tail_wag += sin(time * 9.0) * 0.3 * much


## One arm to the side and to the front, and folded so far and that way, all in radians.
static func _raise_arm(pose: Joints, is_left: bool, much: float, aside: float, swing: float, elbow := 0.0, elbow_way := 0.0) -> void:
	pose.stretch *= 1.0 - much
	if is_left:
		pose.left_head *= 1.0 - much
		pose.left_arm = lerpf(pose.left_arm, aside, much)
		pose.left_arm_swing = lerpf(pose.left_arm_swing, swing, much)
		pose.left_elbow = lerpf(pose.left_elbow, elbow, much)
		pose.left_elbow_way = lerpf(pose.left_elbow_way, elbow_way, much)
	else:
		pose.right_head *= 1.0 - much
		pose.right_arm = lerpf(pose.right_arm, aside, much)
		pose.right_arm_swing = lerpf(pose.right_arm_swing, swing, much)
		pose.right_elbow = lerpf(pose.right_elbow, elbow, much)
		pose.right_elbow_way = lerpf(pose.right_elbow_way, elbow_way, much)


# Paws over its eyes, but one has to look
static func _hide(pose: Joints, time: float, lasts: float, has_free_paws: bool) -> void:
	var much := Poses.held(0.0, lasts, time, EASES)
	var peeks := Poses.held(lasts * 0.4, lasts * 0.75, time, 0.25)
	pose.squash -= much * 0.06
	pose.chest_lean += much * 0.1
	pose.tail_lift -= much * 0.2
	pose.tail_puff = maxf(pose.tail_puff, much * 0.5)
	# It turns away for as long as it doesn't look
	pose.look_nod = lerpf(pose.look_nod, 0.2, much * (1.0 - peeks))
	pose.look_turn *= 1.0 - much * (1.0 - peeks)
	_tremble(pose, time, much * 0.7)
	if not has_free_paws: return
	pose.left_head = much
	pose.right_head = much
	pose.paw_height = Fidgets.EYE - peeks * 0.42


static func _back_off(pose: Joints, time: float, lasts: float, is_standing: bool, has_free_paws: bool) -> void:
	var start := Poses.smooth(0.0, 0.12, time) * (1.0 - Poses.smooth(lasts * 0.4, lasts, time))
	pose.chest_lean -= start * 0.13
	pose.tail_puff = maxf(pose.tail_puff, start * 0.8)
	pose.tail_lift += start * 0.3
	if is_standing:
		if not is_calm: pose.hop += Poses.during(0.0, 0.32, time) * 0.12
		pose.lean -= start * 0.1
		pose.squash += start * 0.05
		pose.surge -= start * 0.07
	if not has_free_paws: return
	# Paws up: it wasn't me
	for is_left: bool in [true, false]: _raise_arm(pose, is_left, start, 1.1, -0.5, 1.0, Poses.ELBOW_UP)


# As small as possible
static func _duck(pose: Joints, time: float, much: float, is_standing: bool, has_free_paws: bool) -> void:
	pose.squash -= much * 0.05
	pose.chest_lean += much * 0.24
	pose.nod += much * 0.08
	if is_standing:
		pose.lean += much * 0.1
		pose.left_leg -= much * 0.35
		pose.right_leg += much * 0.3
	pose.tail_lift -= much * 0.25
	pose.tail_puff = maxf(pose.tail_puff, much * 0.6)
	_tremble(pose, time, much)
	if not has_free_paws: return
	pose.left_head = much
	pose.right_head = much
	pose.paw_height = Fidgets.HAT


# A paw out: was that a drop?
static func _feel(pose: Joints, time: float, much: float, has_free_paws: bool) -> void:
	if not has_free_paws: return
	_raise_arm(pose, false, much, 0.6, -1.15 + sin(time * 2.2) * 0.08, 0.5)


static func _hop(pose: Joints, time: float, much: float, is_standing: bool, has_free_paws: bool) -> void:
	var up := absf(sin(time * 8.0)) * much * Poses.held(0.0, 1.6, time, 0.2)
	if is_standing and not is_calm: pose.hop += up * 0.08
	pose.squash += (up - 0.5 * much) * 0.05 * liveliness()
	pose.tail_wag += sin(time * 11.0) * 0.35 * much * liveliness()
	if not has_free_paws: return
	for is_left: bool in [true, false]: _raise_arm(pose, is_left, much, 0.75 + up * 0.25 * liveliness(), -0.2 - up * 0.3 * liveliness(), 1.5)


# Nose up and ahead, for a bit more of that smell
static func _sniff(pose: Joints, time: float, much: float, has_free_paws: bool) -> void:
	var sniffs := maxf(0.0, sin(time * 17.0)) * (Poses.held(0.4, 1.1, time, 0.1) + Poses.held(1.6, 2.5, time, 0.1))
	pose.look_nod = lerpf(pose.look_nod, -0.24, much * 0.8) - sniffs * 0.05 * liveliness()
	pose.head_ahead += much * 0.02
	pose.chest_lean += much * 0.08 + sniffs * 0.02 * liveliness()
	pose.tail_wag += sin(time * 6.0) * 0.3 * much
	if not has_free_paws: return
	for is_left: bool in [true, false]: _raise_arm(pose, is_left, much, 0.55, -0.35, 1.7, -0.5)


# A foot into it and out again, and a look at what that did
static func _dip(pose: Joints, time: float, much: float, is_standing: bool) -> void:
	pose.chest_lean += much * 0.08
	if not is_standing: return
	var dips := maxf(0.0, sin((time - 0.3) * 4.6)) * much * Poses.held(0.3, 3.2, time, 0.2)
	pose.left_leg = lerpf(pose.left_leg, -0.2 - dips * 0.5, much)
	pose.shift = lerpf(pose.shift, -0.035, much)
	pose.sway = lerpf(pose.sway, -0.06, much)
	_raise_arm(pose, true, much, 0.95 + dips * 0.25, 0.0, 0.4, Poses.ELBOW_UP)
	_raise_arm(pose, false, much, 0.95, 0.0, 0.4 + dips * 0.3, Poses.ELBOW_UP)


# Into the wind, wherever it comes from, and a little back with each push of it
static func _brace(pose: Joints, time: float, much: float, way: float, is_standing: bool, has_free_paws: bool) -> void:
	var push := sin(time * 9.0) * 0.03 * liveliness()
	var into := much * (0.2 + push)
	pose.chest_lean += into * cos(way) * 0.6
	pose.chest_sway -= into * sin(way) * 0.6
	pose.squash -= much * 0.05
	pose.tail_flat = maxf(pose.tail_flat, much * 0.6)
	if is_standing:
		pose.lean += into * cos(way)
		pose.sway -= into * sin(way)
		pose.leg_spread += much * 0.12
	if not has_free_paws: return
	_raise_arm(pose, way > 0.0, much, 0.9, -0.5, 0.8)
	_raise_arm(pose, way <= 0.0, much, 0.8, 0.1, 0.6)


# Along with whoever dances there, in the knees
static func _bob(pose: Joints, time: float, much: float, is_standing: bool, has_free_paws: bool) -> void:
	var beat := time * Dances.TEMPO * PI
	var down := absf(sin(beat)) * much * liveliness()
	var side := sin(beat) * much * liveliness()
	pose.squash -= down * (0.02 if is_standing else 0.05)
	pose.tilt += side * 0.09
	pose.chest_sway += side * 0.05
	pose.tail_wag += side * 0.35
	if is_standing:
		pose.shift += side * 0.026
		pose.rise -= down * BOBS_DOWN
		# The foot that carries nothing is on its toes
		pose.left_toes -= maxf(0.0, -side) * BOBS_HEEL
		pose.right_toes -= maxf(0.0, side) * BOBS_HEEL
	if not has_free_paws: return
	for is_left: bool in [true, false]:
		var goes := side if is_left else -side
		_raise_arm(pose, is_left, much, 0.65 + goes * 0.08, -0.1 - down * 0.15 - goes * 0.2, 1.3 + down * 0.15 + goes * 0.2)


static func _tremble(pose: Joints, time: float, amount: float) -> void:
	if is_calm: return
	pose.chest_sway += sin(time * 41.0) * 0.016 * amount
	pose.tilt += sin(time * 37.0) * 0.016 * amount
