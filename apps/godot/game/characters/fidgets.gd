class_name Fidgets
extends RefCounted
## What someone does while they only stand or sit there: ways to stay, little things they do for a moment, and what the weather, a
## fire or the time of day makes them do. Each changes a pose, `time` seconds after it began. What's done for a moment is over
## before the next one can begin, `Takes.LENGTHS`.

## Paws on its own head, see `Joints.paw_height`.
const CHEEK := -1.0
const CHIN := -0.5
const MOUTH := 0.0
const EYE := 0.5
const BROW := 0.62
const EAR := 0.88
const SIDE := 1.0
## The edge of its hat, or its forehead without one to hold on to: see `CharacterShapes.hat_edge`.
const HAT := 1.5

## Where they are, as far as that matters, and what they do there. `standing` and `sitting` find the name for it.
const PLACES: Array[StringName] = [&"", &"late", &"sun", &"rain", &"snow", &"blizzard", &"warm", &"warmLate", &"storm", &"hot", &"spring"]

static var CALM: Array[Callable] = [_still, _shifts, _paws_together, _taps, _rocks]
static var MOMENTS: Array[Callable] = [_stretches, _scratches, _looks_at_paws, _dusts, _swings_arms, _hops, _draws, _hums, _looks_out, _looks_at_tail]
static var LATE: Array[Callable] = [_yawns, _rubs_eye, _nods_off]
static var SUN: Array[Callable] = [_basks, _fans, _spreads_arms]
static var RAIN: Array[Callable] = [_huddles, _covers_head, _feels_drops, _shakes_paws, _shakes_head, _scolds, _dabbles, _squirms]
static var STORM: Array[Callable] = [_holds_on, _braces, _shields_face, _hugs_itself]
## By a fire on a warm day.
static var HOT: Array[Callable] = [_fans, _steps_back, _wipes_brow]
## In a hot spring.
static var SPRING: Array[Callable] = [_soaks, _sighs, _sways_soaked, _melts]
static var SNOW: Array[Callable] = [_catches_flake, _brushes_off, _rubs_paws, _shivers]
static var BLIZZARD: Array[Callable] = [_hugs_itself, _holds_on, _shields_face, _stamps, _breathes_on_paws, _braces, _shakes_head]
static var WARM: Array[Callable] = [_warms_paws, _rubs_warm, _warms_one_paw, _warms_back]

static var SEATED: Array[Callable] = [_sits, _swings_feet, _leans_back, _hums_seated, _paws_on_knees]
static var SEATED_MOMENTS: Array[Callable] = [_wiggles_feet, _hugs_knees, _chin_in_paws, _looks_up, _stretches_seated, _scratches_seated]
static var SEATED_LATE: Array[Callable] = [_yawns_seated, _rubs_eye_seated, _nods_off_seated]
static var SEATED_SUN: Array[Callable] = [_basks_seated, _fans_seated]
static var SEATED_RAIN: Array[Callable] = [_huddles_seated, _covers_head_seated, _feels_drops_seated, _shakes_head_seated, _scolds_seated, _squirms_seated]
static var SEATED_STORM: Array[Callable] = [_holds_on_seated, _shields_face_seated, _hugs_itself_seated]
static var SEATED_HOT: Array[Callable] = [_fans_seated, _wipes_brow_seated]
static var SEATED_SPRING: Array[Callable] = [_soaks_seated, _sighs_seated, _sways_soaked_seated, _melts_seated]
static var SEATED_SNOW: Array[Callable] = [_catches_flake_seated, _brushes_off_seated, _shivers_seated]
static var SEATED_BLIZZARD: Array[Callable] = [_hugs_itself_seated, _holds_on_seated, _shields_face_seated, _hugs_knees, _breathes_on_paws_seated, _shakes_head_seated]
static var SEATED_WARM: Array[Callable] = [_warms_paws_seated, _rubs_warm_seated, _warms_feet]

## The first of each is what they go back to as soon as something has their attention.
static var STANDING := _sets_of(CALM, MOMENTS, [[], LATE, SUN, RAIN, SNOW, BLIZZARD, WARM, WARM, STORM + RAIN, HOT, SPRING])
static var SITTING := _sets_of(SEATED, SEATED_MOMENTS, [
	[], SEATED_LATE, SEATED_SUN, SEATED_RAIN, SEATED_SNOW, SEATED_BLIZZARD, SEATED_WARM, SEATED_WARM, SEATED_STORM + SEATED_RAIN, SEATED_HOT, SEATED_SPRING,
])

## The faces that go with some of them. The others have the usual ones.
static var FACES: Dictionary[StringName, Array] = {
	&"_stretches": [_beat(&"sleepy", &"smile", 0.5), _beat(&"closed", &"yawn", 1.3), _beat(&"happy", &"smile", 1.2)],
	&"_scratches": [_beat(&"cozy", &"smile", 2.0), _beat(&"happy", &"smile", 0.8)],
	&"_looks_at_paws": [_beat(&"open", &"smile", 1.2), _beat(&"open", &"oh", 0.8), _beat(&"happy", &"grin", 1.2)],
	&"_dusts": [_beat(&"open", &"pout", 1.6), _beat(&"happy", &"smile", 1.0)],
	&"_swings_arms": [_beat(&"open", &"pout", 2.6)],
	&"_hops": [_beat(&"happy", &"grin", 2.0)],
	&"_draws": [_beat(&"open", &"smile", 3.2)],
	&"_hums": [_beat(&"cozy", &"smile", 2.4), _beat(&"happy", &"smile", 1.6)],
	&"_looks_out": [_beat(&"open", &"smile", 1.6), _beat(&"open", &"oh", 1.2)],
	&"_looks_at_tail": [_beat(&"open", &"oh", 1.0), _beat(&"open", &"grin", 1.4)],
	&"_yawns": [_beat(&"sleepy", &"smile", 0.6), _beat(&"closed", &"yawn", 1.7), _beat(&"sleepy", &"smile", 1.6)],
	&"_rubs_eye": [_beat(&"sleepy", &"smile", 0.5), _beat(&"closed", &"pout", 1.6), _beat(&"sleepy", &"smile", 1.2)],
	&"_nods_off": [_beat(&"sleepy", &"smile", 1.0), _beat(&"closed", &"smile", 1.7), _beat(&"wide", &"oh", 0.6), _beat(&"sleepy", &"smile", 0.9)],
	&"_basks": [_beat(&"closed", &"smile", 3.6)],
	&"_fans": [_beat(&"open", &"blep", 1.8), _beat(&"closed", &"blep", 1.0)],
	&"_steps_back": [_beat(&"squeezed", &"pout", 1.2), _beat(&"open", &"oh", 1.4), _beat(&"open", &"smile", 1.2)],
	&"_wipes_brow": [_beat(&"closed", &"pout", 2.0), _beat(&"open", &"oh", 0.9), _beat(&"happy", &"smile", 1.0)],
	&"_spreads_arms": [_beat(&"happy", &"smile", 3.2)],
	&"_huddles": [_beat(&"open", &"pout", 2.0), _beat(&"closed", &"pout", 1.4)],
	&"_covers_head": [_beat(&"up", &"pout", 1.6), _beat(&"squeezed", &"pout", 1.0), _beat(&"open", &"pout", 1.4)],
	&"_feels_drops": [_beat(&"up", &"smile", 1.4), _beat(&"open", &"oh", 1.0), _beat(&"open", &"smile", 1.2)],
	&"_shakes_paws": [_beat(&"squeezed", &"pout", 1.4), _beat(&"open", &"smile", 1.0)],
	&"_shakes_head": [_beat(&"squeezed", &"pout", 1.5), _beat(&"open", &"smile", 1.2)],
	&"_scolds": [_beat(&"up", &"pout", 0.6), _beat(&"up", &"ouch", 1.9), _beat(&"open", &"pout", 1.2)],
	&"_dabbles": [_beat(&"open", &"oh", 0.8), _beat(&"open", &"grin", 2.4)],
	&"_squirms": [_beat(&"wide", &"oh", 0.5), _beat(&"squeezed", &"ouch", 1.5), _beat(&"open", &"pout", 1.0)],
	&"_catches_flake": [_beat(&"up", &"blep", 2.4), _beat(&"happy", &"grin", 1.2)],
	&"_brushes_off": [_beat(&"up", &"pout", 0.6), _beat(&"squeezed", &"smile", 1.2), _beat(&"happy", &"smile", 1.0)],
	&"_rubs_paws": [_beat(&"open", &"smile", 1.6), _beat(&"happy", &"smile", 1.4)],
	&"_shivers": [_beat(&"squeezed", &"ouch", 1.6), _beat(&"open", &"pout", 1.0)],
	&"_hugs_itself": [_beat(&"squeezed", &"ouch", 1.8), _beat(&"sleepy", &"pout", 1.4), _beat(&"squeezed", &"ouch", 2.4)],
	&"_holds_on": [_beat(&"squeezed", &"oh", 1.6), _beat(&"open", &"pout", 1.2), _beat(&"squeezed", &"pout", 3.0)],
	&"_braces": [_beat(&"squeezed", &"pout", 2.2), _beat(&"open", &"ouch", 1.0), _beat(&"squeezed", &"pout", 3.0)],
	&"_shields_face": [_beat(&"squeezed", &"pout", 2.6), _beat(&"open", &"pout", 1.0), _beat(&"squeezed", &"pout", 2.0)],
	&"_stamps": [_beat(&"open", &"ouch", 1.4), _beat(&"squeezed", &"ouch", 1.6)],
	&"_breathes_on_paws": [_beat(&"closed", &"oh", 1.1), _beat(&"open", &"smile", 1.0), _beat(&"closed", &"oh", 1.0), _beat(&"cozy", &"smile", 0.8)],
	&"_warms_paws": [_beat(&"open", &"smile", 1.4), _beat(&"cozy", &"smile", 2.6), _beat(&"happy", &"smile", 1.6)],
	&"_rubs_warm": [_beat(&"happy", &"smile", 1.6), _beat(&"cozy", &"smile", 2.6)],
	&"_warms_one_paw": [_beat(&"open", &"smile", 1.6), _beat(&"happy", &"smile", 2.4)],
	&"_warms_back": [_beat(&"cozy", &"smile", 4.0)],
	&"_wiggles_feet": [_beat(&"open", &"smile", 1.8), _beat(&"happy", &"grin", 1.6)],
	&"_chin_in_paws": [_beat(&"up", &"smile", 1.6), _beat(&"cozy", &"smile", 2.6)],
	&"_looks_up": [_beat(&"up", &"oh", 1.4), _beat(&"up", &"smile", 2.4)],
	&"_soaks": [_beat(&"cozy", &"smile", 2.4), _beat(&"closed", &"smile", 6.0), _beat(&"cozy", &"smile", 5.0)],
	&"_sighs": [_beat(&"closed", &"smile", 1.5), _beat(&"closed", &"oh", 1.7), _beat(&"cozy", &"smile", 5.0), _beat(&"closed", &"smile", 5.0)],
	&"_sways_soaked": [_beat(&"happy", &"smile", 5.0), _beat(&"cozy", &"smile", 3.0), _beat(&"happy", &"smile", 5.0)],
	&"_melts": [_beat(&"closed", &"blep", 5.5), _beat(&"cozy", &"blep", 2.0), _beat(&"closed", &"smile", 6.0)],
	&"_warms_feet": [_beat(&"cozy", &"smile", 3.6)],
}


static func _beat(eyes: StringName, mouth: StringName, seconds: float) -> Expressions.Beat: return Expressions.Beat.new(eyes, mouth, seconds)


## By the names that `standing` and `sitting` have for them, for every place. In bad weather, and by a fire, there's less room for
## other things. Nothing is in there twice, or it would come twice in a row.
static func _sets_of(calm: Array[Callable], moments: Array[Callable], places: Array) -> Array:
	var sets := []
	for i in PLACES.size():
		var its: Array = places[i]
		match PLACES[i]:
			&"", &"late", &"sun", &"snow": sets.append(calm + moments + its)
			&"rain": sets.append(its + calm.slice(1, 4))
			&"blizzard", &"storm", &"spring": sets.append(its)
			&"warm", &"hot": sets.append(its + calm.slice(1, 4) + moments.slice(0, 4))
			&"warmLate": sets.append(its + (SEATED_LATE if calm == SEATED else LATE) + calm.slice(1, 4))
	return sets


static func standing(place: StringName) -> StringName: return _names[0][PLACES.find(place)]
static func sitting(place: StringName) -> StringName: return _names[1][PLACES.find(place)]

static var _names := [
	[&"idle", &"idle late", &"idle sun", &"idle rain", &"idle snow", &"idle blizzard", &"idle warm", &"idle warmLate", &"idle storm", &"idle hot", &"idle spring"],
	[&"sit", &"sit late", &"sit sun", &"sit rain", &"sit snow", &"sit blizzard", &"sit warm", &"sit warmLate", &"sit storm", &"sit hot", &"sit spring"],
]


## All of them by those names, for `Poses.ways_of`.
static var SETS := _named()

static func _named() -> Dictionary[StringName, Array]:
	var found: Dictionary[StringName, Array] = {}
	for i in PLACES.size():
		found[_names[0][i]] = STANDING[i]
		found[_names[1][i]] = SITTING[i]
	found.merge(Waiting.SETS)
	return found


## `FACES` by the whole name of a method, also of those who sit.
static var _faces: Dictionary[StringName, Array] = {}


## The face that goes with one of them by then, or null.
static func face_of(take: Callable, time: float) -> Expressions.Beat: return face_at(faces_of(take), time)


## All of them, one after the other.
static func faces_of(take: Callable) -> Array:
	var method := take.get_method()
	if method not in _faces:
		var its := StringName(String(method).trim_suffix("_seated"))
		_faces[method] = FACES[its] if its in FACES else Waiting.FACES.get(its, [])
	return _faces[method]


static func face_at(faces: Array, time: float) -> Expressions.Beat:
	var left := time
	for beat: Expressions.Beat in faces:
		left -= beat.seconds
		if left < 0.0: return beat
	return null


## A paw on its own head, at a height from its mouth to its hat. `amount` goes up to 1.
static func touch_head(pose: Joints, left: float, right: float, height: float) -> void:
	pose.left_head = left
	pose.right_head = right
	pose.paw_height = height


# --- Standing there

## How far a leg without weight on it is ahead, in metres, how far its heel is up and how far it's turned out, in radians.
const RESTS_AHEAD := 0.025
const RESTS_ON_TOES := -0.42
const RESTS_TURNED := 0.24
## How far its body goes ahead when it rocks, in metres, and how far its heels and its toes come up, in radians.
const ROCKS_AHEAD := 0.015
const ROCKS_UP := 0.42
const ROCKS_BACK := 0.22
## How far toes come up that tap the ground, in radians.
const TAPS_UP := 0.55
## How much arms that hang are bent, in radians.
const HANGS := 0.18

## A leg that only stands there with its toes, as the other one has the weight
static func rests_leg(pose: Joints, is_left: bool, much: float) -> void:
	if much <= 0.0: return
	var stands := LegJoints.standing(RESTS_AHEAD * much, 0.0, RESTS_ON_TOES * much)
	if is_left:
		pose.left_leg = stands.x
		pose.left_toes = stands.y
		pose.left_lift = stands.z
		pose.left_leg_turn = RESTS_TURNED * much
	else:
		pose.right_leg = stands.x
		pose.right_toes = stands.y
		pose.right_lift = stands.z
		pose.right_leg_turn = RESTS_TURNED * much


## Up onto its toes and back onto its heels, which stay where they are. `rock` is from -1 to 1.
static func rock_feet(pose: Joints, rock: float) -> void:
	var goes := rock * ROCKS_AHEAD
	var stands := LegJoints.standing(-goes, 0.0, -rock * (ROCKS_UP if rock > 0.0 else ROCKS_BACK))
	pose.surge = goes
	pose.rise = stands.z
	pose.left_leg = stands.x
	pose.right_leg = stands.x
	pose.left_toes = stands.y
	pose.right_toes = stands.y
	pose.left_lift = stands.z
	pose.right_lift = stands.z


## Taps the ground with its toes, `up` is from 0 to 1, and the heel stays where it is
static func taps_toes(pose: Joints, is_left: bool, up: float) -> void:
	var stands := LegJoints.standing(RESTS_AHEAD, 0.0, up * TAPS_UP)
	if is_left:
		pose.left_leg = stands.x
		pose.left_toes = stands.y
		pose.left_lift = stands.z
	else:
		pose.right_leg = stands.x
		pose.right_toes = stands.y
		pose.right_lift = stands.z


# Arms that hang go with the body, a moment later, and the lower half of them later still. `goes` is where the body is on its
# way from one side to the other, in radians
static func _hangs(pose: Joints, goes: float, much: float) -> void:
	var late := sin(goes - 0.7) * much
	var later := sin(goes - 1.5) * much
	pose.left_arm += late * 0.02
	pose.right_arm -= late * 0.02
	pose.left_arm_swing += late * 0.1
	pose.right_arm_swing -= late * 0.1
	pose.left_elbow = HANGS + later * 0.14
	pose.right_elbow = HANGS - later * 0.14


# With its weight on one leg, and then on the other
static func _still(pose: Joints, time: float, _effort: float) -> void:
	var side := Poses.smooth(0.0, 0.8, time) * (1.0 - 2.0 * Poses.smooth(3.4, 4.3, time))
	pose.shift = side * 0.026
	pose.sway = side * 0.05
	pose.chest_sway = side * -0.08
	pose.tilt = side * 0.07
	pose.twist = side * 0.06
	rests_leg(pose, side < 0.0, absf(side))
	_hangs(pose, time * 1.3, 0.5)


# From one foot to the other
static func _shifts(pose: Joints, time: float, _effort: float) -> void:
	var side := sin(time * 1.5)
	pose.shift = side * 0.028
	pose.sway = side * 0.05
	pose.chest_sway = side * -0.08
	pose.twist = cos(time * 1.5) * -0.04
	rests_leg(pose, side < 0.0, absf(side))
	_hangs(pose, time * 1.5, 1.0)


# Paws together in front
static func _paws_together(pose: Joints, time: float, _effort: float) -> void:
	Arms.both(pose, Arms.CLASPED)
	pose.right_arm_swing += sin(time * 3.8) * 0.05
	pose.left_arm_swing -= sin(time * 3.8) * 0.05
	pose.twist = sin(time * 1.9) * 0.08
	pose.chest_twist = sin(time * 1.9 - 0.4) * 0.14
	pose.left_elbow += sin(time * 3.8 - 0.8) * 0.08
	pose.right_elbow -= sin(time * 3.8 - 0.8) * 0.08
	# Turned in, up on the toes of one and then of the other
	rests_leg(pose, true, maxf(0.0, sin(time * 1.9)) * 0.8)
	rests_leg(pose, false, maxf(0.0, -sin(time * 1.9)) * 0.8)
	pose.left_leg_turn = -0.12
	pose.right_leg_turn = -0.12


# Tapping a foot, and thinking about it now and then
static func _taps(pose: Joints, time: float, _effort: float) -> void:
	var taps := Poses.held(0.2, 2.4, time, 0.2) + Poses.held(3.1, 4.6, time, 0.2)
	taps_toes(pose, true, maxf(0.0, sin(time * 11.0)) * taps)
	pose.left_leg_turn = 0.2
	_hangs(pose, time * 1.3, 0.6)
	pose.nod = maxf(0.0, sin(time * 11.0)) * 0.03 * taps
	pose.shift = -0.02
	pose.sway = -0.03
	pose.tilt = 0.1
	pose.look_turn = sin(time * 1.3) * 0.3
	Arms.left(pose, Arms.HIP)
	pose.left_elbow += sin(time * 1.3 - 0.9) * 0.05


# Paws behind its back, from its heels up onto its toes
static func _rocks(pose: Joints, time: float, _effort: float) -> void:
	var rock := sin(time * 2.6)
	Arms.both(pose, Arms.BEHIND)
	pose.lean = rock * 0.05
	pose.chest_lean = rock * -0.05
	pose.nod = rock * -0.03
	rock_feet(pose, rock)
	pose.tail_wag = sin(time * 3.4) * 0.3
	pose.tail_lift = 0.08


# --- For a moment

# Up, and then a good shake
static func _stretches(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.3, 2.3, time, 0.6)
	var shake := sin(time * 26.0) * 0.02 * Poses.held(1.0, 1.9, time, 0.3)
	pose.left_arm = 0.45 + up * (1.4 + shake)
	pose.right_arm = 0.45 + up * (1.15 - shake)
	pose.left_elbow = up * 0.2
	pose.right_elbow = up * 1.1
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.stretch = up * 0.3
	pose.squash = up * 0.07
	pose.chest_lean = up * -0.14
	pose.chest_sway = up * -0.1
	pose.nod = up * -0.12
	pose.twist = sin((time - 2.4) * 15.0) * 0.09 * Poses.held(2.4, 3.1, time, 0.2)


# Behind its ear, with a paw that can't get enough of it
static func _scratches(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.5, time, 0.35)
	var rub := sin(time * 21.0) * up
	touch_head(pose, 0.0, up, EAR + rub * 0.07)
	# Into its paw
	pose.tilt = up * 0.14 + rub * 0.02
	pose.chest_sway = up * -0.1
	pose.nod = up * 0.05
	pose.tail_wag = sin(time * 5.0) * 0.25 * up


# Are those really its own?
static func _looks_at_paws(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 3.3, time, 0.45)
	var turns := sin(time * 2.7) * up
	Arms.both(pose, Arms.PALM, up)
	pose.left_elbow_way += turns * 0.5
	pose.right_elbow_way -= turns * 0.5
	pose.left_arm_swing -= turns * 0.15
	pose.right_arm_swing += turns * 0.15
	pose.look_nod = up * 0.24
	pose.look_turn = turns * 0.22
	pose.chest_lean = up * 0.05


# Off with the dust: down its belly, and one hip after the other
static func _dusts(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.5, time, 0.3)
	var strokes := sin(time * 12.0) * up
	pose.left_arm = 0.45 - up * (0.18 - strokes * 0.1)
	pose.right_arm = 0.45 - up * (0.18 + strokes * 0.1)
	pose.left_arm_swing = up * (-0.95 + strokes * 0.26)
	pose.right_arm_swing = up * (-0.95 - strokes * 0.26)
	pose.left_elbow = up * (0.35 - sin(time * 12.0 - 0.9) * 0.3)
	pose.right_elbow = up * (0.35 + sin(time * 12.0 - 0.9) * 0.3)
	pose.stretch = up * 0.12
	pose.chest_lean = up * 0.16
	pose.look_nod = up * 0.2
	pose.chest_twist = up * sin(time * 2.4) * 0.16
	pose.squash = up * -0.02


# Nothing to do: arms ahead, and arms back
static func _swings_arms(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 3.2, time, 0.4)
	var swing := sin(time * 4.6) * much
	pose.right_arm = 0.5
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -0.2 * much - swing * 0.75
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_elbow = 0.3 * much + maxf(0.0, swing) * 0.6
	pose.left_elbow = pose.right_elbow
	pose.hop = maxf(0.0, -swing) * 0.02
	pose.lean = swing * 0.03
	pose.chest_lean = swing * -0.05
	pose.squash = absf(swing) * 0.02


# Twice, as it feels like it
static func _hops(pose: Joints, time: float, _effort: float) -> void:
	if time < 0.25 or time > 1.75: return
	var up := Poses.bounce(pose, (time - 0.25) / 0.75 * PI, 0.1 * Reactions.liveliness())
	pose.right_arm = 0.5 + up * 0.65 * Reactions.liveliness()
	pose.left_arm = pose.right_arm
	pose.right_elbow = up * 0.6
	pose.left_elbow = pose.right_elbow
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.tail_lift = up * 0.2
	pose.nod = up * -0.05


# A foot that draws something on the ground, and an eye on it
static func _draws(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.2, 3.5, time, 0.4)
	pose.left_leg = much * (-0.32 + sin(time * 3.6) * 0.22)
	pose.leg_spread = much * (0.12 + cos(time * 3.6) * 0.12)
	pose.shift = much * -0.03
	pose.sway = much * -0.04
	pose.twist = much * sin(time * 3.6 - 0.5) * 0.07
	pose.look_nod = much * 0.26
	pose.look_turn = much * 0.16
	Arms.both(pose, Arms.BEHIND, much)


# A tune that has been in its head all day
static func _hums(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 4.0, time, 0.5)
	var beat := sin(time * 4.4) * much
	pose.tilt = beat * 0.13
	pose.chest_sway = beat * 0.07
	pose.shift = beat * -0.022
	pose.sway = beat * -0.02
	taps_toes(pose, true, maxf(0.0, beat) * 0.8)
	taps_toes(pose, false, maxf(0.0, -beat) * 0.8)
	pose.squash = absf(beat) * 0.02
	pose.left_arm = 0.55 + beat * 0.12
	pose.right_arm = 0.55 - beat * 0.12
	pose.left_elbow = much * 0.9 + beat * 0.35
	pose.right_elbow = much * 0.9 - beat * 0.35
	pose.tail_wag = beat * 0.35


# A paw over its eyes: is anyone there?
static func _looks_out(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.1, 3.4, time, 0.35)
	touch_head(pose, 0.0, up, BROW)
	Arms.left(pose, Arms.HIP, up)
	pose.look_turn = up * (0.5 * Poses.smooth(0.6, 1.2, time) - 1.0 * Poses.smooth(1.7, 2.5, time))
	pose.chest_twist = pose.look_turn * 0.25
	pose.chest_lean = up * 0.08
	pose.nod = up * -0.05
	pose.hop = up * 0.012


# Still there?
static func _looks_at_tail(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.2, 2.9, time, 0.45)
	pose.look_turn = much * 0.7
	pose.look_nod = much * 0.1
	pose.twist = much * 0.16
	pose.chest_twist = much * 0.38
	pose.left_arm = 0.45 + much * 0.35
	pose.right_arm_swing = much * -0.35
	pose.left_elbow = much * 0.5
	pose.right_elbow = much * 0.5
	pose.tail_flat = much * 0.4
	pose.tail_swing = much * (0.45 + sin(time * 6.0) * 0.18)


# --- Late at night

static func _yawns(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.35, 2.7, time, 0.5)
	touch_head(pose, 0.0, up, MOUTH)
	pose.nod = up * -0.16 + Poses.held(2.7, 4.2, time, 0.5) * 0.06
	pose.chest_lean = up * -0.09
	pose.squash = up * 0.03
	pose.left_arm = 0.45 + up * 0.7
	pose.left_elbow = up * 1.2
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.tilt = up * 0.05


static func _rubs_eye(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.3, 2.3, time, 0.35)
	touch_head(pose, 0.0, up, EYE + sin(time * 13.0) * 0.06 * up)
	pose.nod = up * 0.1
	pose.tilt = up * 0.1 + sin(time * 13.0) * 0.015 * up
	pose.chest_sway = up * -0.05
	pose.chest_lean = up * 0.06


# Slowly down, and up with a start
static func _nods_off(pose: Joints, time: float, _effort: float) -> void:
	var down := Poses.smooth(0.4, 2.6, time) * (1.0 - Poses.smooth(2.7, 2.85, time))
	var start := Poses.during(2.7, 3.1, time)
	pose.nod = down * 0.32 - start * 0.12
	pose.chest_lean = down * 0.14 - start * 0.06
	pose.tilt = down * 0.12
	pose.sway = sin(time * 1.7) * 0.04 * down
	pose.squash = down * -0.03
	pose.hop = start * 0.025
	pose.right_arm = 0.4 + start * 0.45
	pose.left_arm = pose.right_arm
	pose.tail_lift = down * -0.15 + start * 0.25


# --- In the sun

# Face up, and eyes closed
static func _basks(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 3.9, time, 0.6)
	pose.nod = up * -0.26
	pose.chest_lean = up * -0.1
	pose.tilt = sin(time * 1.3) * 0.05 * up
	pose.right_arm = 0.45 + up * 0.2
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = up * 0.35
	pose.left_arm_swing = pose.right_arm_swing


# In a hot spring, up to the neck in it: arms are carried by the water anyway, see `Wading`
static func _soaks(pose: Joints, time: float, _effort: float) -> void:
	var up := smoothstep(0.0, 1.4, time)
	var breath := sin(time * 1.15)
	pose.rise -= up * 0.035
	pose.nod = up * (-0.13 + breath * 0.02)
	pose.chest_lean = up * (-0.08 - breath * 0.025)
	pose.squash = breath * 0.012
	pose.tilt = up * sin(time * 0.45) * 0.07


# In, and out again for much longer, until nothing is tense any more
static func _sighs(pose: Joints, time: float, effort: float) -> void:
	_soaks(pose, time, effort)
	var in_ := Poses.during(0.2, 2.2, time)
	var out := smoothstep(1.5, 3.2, time)
	pose.squash += in_ * 0.04 - out * 0.025
	pose.chest_lean -= in_ * 0.09
	pose.nod += in_ * -0.1 + out * 0.1
	pose.rise -= out * 0.02


static func _sways_soaked(pose: Joints, time: float, effort: float) -> void:
	_soaks(pose, time, effort)
	var much := smoothstep(0.0, 1.2, time)
	var beat := sin(time * 1.9) * much
	pose.tilt = beat * 0.14
	pose.sway += beat * 0.05
	pose.chest_sway += sin(time * 1.9 - 0.5) * much * 0.05


# Further and further down, until its chin is in the water
static func _melts(pose: Joints, time: float, effort: float) -> void:
	_soaks(pose, time, effort)
	var down := smoothstep(0.3, 4.0, time)
	pose.rise -= down * 0.045
	pose.tilt = down * 0.16
	pose.nod += down * 0.06


static func _soaks_seated(pose: Joints, time: float, effort: float) -> void: _in_there(pose, time, effort, _soaks)
static func _sighs_seated(pose: Joints, time: float, effort: float) -> void: _in_there(pose, time, effort, _sighs)
static func _sways_soaked_seated(pose: Joints, time: float, effort: float) -> void: _in_there(pose, time, effort, _sways_soaked)
static func _melts_seated(pose: Joints, time: float, effort: float) -> void: _in_there(pose, time, effort, _melts)


# The same while it sits in there, leaning back with its paws up on the edge
static func _in_there(pose: Joints, time: float, effort: float, how: Callable) -> void:
	how.call(pose, time, effort)
	var twist := pose.sway
	_seat(pose, time)
	pose.rise = 0.0
	pose.lean = -0.2
	pose.sway = twist * 0.5
	pose.right_arm = 1.15 + sin(time * 1.15) * 0.03
	pose.left_arm = 1.15 + sin(time * 1.15 - 0.4) * 0.03
	pose.right_arm_swing = 0.35
	pose.left_arm_swing = 0.35
	pose.right_elbow = 0.45
	pose.left_elbow = 0.45


# That's warm
static func _fans(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.9, time, 0.35)
	pose.right_arm = 0.45 + up * 0.7
	pose.right_arm_swing = up * -0.98
	pose.right_elbow = up * (0.9 + sin(time * 15.0) * 0.25)
	pose.stretch = up * 0.1
	pose.tilt = up * -0.08
	pose.nod = up * -0.08
	pose.left_arm = 0.45 + up * 0.25
	pose.chest_lean = up * -0.05


# That's more than warm: off it, with its paws between
static func _steps_back(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 2.6, time, 0.35)
	pose.lean = much * -0.14
	pose.chest_lean = much * -0.12
	pose.surge = much * -0.03
	pose.left_leg = much * 0.22
	pose.right_arm = 0.45 - much * 0.05
	pose.left_arm = 0.45 + much * 0.1
	pose.right_arm_swing = much * -1.45
	pose.left_arm_swing = much * -1.3
	pose.head_turn = much * 0.4
	pose.tilt = much * -0.1
	pose.nod = much * 0.06
	pose.tail_flat = much * 0.5


# Phew: a paw over its forehead, from one side to the other, and shaken
static func _wipes_brow(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.2, time, 0.35)
	touch_head(pose, 0.0, up, lerpf(EAR, BROW, Poses.smooth(0.6, 1.5, time)))
	pose.nod = up * -0.07
	pose.tilt = up * 0.08
	pose.chest_lean = up * -0.04
	pose.head_turn = up * lerpf(-0.1, 0.12, Poses.smooth(0.6, 1.5, time))
	var flick := Poses.held(2.4, 3.1, time, 0.15)
	pose.right_arm += flick * 0.4
	pose.right_arm_swing = flick * (-0.5 + sin(time * 30.0) * 0.25 * Reactions.liveliness())
	pose.squash = Poses.during(2.9, 3.8, time) * -0.03


# What a day
static func _spreads_arms(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 3.3, time, 0.7)
	pose.right_arm = 0.45 + up * 1.05
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = up * 0.3
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_elbow = up * 0.4
	pose.left_elbow = pose.right_elbow
	pose.right_elbow_way = Poses.ELBOW_UP
	pose.left_elbow_way = Poses.ELBOW_UP
	pose.nod = up * -0.18
	pose.chest_lean = up * -0.12
	pose.hop = up * 0.02
	Poses.raise(pose)


# --- In the rain

# Shoulders up, and hoping for the best
static func _huddles(pose: Joints, time: float, _effort: float) -> void:
	_hug(pose, 1.0)
	pose.squash = -0.045 + sin(time * 2.0) * 0.01
	pose.chest_lean = 0.12
	pose.nod = 0.1
	pose.sway = sin(time * 1.2) * 0.02
	pose.tail_lift = -0.2


# Two paws aren't much of a roof
static func _covers_head(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.smooth(0.0, 0.5, time)
	touch_head(pose, up, up, HAT)
	pose.squash = up * -0.05
	pose.chest_lean = up * 0.12
	pose.nod = up * 0.1
	pose.shift = sin(time * 3.2) * 0.012 * up
	pose.sway = sin(time * 3.2) * 0.025 * up
	pose.tail_lift = -0.2


# Is it getting less?
static func _feels_drops(pose: Joints, time: float, _effort: float) -> void:
	var out := Poses.held(0.2, 3.5, time, 0.45)
	pose.right_arm = 0.45 + out * 0.15
	pose.right_arm_swing = out * (-1.15 + sin(time * 2.2) * 0.08)
	pose.right_elbow = out * 0.5
	pose.nod = out * -0.12
	pose.look_nod = Poses.held(0.4, 1.7, time, 0.35) * -0.14 + Poses.held(1.7, 3.2, time, 0.35) * 0.16
	pose.look_turn = Poses.held(1.7, 3.2, time, 0.35) * -0.25
	pose.chest_lean = out * 0.04
	pose.left_arm = 0.38


# Off with it, for all it helps
static func _shakes_paws(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 1.9, time, 0.5)
	pose.right_arm = 0.45 + up * 0.4
	pose.left_arm = pose.right_arm
	var shake := sin(time * 34.0) * 0.28 * Reactions.liveliness()
	pose.left_arm_swing = up * (-0.5 + shake * 0.4)
	pose.right_arm_swing = up * (-0.5 - shake * 0.4)
	pose.left_elbow = up * (0.8 - shake)
	pose.right_elbow = up * (0.8 + shake)
	pose.chest_lean = up * 0.08
	pose.nod = up * 0.08
	pose.squash = -0.03
	pose.tail_lift = -0.12


# Out of its ears with it
static func _shakes_head(pose: Joints, time: float, _effort: float) -> void:
	var shake := Poses.held(0.35, 1.35, time, 0.25)
	var beat := time * 27.0
	var much := shake * Reactions.liveliness()
	pose.tilt = sin(beat) * 0.17 * much
	pose.head_turn = sin(beat - 0.5) * 0.24 * much
	pose.chest_twist = sin(beat - 1.1) * 0.12 * much
	pose.nod = shake * 0.1 + Poses.during(0.0, 0.5, time) * -0.08
	pose.chest_lean = shake * 0.1
	pose.right_arm = 0.45 + shake * 0.4
	pose.left_arm = pose.right_arm
	pose.squash = shake * -0.03 + Poses.during(1.35, 1.8, time) * 0.04
	pose.tail_puff = Poses.held(1.3, 2.3, time, 0.3) * 0.4


# You, up there! With a paw that says how much is enough
static func _scolds(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.6, time, 0.35)
	var wags := sin(time * 13.0) * up * Reactions.liveliness()
	Arms.right(pose, Arms.RAISED, up)
	pose.right_elbow += up * 0.15 + wags * 0.35
	pose.chest_sway = up * -0.12
	Arms.left(pose, Arms.HIP, up)
	pose.nod = up * -0.2
	pose.chest_lean = up * -0.08
	pose.tilt = up * -0.12
	pose.tail_flat = up * 0.5
	pose.tail_swing = sin(time * 7.0) * 0.3 * up


# If it's wet anyway: a foot in and out of it
static func _dabbles(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.2, 3.1, time, 0.35)
	var dab := maxf(0.0, sin(time * 5.2)) * much
	pose.left_leg = dab * -0.55
	pose.shift = much * -0.03
	pose.sway = much * -0.05
	pose.look_nod = much * 0.26
	pose.look_turn = much * 0.12
	pose.right_arm = 0.45 + much * 0.5
	pose.left_arm = 0.45 + much * (0.4 + dab * 0.2)
	pose.chest_lean = much * 0.06
	pose.tail_wag = sin(time * 5.2) * 0.3 * much


# One of the drops found its neck
static func _squirms(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 2.0, time, 0.2)
	var wriggle := sin(time * 11.0) * much * Reactions.liveliness()
	pose.head_ahead = much * 0.015
	pose.nod = much * 0.16
	pose.tilt = much * 0.12 + wriggle * 0.03
	pose.chest_twist = wriggle * 0.16
	pose.twist = wriggle * -0.07
	pose.squash = much * -0.05
	pose.right_arm = 0.45 + much * 0.35
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = much * (0.45 + wriggle * 0.2)
	pose.left_arm_swing = much * (0.45 - wriggle * 0.2)
	pose.tail_lift = much * 0.2
	pose.tail_puff = much * 0.7


# --- In the snow

# Tongue out, and after one of them
static func _catches_flake(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.6, time, 0.4)
	var after := sin(time * 2.6) * up
	pose.nod = up * -0.3
	pose.chest_lean = up * -0.06
	pose.tilt = after * 0.14
	pose.chest_sway = after * -0.09
	pose.shift = after * -0.03
	pose.right_arm = 0.45 + up * 0.5
	pose.left_arm = pose.right_arm
	pose.hop = up * 0.015


# There's more of it up there than one would think
static func _brushes_off(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 2.0, time, 0.35)
	var wipes := sin(time * 14.0) * up
	touch_head(pose, 0.0, up, HAT - wipes * 0.12)
	pose.tilt = up * 0.13 + wipes * 0.03
	pose.chest_sway = up * -0.07
	pose.nod = up * 0.12
	pose.twist = sin((time - 2.0) * 24.0) * 0.12 * Poses.held(2.0, 2.8, time, 0.2)
	pose.chest_twist = -pose.twist * 1.2


static func _rubs_paws(pose: Joints, time: float, _effort: float) -> void: _rub(pose, time, Poses.held(0.1, 3.4, time, 0.4))


static func _shivers(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 2.0, time, 0.25)
	_hug(pose, much)
	_tremble(pose, time, much)
	pose.squash = much * -0.03


# --- In a blizzard

## Both arms around itself.
static func _hug(pose: Joints, amount: float) -> void: Arms.fold(pose, amount)


static func _tremble(pose: Joints, time: float, amount: float) -> void:
	if Reactions.is_calm: return
	pose.chest_sway += sin(time * 41.0) * 0.014 * amount
	pose.tilt += sin(time * 37.0) * 0.014 * amount
	pose.shift += sin(time * 41.0) * 0.003 * amount


## One paw over the other.
static func _rub(pose: Joints, time: float, amount: float) -> void:
	var rub := sin(time * 15.0) * amount
	Arms.both(pose, Arms.CLASPED, amount)
	pose.left_arm_swing += rub * 0.14
	pose.right_arm_swing -= rub * 0.14
	pose.chest_lean += amount * 0.06
	pose.squash += absf(rub) * -0.012


## Against the wind, that never blows the same for long.
static func _brace(pose: Joints, time: float) -> void:
	var gust := sin(time * 1.9) * 0.5 + sin(time * 4.3 + 1.0) * 0.3
	pose.lean = 0.14 + gust * 0.05
	pose.chest_lean = 0.12 + gust * 0.03
	pose.sway = sin(time * 2.7) * 0.03
	pose.squash = -0.02 - gust * 0.01
	pose.nod = -0.05
	pose.leg_spread = 0.12
	pose.right_leg = 0.16
	pose.tail_lift = -0.12
	pose.tail_flat = 0.6
	pose.tail_swing = sin(time * 5.0) * 0.2


static func _hugs_itself(pose: Joints, time: float, _effort: float) -> void:
	_brace(pose, time)
	_hug(pose, 1.0)
	_tremble(pose, time, 0.7 + sin(time * 2.0) * 0.3)
	pose.nod = 0.1


# Arms out, one foot ahead, and not a step back
static func _braces(pose: Joints, time: float, _effort: float) -> void:
	_brace(pose, time)
	pose.lean += 0.06
	pose.left_leg = -0.2
	pose.right_arm = 0.95 + sin(time * 4.3 + 1.0) * 0.12 * Reactions.liveliness()
	pose.left_arm = 0.95 - sin(time * 3.7) * 0.12 * Reactions.liveliness()
	pose.right_arm_swing = 0.3
	pose.left_arm_swing = 0.3
	pose.nod = 0.06


# Hat, ears or whatever else could fly away
static func _holds_on(pose: Joints, time: float, _effort: float) -> void:
	_brace(pose, time)
	var up := Poses.smooth(0.0, 0.45, time)
	touch_head(pose, up * Poses.held(1.3, 4.0, time, 0.5), up, HAT)
	# Into its paw, which has less far to go then
	pose.tilt = up * 0.17 + sin(time * 4.3 + 1.0) * 0.03
	pose.chest_sway = up * -0.07
	pose.left_arm_swing = -0.5


static func _shields_face(pose: Joints, time: float, _effort: float) -> void:
	_brace(pose, time)
	pose.lean += 0.05
	touch_head(pose, 0.0, Poses.smooth(0.0, 0.4, time), EYE)
	pose.nod = 0.12
	pose.look_turn = 0.22
	pose.left_arm = 0.7
	pose.left_arm_swing = 0.35


# Feet that can't be felt anymore
static func _stamps(pose: Joints, time: float, _effort: float) -> void:
	_brace(pose, time)
	_hug(pose, 1.0)
	var foot := sin(time * 9.0) * Poses.held(0.0, 3.6, time, 0.3) * Reactions.liveliness()
	pose.right_leg = maxf(0.0, foot) * -0.55
	pose.left_leg = maxf(0.0, -foot) * -0.55
	pose.shift = foot * 0.018
	pose.hop = absf(foot) * 0.02


static func _breathes_on_paws(pose: Joints, time: float, _effort: float) -> void:
	_brace(pose, time)
	var up := Poses.held(0.0, 1.5, time, 0.35) + Poses.held(2.0, 3.4, time, 0.35)
	_rub(pose, time, 1.0 - up)
	touch_head(pose, up, up, MOUTH)
	pose.nod = 0.1


# --- By the fire

## Towards it, `amount` goes up to 1.
static func _hold_out(pose: Joints, time: float, amount: float) -> void:
	pose.right_arm = lerpf(0.45, 0.42, amount)
	pose.left_arm = pose.right_arm
	pose.left_arm_swing = amount * (-1.1 + sin(time * 1.7) * 0.06)
	pose.right_arm_swing = amount * (-1.1 + sin(time * 1.7 + 0.8) * 0.06)
	pose.left_elbow = amount * 0.55
	pose.right_elbow = pose.left_elbow


static func _warms_paws(pose: Joints, time: float, _effort: float) -> void:
	_hold_out(pose, time, 1.0)
	pose.chest_lean = 0.1
	pose.lean = 0.03
	pose.squash = -0.02
	pose.nod = 0.02
	pose.shift = sin(time * 0.9) * 0.012


# Rubbed, and held out again
static func _rubs_warm(pose: Joints, time: float, _effort: float) -> void:
	var rubs := 1.0 - Poses.smooth(2.0, 2.5, time)
	_hold_out(pose, time, 1.0)
	if rubs > 0.0:
		_rub(pose, time, rubs)
	pose.chest_lean = 0.09


# One, and then the other
static func _warms_one_paw(pose: Joints, time: float, _effort: float) -> void:
	_hold_out(pose, time, 1.0)
	var other := Poses.smooth(2.0, 2.6, time)
	pose.right_arm_swing *= other
	pose.left_arm_swing *= 1.0 - other
	pose.right_elbow *= other
	pose.left_elbow *= 1.0 - other
	pose.chest_twist = lerpf(-0.16, 0.16, other)
	pose.chest_lean = 0.07
	pose.shift = lerpf(-0.015, 0.015, other)


# Sideways to it, as the rest is cold too
static func _warms_back(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 4.2, time, 0.6)
	pose.twist = much * 0.75
	pose.chest_twist = much * 0.3
	pose.head_turn = much * -0.25
	pose.right_arm_swing = 0.55 * much
	pose.left_arm_swing = pose.right_arm_swing
	pose.right_arm = 0.5
	pose.left_arm = pose.right_arm
	pose.chest_lean = much * 0.05
	pose.tilt = sin(time * 1.4) * 0.04 * much


# --- Sitting there

static func _sits(pose: Joints, time: float, _effort: float) -> void: Poses.sit(pose, time, 0.0)


# Swinging its feet
static func _swings_feet(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	pose.left_leg += sin(time * 4.0) * 0.14 - 0.18
	pose.right_leg += sin(time * 4.0 + PI) * 0.14 - 0.18
	pose.right_arm_swing = 0.4
	pose.left_arm_swing = pose.right_arm_swing
	pose.sway = sin(time * 2.0) * 0.025


# Leaning back on its paws
static func _leans_back(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	pose.lean = -0.2
	pose.right_leg = -1.3
	pose.left_leg = -1.3 + maxf(0.0, sin(time * 3.0)) * -0.12
	pose.right_arm = 0.55
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = 0.6
	pose.left_arm_swing = pose.right_arm_swing
	pose.nod = 0.08


# Humming along to something, paws in its lap
static func _hums_seated(pose: Joints, time: float, _effort: float) -> void:
	_lap(pose, time)
	pose.sway = sin(time * 2.1) * 0.06
	pose.tilt = sin(time * 2.1) * 0.1
	pose.tail_wag = sin(time * 2.1) * 0.3


static func _paws_on_knees(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	pose.lean = 0.05
	pose.right_arm = 0.42
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -1.1
	pose.left_arm_swing = pose.right_arm_swing
	pose.nod = -0.06


## With its paws in its lap.
static func _lap(pose: Joints, time: float) -> void:
	Poses.sit(pose, time, 0.0)
	pose.right_arm = 0.22
	pose.left_arm = pose.right_arm
	pose.right_arm_swing = -1.2
	pose.left_arm_swing = pose.right_arm_swing


# Hello, toes
static func _wiggles_feet(pose: Joints, time: float, _effort: float) -> void:
	_lap(pose, time)
	var much := Poses.held(0.2, 3.4, time, 0.3)
	pose.leg_spread = 0.3 + sin(time * 6.0) * 0.18 * much
	pose.left_leg -= much * 0.12
	pose.right_leg -= much * 0.12
	pose.look_nod = much * 0.2
	pose.lean = 0.02


# Pulled up, and rocking
static func _hugs_knees(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	var rock := sin(time * 1.9)
	pose.leg_spread = 0.08
	pose.left_leg = -1.85
	pose.right_leg = -1.85
	Arms.both(pose, Arms.AROUND_KNEES)
	pose.lean = 0.02 + rock * 0.06
	pose.nod = 0.05 - rock * 0.03


# Head in its paws, and somewhere else with its thoughts
static func _chin_in_paws(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	var up := Poses.smooth(0.0, 0.5, time)
	touch_head(pose, up, up, CHIN)
	pose.lean = 0.08
	pose.chest_lean = 0.1
	pose.nod = -0.08
	pose.tilt = sin(time * 1.1) * 0.09


# There's a lot of sky up there
static func _looks_up(pose: Joints, time: float, _effort: float) -> void:
	_leans_back(pose, time, 0.0)
	var up := Poses.held(0.2, 3.9, time, 0.6)
	pose.nod = 0.08 - up * 0.36
	pose.look_turn = sin(time * 1.1) * 0.22 * up


static func _stretches_seated(pose: Joints, time: float, _effort: float) -> void:
	_stretches(pose, time, 0.0)
	_seat(pose, time)


static func _scratches_seated(pose: Joints, time: float, _effort: float) -> void:
	_scratches(pose, time, 0.0)
	_seat(pose, time)


## Has the legs of someone who sits, whatever the rest does.
static func _seat(pose: Joints, _time: float) -> void:
	pose.rest = 1.0
	pose.right_leg = -1.55
	pose.left_leg = pose.right_leg
	pose.leg_spread = 0.3
	pose.lean = -0.06
	pose.twist = 0.0
	pose.shift = 0.0
	pose.sway *= 0.5
	pose.hop = 0.0
	pose.surge = 0.0


static func _yawns_seated(pose: Joints, time: float, _effort: float) -> void:
	_yawns(pose, time, 0.0)
	_seat(pose, time)


static func _rubs_eye_seated(pose: Joints, time: float, _effort: float) -> void:
	_rubs_eye(pose, time, 0.0)
	_seat(pose, time)


static func _nods_off_seated(pose: Joints, time: float, _effort: float) -> void:
	_nods_off(pose, time, 0.0)
	_seat(pose, time)


static func _basks_seated(pose: Joints, time: float, _effort: float) -> void:
	_leans_back(pose, time, 0.0)
	pose.nod = 0.08 - Poses.held(0.2, 3.9, time, 0.6) * 0.34
	pose.tilt = sin(time * 1.3) * 0.05


static func _fans_seated(pose: Joints, time: float, _effort: float) -> void:
	_fans(pose, time, 0.0)
	_seat(pose, time)


static func _wipes_brow_seated(pose: Joints, time: float, _effort: float) -> void:
	_wipes_brow(pose, time, 0.0)
	_seat(pose, time)


static func _huddles_seated(pose: Joints, time: float, _effort: float) -> void:
	_huddles(pose, time, 0.0)
	_seat(pose, time)


static func _covers_head_seated(pose: Joints, time: float, _effort: float) -> void:
	_covers_head(pose, time, 0.0)
	_seat(pose, time)


static func _feels_drops_seated(pose: Joints, time: float, _effort: float) -> void:
	_feels_drops(pose, time, 0.0)
	_seat(pose, time)


static func _shakes_head_seated(pose: Joints, time: float, _effort: float) -> void:
	_shakes_head(pose, time, 0.0)
	_seat(pose, time)


static func _scolds_seated(pose: Joints, time: float, _effort: float) -> void:
	_scolds(pose, time, 0.0)
	_seat(pose, time)


static func _squirms_seated(pose: Joints, time: float, _effort: float) -> void:
	_squirms(pose, time, 0.0)
	_seat(pose, time)


static func _catches_flake_seated(pose: Joints, time: float, _effort: float) -> void:
	_catches_flake(pose, time, 0.0)
	_seat(pose, time)


static func _brushes_off_seated(pose: Joints, time: float, _effort: float) -> void:
	_brushes_off(pose, time, 0.0)
	_seat(pose, time)


static func _shivers_seated(pose: Joints, time: float, _effort: float) -> void:
	_shivers(pose, time, 0.0)
	_seat(pose, time)


static func _hugs_itself_seated(pose: Joints, time: float, _effort: float) -> void:
	_hugs_itself(pose, time, 0.0)
	_seat(pose, time)


static func _holds_on_seated(pose: Joints, time: float, _effort: float) -> void:
	_holds_on(pose, time, 0.0)
	_seat(pose, time)


static func _shields_face_seated(pose: Joints, time: float, _effort: float) -> void:
	_shields_face(pose, time, 0.0)
	_seat(pose, time)


static func _breathes_on_paws_seated(pose: Joints, time: float, _effort: float) -> void:
	_breathes_on_paws(pose, time, 0.0)
	_seat(pose, time)


static func _warms_paws_seated(pose: Joints, time: float, _effort: float) -> void:
	_warms_paws(pose, time, 0.0)
	_seat(pose, time)
	pose.lean = 0.0


static func _rubs_warm_seated(pose: Joints, time: float, _effort: float) -> void:
	_rubs_warm(pose, time, 0.0)
	_seat(pose, time)


# Toes towards the fire
static func _warms_feet(pose: Joints, time: float, _effort: float) -> void:
	_leans_back(pose, time, 0.0)
	var wiggle := sin(time * 5.0) * Poses.held(0.4, 3.6, time, 0.4)
	pose.leg_spread = 0.22 + wiggle * 0.1
	pose.left_leg = -1.42 - maxf(0.0, wiggle) * 0.12
	pose.right_leg = -1.42 - maxf(0.0, -wiggle) * 0.12
