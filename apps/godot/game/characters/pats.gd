class_name Pats
extends RefCounted
## How someone pats somebody who stands or sits: heads are far bigger than arms are long, so whoever gets the pat ducks and leans into the
## paw, and whoever gives it stands on its toes at the other's side or a little beside its face, with its own head out of the way. Everything
## follows from where the two are, which is the same for everyone who sees them.

## Around whoever gets it, in radians to its left from straight ahead: beside its face, and at its side.
const AHEAD := 0.5
const ASIDE := 1.42
## Coming from within this, it's ahead of them.
const FROM_AHEAD := 0.9
## The air between two heads, and between which distances to look for it, in metres.
const AIR := 0.07
## How much more of it there has to be while they only stand there, as nobody stands entirely still.
const LOOKS_AROUND := 0.08
const CLOSEST := 0.38
const FURTHEST := 1.25
const TRIES := 7
const MUCH_FURTHER := 0.18
## How long whoever gets it takes to duck and to come up again, in seconds.
const DUCKS_FOR := 0.4
## How fast the spot that a paw reaches for can move at most, in m/s, as brims end suddenly.
const PAW_SPEED := 1.1
## How far a paw gets from the joint of its arm, in metres, with the elbow still bent.
const REACH := 0.31
## How much further ahead than its middle the spot on top of the head is, towards the paw's own side.
const TOWARDS_PAW := 0.35
## How far up the joint of an arm goes when it reaches for something.
const SHRUGS := 0.03
## Whoever sits is this much lower than whoever stands, in metres.
const SITS_LOWER := 0.115

## Where whoever gives it is around the other: 0 beside its face, 1 at its side or further around.
static func _aside(angle: float) -> float: return smoothstep(AHEAD, ASIDE, absf(angle))


## Whoever gets it, `share` of the way down. Changes the pose. `angle` is where the other one is, to its left.
static func duck(pose: Joints, angle: float, time: float, sits: bool, share: float) -> void:
	for key: StringName in STRAIGHT: pose.set(key, lerpf(pose.get(key), 0.0, share))
	pose.squash = lerpf(pose.squash, -0.22 if sits else -0.24, share)
	pose.nod = lerpf(pose.nod, cos(angle) * 0.1, share)
	pose.tilt = lerpf(pose.tilt, sin(angle) * -0.24, share)
	# Rubbing it against that paw
	pose.look_tilt = lerpf(pose.look_tilt, sin(time * 8.0) * 0.05, share)
	if sits: return
	pose.tail_lift = lerpf(pose.tail_lift, 0.34, share)
	pose.tail_curl = lerpf(pose.tail_curl, -0.5, share)
	pose.tail_shake = maxf(pose.tail_shake, 0.03 * share)
	pose.hop = lerpf(pose.hop, -0.09, share)
	pose.leg_spread = lerpf(pose.leg_spread, 0.25, share)
	for key: StringName in HANGING: pose.set(key, lerpf(pose.get(key), 0.0, share))
	pose.left_arm = lerpf(pose.left_arm, 0.55, share)
	pose.right_arm = lerpf(pose.right_arm, 0.55, share)
	pose.left_elbow = lerpf(pose.left_elbow, 0.7, share)
	pose.right_elbow = lerpf(pose.right_elbow, 0.7, share)

const STRAIGHT: Array[StringName] = [&"lean", &"sway", &"twist", &"chest_lean", &"chest_sway", &"chest_twist", &"shift", &"look_nod", &"look_turn", &"head_turn", &"head_shift",
	&"head_ahead", &"surge", &"left_head", &"right_head", &"stretch", &"raised_stretch"]
## Those of a pose on its feet, whatever its arms did before.
const HANGING: Array[StringName] = [&"left_leg", &"right_leg", &"left_arm_swing", &"right_arm_swing", &"left_elbow_way", &"right_elbow_way"]


## Whoever gives it with its right paw, `share` of the way there. Changes the pose. `turned` is how far the other one is to its left.
## `closer` is how far it steps towards them for it, in metres.
static func give(pose: Joints, angle: float, turned: float, share: float, sits := false, closer := 0.0) -> void:
	var aside := _aside(angle)
	# Only once the other one is out of the way
	var steps := closer * smoothstep(0.35, 1.0, share)
	pose.surge += steps * cos(turned)
	pose.shift += steps * sin(turned)
	pose.loose = maxf(pose.loose, share)
	pose.hop += (0.13 if sits else 0.09) * share
	pose.squash += 0.1 * share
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


## The most it steps ahead or back for it, in metres.
const STEPS := 0.45


## Which paw it takes: the one towards the other's face, where it's seen, or the one without a lamp. -1 for the left one.
static func side_of(angle: float, has_lamp: bool) -> int: return -1 if angle >= 0.0 and not has_lamp else 1


## Where to stand for it, the best one first, as directions around whoever gets it. `from` is where the one who gives it comes from, and
## the last one is right there. Heads of those who sit are further up than of those who duck, so that's best done from the side.
## Neither is it done from where a hat keeps them much further apart. With a lamp it's better on the side of the free paw.
static func ways_around(from: float, sits: bool, hat: String, own_hat: String, has_lamp: bool) -> Array[float]:
	var near := 1.0 if from >= 0.0 and not has_lamp else -1.0
	var ahead: Array[float] = [AHEAD * near, AHEAD * -near]
	var aside: Array[float] = [ASIDE * near, ASIDE * -near]
	var further := apart(aside[0], sits, hat, own_hat, 0.0) - apart(ahead[0], sits, hat, own_hat, 0.0)
	var is_ahead := further > MUCH_FURTHER or (not sits and absf(from) < FROM_AHEAD)
	var all: Array[float] = ahead + aside if is_ahead else aside + ahead
	all.append(from)
	return all


## How far apart they are while it pats, in metres, so that there's air between their heads and hats. `higher` is by how much the other one is
## further up.
static func apart(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var got := Joints.new()
	duck(got, angle, 0.0, sits, 1.0)
	var given := Joints.new()
	give(given, angle, 0.0, 1.0, sits)
	if angle >= 0.0: given.mirror()
	return _between(got, given, angle, sits, hat, own_hat, higher)


## The same for where they stand before and after it, when both have their heads up. From there it takes a step closer.
static func stands(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return maxf(_between(Joints.new(), Joints.new(), angle, sits, hat, own_hat, higher) + LOOKS_AROUND, apart(angle, sits, hat, own_hat, higher))


static func _between(got: Joints, given: Joints, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var head := Animal.head_of(got)
	head.origin.y += higher - (SITS_LOWER if sits else 0.0)
	var own := Transform3D(Basis(Vector3.UP, angle + PI), Vector3.ZERO) * Animal.head_of(given)
	var way := Vector3(sin(angle), 0.0, cos(angle))
	var near := CLOSEST
	var far := FURTHEST
	# Only the half of it that's towards the other one
	var outline := _outline(hat, head.basis.inverse() * way)
	for time in TRIES:
		var middle := (near + far) / 2.0
		if _air(head, outline, own.translated(way * middle), own_hat) < AIR: near = middle
		else: far = middle
	return far


static func _outline(hat: String, towards := Vector3.ZERO) -> PackedVector3Array:
	var outline := PackedVector3Array()
	var crown: PackedFloat32Array = CharacterShapes.info.crowns[hat]
	for i in Ways.CELLS * Ways.CELLS:
		var way := Ways.way_of(i)
		if way.dot(towards) >= 0.0: outline.append(way * crown[i])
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
