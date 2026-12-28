class_name Pats
extends RefCounted
## How someone pats somebody who stands or sits: heads are far bigger than arms are long, so whoever gets the pat bows to the paw, and
## whoever gives it stands on its toes at the other's side or a little beside its face, with its own head out of the way. Everything
## follows from where the two are, which is the same for everyone who sees them.

## Around whoever gets it, in radians to its left from straight ahead: beside its face, and at its side.
const AHEAD := 0.85
const ASIDE := 1.42
## Coming from within this, it's ahead of them.
const FROM_AHEAD := 0.9
## The air between two heads, how much of it can go if a paw wouldn't get there, and between which distances to look for it, in metres.
const AIR := 0.07
const SPARE_AIR := 0.04
## How much more of it there has to be while they only stand there, as nobody stands entirely still.
const LOOKS_AROUND := 0.08
const CLOSEST := 0.38
const FURTHEST := 1.25
const TRIES := 6
const CLOSE_ENOUGH := 0.004
## How long whoever gets it takes to bow and to come up again, in seconds.
const BOWS_FOR := 0.4
## How fast the spot that a paw reaches for can move at most, in m/s, as brims end suddenly.
const PAW_SPEED := 1.1
## How far a paw gets from the joint of its arm, in metres, with the elbow still bent.
const REACH := 0.3
## From how far away on it's better done from somewhere else, if that's so much closer.
const TOO_FAR := 0.3
const MUCH_CLOSER := 0.03
## How much further ahead than its middle the spot on top of the head is, towards the paw's own side.
const TOWARDS_PAW := 0.6
## How far up the joint of an arm goes when it reaches for something.
const SHRUGS := 0.03
## Whoever sits is this much lower than whoever stands, in metres.
const SITS_LOWER := 0.115

## Where whoever gives it is around the other: 0 beside its face, 1 at its side or further around.
static func _aside(angle: float) -> float: return smoothstep(AHEAD, ASIDE, absf(angle))


## Whoever gets it, `share` of the way there: bowed to the other one at the hips, the chest and the neck, so that the top of its head is
## where a paw gets. Nothing of it changes its shape. Changes the pose. `angle` is where the other one is, to its left,
## and `higher` by how much that one is further down, in metres.
static func bow(pose: Joints, angle: float, time: float, sits: bool, share: float, higher := 0.0) -> void:
	for key: StringName in STRAIGHT: pose.set(key, lerpf(pose.get(key), 0.0, share))
	var bows := (SITTING if sits else STANDING) * (1.0 + clampf(higher, -LOWEST, HIGHEST) * DEEPER)
	var ahead := cos(angle)
	var aside := -sin(angle)
	pose.lean += bows.x * ahead * share
	pose.sway += bows.x * aside * share
	pose.chest_lean += bows.y * ahead * share
	pose.chest_sway += bows.y * aside * share
	pose.nod = lerpf(pose.nod, bows.z * ahead, share)
	pose.tilt = lerpf(pose.tilt, TILTS * aside, share)
	# Rubbing it against that paw
	pose.look_tilt = lerpf(pose.look_tilt, sin(time * 8.0) * 0.05, share)
	if sits: return
	pose.tail_lift = lerpf(pose.tail_lift, 0.34, share)
	pose.tail_curl = lerpf(pose.tail_curl, -0.5, share)
	pose.tail_shake = maxf(pose.tail_shake, 0.03 * share)
	pose.hop = lerpf(pose.hop, 0.0, share)
	pose.leg_spread = lerpf(pose.leg_spread, 0.12, share)
	for key: StringName in HANGING: pose.set(key, lerpf(pose.get(key), 0.0, share))
	pose.left_arm = lerpf(pose.left_arm, 0.55, share)
	pose.right_arm = lerpf(pose.right_arm, 0.55, share)
	pose.left_elbow = lerpf(pose.left_elbow, 0.7, share)
	pose.right_elbow = lerpf(pose.right_elbow, 0.7, share)

## How far it bows at the hips, the chest and the neck, on its feet and on its seat, and how far it tilts its head to the side, in radians.
const STANDING := Vector3(0.26, 0.42, 0.05)
const SITTING := Vector3(0.06, 0.45, 0.08)
const TILTS := 0.24
## How much deeper it bows for each metre the other one is further down, up to how many of them, and up to how many it bows less for one
## who is further up.
const DEEPER := 1.2
const HIGHEST := 0.6
const LOWEST := 0.45
const STRAIGHT: Array[StringName] = [&"lean", &"sway", &"twist", &"chest_lean", &"chest_sway", &"chest_twist", &"shift", &"squash", &"look_nod", &"look_turn",
	&"head_turn", &"head_shift", &"head_ahead", &"surge", &"left_head", &"right_head", &"stretch", &"raised_stretch"]
## Those of a pose on its feet, whatever its arms did before.
const HANGING: Array[StringName] = [&"left_leg", &"right_leg", &"left_arm_swing", &"right_arm_swing", &"left_elbow_way", &"right_elbow_way"]


## Whoever gives it with its right paw, `share` of the way there. Changes the pose. `turned` is how far the other one is to its left.
## `closer` is how far it steps towards them for it, in metres.
static func give(pose: Joints, angle: float, turned: float, share: float, closer := 0.0) -> void:
	var aside := _aside(angle)
	# Only once the other one is out of the way
	var steps := closer * smoothstep(0.35, 1.0, share)
	pose.surge += steps * cos(turned)
	pose.shift += steps * sin(turned)
	# Sideways its feet go along
	pose.loose = maxf(pose.loose, share * absf(sin(turned)))
	pose.squash = lerpf(pose.squash, 0.0, share)
	pose.hop = lerpf(pose.hop, TIPTOES, share)
	pose.twist = lerpf(pose.twist, turned + lerpf(0.35, 0.15, aside), share)
	pose.chest_twist = lerpf(pose.chest_twist, lerpf(0.5, 0.4, aside), share)
	# That shoulder up
	pose.chest_sway = lerpf(pose.chest_sway, -0.2, share)
	pose.sway = lerpf(pose.sway, -0.03, share)
	pose.lean = lerpf(pose.lean, 0.02, share)
	pose.chest_lean = lerpf(pose.chest_lean, 0.1, share)
	# Its head stays behind, and looks at the other's face
	pose.head_turn = lerpf(pose.head_turn, lerpf(-0.65, -1.15, aside), share)
	pose.nod = lerpf(pose.nod, lerpf(0.05, 0.1, aside), share)
	pose.tilt = lerpf(pose.tilt, lerpf(-0.3, -0.15, aside), share)
	pose.head_ahead = lerpf(pose.head_ahead, -0.05, share)
	pose.head_shift = lerpf(pose.head_shift, 0.045, share)
	for key: StringName in LOOKS: pose.set(key, lerpf(pose.get(key), 0.0, share))

const LOOKS: Array[StringName] = [&"look_turn", &"look_nod", &"look_tilt"]
## How far it's up on its toes, in metres.
const TIPTOES := 0.025


## The most it steps ahead or back for it, in metres.
const STEPS := 0.45
## How fast that changes once the other one pats it as well, in m/s.
const STEPS_AT := 0.8
## How far whoever was first to stop bows for the rest of it, from 0 to 1.
const BACK_ALREADY := 0.3


## Which paw it takes: the one towards the other's face, where it's seen, or the one without a lamp. -1 for the left one.
static func side_of(angle: float, has_lamp: bool) -> int: return -1 if angle >= 0.0 and not has_lamp else 1


## Where to stand for it, the best one first, as directions around whoever gets it. `from` is where the one who gives it comes from, and
## the last one is right there. Heads of those who sit are further up than of those who duck, so that's best done from the side.
## Neither is it done from where a hat keeps them so far apart that no paw gets there. With a lamp it's better on the side of the free paw.
static func ways_around(from: float, sits: bool, hat: String, own_hat: String, has_lamp: bool) -> Array[float]:
	var near := 1.0 if from >= 0.0 and not has_lamp else -1.0
	var ahead: Array[float] = [AHEAD * near, AHEAD * -near]
	var aside: Array[float] = [ASIDE * near, ASIDE * -near]
	var is_ahead := (not sits and absf(from) < FROM_AHEAD) or _is_out_of_reach(aside[0], ahead[0], sits, hat, own_hat)
	var all: Array[float] = ahead + aside if is_ahead else aside + ahead
	all.append(from)
	return all


static func _is_out_of_reach(angle: float, other: float, sits: bool, hat: String, own_hat: String) -> bool:
	var far := _reaches(angle, sits, hat, own_hat)
	return far > TOO_FAR + MUCH_CLOSER and _reaches(other, sits, hat, own_hat) < far - MUCH_CLOSER


## How far it is from the arm's joint to the closest spot on that head or hat while it pats, in metres, with the two so far `apart_`.
static func _reaches(angle: float, sits: bool, hat: String, own_hat: String, higher := 0.0, apart_ := apart(angle, sits, hat, own_hat, higher)) -> float:
	return _between_arm_and_head(_while_patting(angle, sits, higher), angle >= 0.0, angle, sits, hat, higher, apart_)


static func _between_arm_and_head(both: Array[Joints], is_left: bool, angle: float, sits: bool, hat: String, higher: float, apart_: float) -> float:
	var way := Vector3(sin(angle), 0.0, cos(angle))
	var head := Animal.head_of(both[0])
	head.origin.y += higher - (SITS_LOWER if sits else 0.0)
	var chest := Transform3D(Basis(Vector3.UP, angle + PI), way * apart_) * Animal.chest_of(both[1])
	var shoulder := head.affine_inverse() * chest * ((Animal.LEFT_SHOULDER if is_left else Animal.RIGHT_SHOULDER) + Vector3.UP * SHRUGS)
	var least := INF
	for spot in _outline(hat, head.basis.inverse() * way): least = minf(least, spot.distance_squared_to(shoulder))
	return sqrt(least)


## The poses of whoever gets it and whoever gives it.
static func _while_patting(angle: float, sits: bool, higher := 0.0) -> Array[Joints]:
	var got := Joints.new()
	bow(got, angle, 0.0, sits, 1.0, higher)
	var given := Joints.new()
	give(given, angle, 0.0, 1.0)
	if angle >= 0.0: given.mirror()
	return [got, given]


## How far apart they are while it pats, in metres, so that there's air between their heads and hats, but less of it if the paw wouldn't
## get there. `higher` is by how much the other one is further up.
static func apart(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return _remember(&"apart", _find_apart, angle, sits, hat, own_hat, higher)


static func _find_apart(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var both := _while_patting(angle, sits, higher)
	var far := _between(both[0], both[1], angle, sits, hat, own_hat, higher)
	return far - clampf(_reaches(angle, sits, hat, own_hat, higher, far) - TOO_FAR, 0.0, SPARE_AIR)


## The same for two who pat each other. Nobody bows then: both lean over to the same side, with their heads past each other.
static func apart_from_each_other(hat: String, own_hat: String, higher: float) -> float:
	return _remember(&"each other", _find_apart_from_each_other, 0.0, false, hat, own_hat, higher)


static func _find_apart_from_each_other(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var both: Array[Joints] = [Joints.new(), Joints.new()]
	for one in both: give(one, angle, 0.0, 1.0)
	var far := _between(both[0], both[1], angle, sits, hat, own_hat, higher)
	return far - clampf(_between_arm_and_head(both, false, angle, sits, hat, higher, far) - TOO_FAR, 0.0, SPARE_AIR)


## The same for where they stand before and after it, when both have their heads up. From there it takes a step closer.
static func stands(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return _remember(&"stands", _find_stands, angle, sits, hat, own_hat, higher)


static func _find_stands(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var got := Joints.new()
	bow(got, angle, 0.0, sits, 1.0, higher)
	# The bow begins first and ends last
	var around := maxf(_between(Joints.new(), Joints.new(), angle, sits, hat, own_hat, higher) + LOOKS_AROUND, _between(got, Joints.new(), angle, sits, hat, own_hat, higher))
	return maxf(around, apart(angle, sits, hat, own_hat, higher))


static func _between(got: Joints, given: Joints, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var head := Animal.head_of(got)
	head.origin.y += higher - (SITS_LOWER if sits else 0.0)
	var own := Transform3D(Basis(Vector3.UP, angle + PI), Vector3.ZERO) * Animal.head_of(given)
	var way := Vector3(sin(angle), 0.0, cos(angle))
	# Only the half of it that's towards the other one
	var outline := _outline(hat, head.basis.inverse() * way)
	# Closer by the air there is, until that's right. Nothing can get into the way sooner than that.
	var far := FURTHEST
	for time in TRIES:
		var over := _air(head, outline, own.translated(way * far), own_hat) - AIR
		far = maxf(CLOSEST, far - over)
		if absf(over) < CLOSE_ENOUGH: break
	return far


## Finds something out about two of them only once. A few centimetres of height or a few degrees make no difference to where they stand.
static func _remember(what: StringName, find: Callable, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var turn := roundi(absf(angle) / SAME_ANGLE)
	var up := roundi(higher / SAME_HEIGHT)
	var key := "%s %s %s %d %d %s" % [what, hat, own_hat, turn, up, sits]
	if key not in _known:
		if _known.size() >= MOST_KNOWN: _known.clear()
		_known[key] = find.call(turn * SAME_ANGLE, sits, hat, own_hat, up * SAME_HEIGHT)
	return _known[key]

static var _known: Dictionary[String, float] = {}
const MOST_KNOWN := 2000
const SAME_ANGLE := 0.05
const SAME_HEIGHT := 0.03


## Where a head with a hat ends, seen from its middle, on the half of it that's `towards` something.
static func _outline(hat: String, towards := Vector3.ZERO) -> PackedVector3Array:
	if hat not in _outlines: _outlines[hat] = _find_outline(hat)
	if not towards: return _outlines[hat]
	var half := PackedVector3Array()
	for spot in _outlines[hat]: if spot.dot(towards) >= 0.0: half.append(spot)
	return half

static var _outlines: Dictionary[String, PackedVector3Array] = {}


## Of every four spots next to each other the one that's furthest out, as that's the one that gets into something.
static func _find_outline(hat: String) -> PackedVector3Array:
	var outline := PackedVector3Array()
	var crown: PackedFloat32Array = CharacterShapes.info.crowns[hat]
	for z in range(0, Ways.CELLS, 2): for x in range(0, Ways.CELLS, 2):
		var best := z * Ways.CELLS + x
		for other: int in [best + 1, best + Ways.CELLS, best + Ways.CELLS + 1]: if crown[other] > crown[best]: best = other
		outline.append(Ways.way_of(best) * crown[best])
	return outline


## How much air there is between two heads with what's on them, in metres, and below 0 how far one is in the other.
static func air(one: Transform3D, hat: String, other: Transform3D, others_hat: String) -> float: return _air(one, _outline(hat), other, others_hat)


static func _air(one: Transform3D, outline: PackedVector3Array, other: Transform3D, others_hat: String) -> float:
	var least := INF
	var over := other.affine_inverse() * one
	for spot in outline:
		var at := over * spot
		least = minf(least, at.length() - CharacterShapes.on_head(at.normalized(), others_hat).length())
	return least
