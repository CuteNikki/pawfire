class_name Pats
extends RefCounted
## How someone pats somebody who stands or sits: heads are far bigger than arms are long, so whoever gives it stands at the other's side,
## leans over with its own head out of the way and rests its paw at the side of the head or under a brim, and whoever gets it leans into
## that a little. Everything follows from where the two are, which is the same for everyone who sees them.

## Where its side is, in radians to its left from straight ahead.
const SIDE := 1.3
## The air between two heads, how much of it can go if a paw wouldn't get there, and between which distances to look for it, in metres.
const AIR := 0.07
const SPARE_AIR := 0.04
## How much more of it there has to be while they only stand there, as nobody stands entirely still.
const LOOKS_AROUND := 0.08
## And how much more for every metre that a brim is wider than a head, as that sways along.
const SWAYS := 0.5
const CLOSEST := 0.38
const FURTHEST := 1.25
const TRIES := 6
const CLOSE_ENOUGH := 0.004
## How long whoever gets it takes to bow and to come up again, in seconds.
const BOWS_FOR := 0.4
## How far it still bows while it turns around to give one back, as their heads would touch otherwise.
const BOWS_BACK := 0.85
## How fast the spot that a paw reaches for can move at most, in m/s, as brims end suddenly.
const PAW_SPEED := 1.1
## How far a paw gets from the joint of its arm, in metres, with the elbow still bent.
const REACH := 0.32
## And how close to that something is too close for it.
const TOO_CLOSE := 0.2
## From how far away on they stand closer to each other, and how far a head can be for a paw to rest on it.
const TOO_FAR := 0.3
const MOST_FAR := 0.34
## And how close, as nobody can pat what's right below them, in metres.
const LEAST_FAR := 0.185
const OUT_OF_REACH := 0.05
## How much further ahead than its middle the spot on top of the head is, towards the paw's own side.
const TOWARDS_PAW := 0.6
## How far up from one spot to the next one, as a part of the way there is.
const UP_A_LITTLE := 0.05
## How far up the joint of an arm goes when it reaches for something.
const SHRUGS := 0.03
## Whoever sits is this much lower than whoever stands, in metres.
const SITS_LOWER := 0.115

## Whoever gets it, `share` of the way there: leaning into the paw a little, on its feet or its seat as it was. Nothing of it changes its
## shape. Changes the pose. `angle` is where the other one is, to its left, and `far` how much of that lean it does, from 0 to 1.
static func bow(pose: Joints, angle: float, time: float, sits: bool, share: float, far := 1.0) -> void:
	for key: StringName in STRAIGHT: pose.set(key, lerpf(pose.get(key), 0.0, share))
	var bows := SITTING if sits else STANDING
	var ahead := cos(angle) * far
	var aside := -sin(angle) * far
	pose.lean += bows.x * ahead * share
	pose.sway += bows.x * aside * share
	pose.chest_lean += bows.y * ahead * share
	pose.chest_sway += bows.y * aside * share
	pose.nod = lerpf(pose.nod, bows.z * ahead, share)
	pose.tilt = lerpf(pose.tilt, bows.w * aside, share)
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

## How far it leans over at the hips, the chest and the neck, and how far it tilts its head to the side, in radians.
const STANDING := Vector4(0.1, 0.2, 0.05, 0.18)
const SITTING := Vector4(0.06, 0.22, 0.08, 0.15)
const STRAIGHT: Array[StringName] = [&"lean", &"sway", &"twist", &"chest_lean", &"chest_sway", &"chest_twist", &"shift", &"squash", &"look_nod", &"look_turn",
	&"head_turn", &"head_shift", &"head_ahead", &"surge", &"left_head", &"right_head", &"stretch", &"raised_stretch"]
## Those of a pose on its feet, whatever its arms did before.
const HANGING: Array[StringName] = [&"left_leg", &"right_leg", &"left_arm_swing", &"right_arm_swing", &"left_elbow_way", &"right_elbow_way"]


## Whoever gives it with its right paw, `share` of the way there. Changes the pose. `turned` is how far the other one is to its left.
## `closer` is how far it steps towards them for it, in metres, and `further` from 0 to 1 how far that shoulder goes ahead for those who are
## out of reach otherwise. `over` is how much more it leans over, in radians.
static func give(pose: Joints, turned: float, share: float, closer := 0.0, further := 0.0, over := 0.0) -> void:
	# Only once the other one is out of the way
	var steps := closer * smoothstep(0.35, 1.0, share)
	pose.surge += steps * cos(turned)
	pose.shift += steps * sin(turned)
	# Sideways its feet go along
	pose.loose = maxf(pose.loose, share * absf(sin(turned)))
	pose.squash = lerpf(pose.squash, 0.0, share)
	pose.hop = lerpf(pose.hop, TIPTOES, share)
	pose.twist = lerpf(pose.twist, turned + 0.17 + further * FURTHER.x, share)
	pose.chest_twist = lerpf(pose.chest_twist, 0.41 + further * FURTHER.y, share)
	# That shoulder up
	pose.chest_sway = lerpf(pose.chest_sway, -0.2, share)
	pose.sway = lerpf(pose.sway, -0.03, share)
	pose.lean = lerpf(pose.lean, 0.02 + over, share)
	pose.chest_lean = lerpf(pose.chest_lean, 0.1, share)
	# Its head stays behind, and looks at the other's face
	pose.head_turn = lerpf(pose.head_turn, -1.09 - further * FURTHER.z, share)
	pose.nod = lerpf(pose.nod, 0.095, share)
	pose.tilt = lerpf(pose.tilt, -0.17, share)
	pose.head_ahead = lerpf(pose.head_ahead, -0.05, share)
	pose.head_shift = lerpf(pose.head_shift, 0.045, share)
	for key: StringName in LOOKS: pose.set(key, lerpf(pose.get(key), 0.0, share))

## How much further it turns its hips and chest then, and its head the other way, in radians.
const FURTHER := Vector3(0.2, 0.4, 0.45)
const LOOKS: Array[StringName] = [&"look_turn", &"look_nod", &"look_tilt"]
## How far it's up on its toes, in metres.
const TIPTOES := 0.025


## The most it steps ahead or back for it, in metres.
const STEPS := 0.45
## How fast that changes once the other one pats it as well, in m/s.
const STEPS_AT := 0.5
## How far whoever gets it can move before it's over, in metres.
const GONE := 0.35
## How much of a bow's way nobody makes up for, in metres.
const STAYS_OFF := 0.02


## Which paw it takes: the one towards the other's face, where it's seen, or the one without a lamp. -1 for the left one.
static func side_of(angle: float, has_lamp: bool) -> int: return -1 if angle >= 0.0 and not has_lamp else 1


## Where to stand for it, the closer side first, as directions around whoever gets it. `from` is where the one who gives it comes from. With a
## lamp the side of the free paw is better.
static func sides(from: float, has_lamp: bool) -> Array[float]:
	var near := 1.0 if from >= 0.0 and not has_lamp else -1.0
	return [SIDE * near, SIDE * -near]


## Whether a paw gets to that head or hat from there. `higher` is by how much the other one is further up, in metres.
static func gets_there(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> bool:
	var far: float = _remember(&"reaches", _find_reach, angle, sits, hat, own_hat, higher)
	return far >= LEAST_FAR and far <= MOST_FAR


## Whether what's on that `face` would be in the head of whoever pats it from there, as a snorkel goes up along one side.
static func is_in_the_way(face: String, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> bool:
	if face not in CharacterShapes.info.outOfFaces: return false
	var side := -1.0 if angle < 0.0 else 1.0
	return _remember(StringName("%s in the way %d" % [face, side]), _find_in_the_way.bind(face, side), angle, sits, hat, own_hat, higher)


static func _find_in_the_way(angle: float, sits: bool, hat: String, own_hat: String, higher: float, face: String, side: float) -> bool:
	var both := _while_patting(angle * side, sits, further(angle, sits, hat, own_hat, higher))
	var head := Animal.head_of(both[0])
	head.origin.y += higher - (SITS_LOWER if sits else 0.0)
	var way := Vector3(sin(angle * side), 0.0, cos(angle * side))
	var own := Transform3D(Basis(Vector3.UP, angle * side + PI), way * apart(angle, sits, hat, own_hat, higher)) * Animal.head_of(both[1])
	var over := own.affine_inverse() * head
	var out: PackedFloat32Array = CharacterShapes.info.outOfFaces[face]
	for i in out.size():
		if out[i] <= 0.0: continue
		var on := Ways.way_of(i)
		var at := over * (CharacterShapes.on_head(on, hat) + on * out[i])
		if at.length() < CharacterShapes.on_head(at.normalized(), own_hat).length() + CLEAR: return true
	return false

## How much air there has to be for that, in metres.
const CLEAR := 0.01


static func _find_reach(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var both := _while_patting(angle, sits, further(angle, sits, hat, own_hat, higher))
	return _between_arm_and_head(both, angle >= 0.0, angle, sits, hat, higher, apart(angle, sits, hat, own_hat, higher))


## How far its shoulder has to go ahead for that, from 0 to 1.
static func further(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return _remember(&"further", _find_further, angle, sits, hat, own_hat, higher)


static func _find_further(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var both := _while_patting(angle, sits)
	var far := _closest(both, angle >= 0.0, angle, sits, hat, own_hat, higher)
	return clampf((_between_arm_and_head(both, angle >= 0.0, angle, sits, hat, higher, far) - TOO_FAR) / OUT_OF_REACH, 0.0, 1.0)


## How far it is from the joint of that arm to the closest spot on the head or hat, in metres, with the two so far `apart_`.
static func _between_arm_and_head(both: Array[Joints], is_left: bool, angle: float, sits: bool, hat: String, higher: float, apart_: float) -> float:
	var shoulder := _shoulder(both, is_left, angle, sits, higher, apart_)
	return _spot_of(both, is_left, angle, sits, hat, higher, apart_).distance_to(shoulder)


static func _spot_of(both: Array[Joints], is_left: bool, angle: float, sits: bool, hat: String, higher: float, apart_: float) -> Vector3:
	var way := Vector3(sin(angle), 0.0, cos(angle))
	return _best_spot(hat, _outline(hat, Animal.head_of(both[0]).basis.inverse() * way), _shoulder(both, is_left, angle, sits, higher, apart_))


## The joint of that arm, seen from the head.
static func _shoulder(both: Array[Joints], is_left: bool, angle: float, sits: bool, higher: float, apart_: float) -> Vector3:
	var way := Vector3(sin(angle), 0.0, cos(angle))
	var head := Animal.head_of(both[0])
	head.origin.y += higher - (SITS_LOWER if sits else 0.0)
	var chest := Transform3D(Basis(Vector3.UP, angle + PI), way * apart_) * Animal.chest_of(both[1])
	return head.affine_inverse() * chest * ((Animal.LEFT_SHOULDER if is_left else Animal.RIGHT_SHOULDER) + Vector3.UP * SHRUGS)


## As far up as a paw gets, which rests on the side of the head or under the brim, or else what's closest.
static func _best_spot(hat: String, outline: PackedVector3Array, shoulder: Vector3) -> Vector3:
	var aim := (Vector3.UP + Vector3(shoulder.x, 0.0, shoulder.z).normalized() * TOWARDS_PAW).normalized()
	var highest := -INF
	var least := INF
	var best := Vector3.ZERO
	var closest := Vector3.ZERO
	for spot in outline:
		var far := spot.distance_squared_to(shoulder)
		if far < least:
			least = far
			closest = spot
		var high := spot.normalized().dot(aim)
		if far > REACH * REACH or far < TOO_CLOSE * TOO_CLOSE or high <= highest: continue
		highest = high
		best = spot
	if not best: return closest
	# Those spots are a little apart
	var from := best.normalized()
	for time in TRIES:
		var spot := CharacterShapes.on_head(from.slerp(aim, UP_A_LITTLE).normalized(), hat)
		if spot.distance_to(shoulder) > REACH: break
		best = spot
		from = best.normalized()
	return best


## How much closer a head gets by bowing, in metres, but for a little, as heads are rounder there.
static func bows_by(angle: float, sits: bool) -> float:
	var got := Joints.new()
	bow(got, angle, 0.0, sits, 1.0)
	return (Animal.head_of(got).origin - Animal.head_of(Joints.new()).origin).dot(Vector3(sin(angle), 0.0, cos(angle))) - STAYS_OFF


## Where that spot is on a head that's only bowed so far, as `up` from 0 to 1 says.
static func upright(spot: Vector3, angle: float, sits: bool, up: float) -> Vector3:
	var got := Joints.new()
	bow(got, angle, 0.0, sits, 1.0)
	return Quaternion.IDENTITY.slerp(Animal.head_of(got).basis.get_rotation_quaternion(), up) * spot


## Where on the head that is, as a direction from its middle. It stays there, however the head moves.
static func spot_on(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> Vector3:
	var spot: Vector3 = _remember(&"spot", _find_spot, angle, sits, hat, own_hat, higher)
	return spot if angle >= 0.0 else Vector3(-spot.x, spot.y, spot.z)


static func _find_spot(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> Vector3:
	var both := _while_patting(angle, sits, further(angle, sits, hat, own_hat, higher))
	return _spot_of(both, angle >= 0.0, angle, sits, hat, higher, apart(angle, sits, hat, own_hat, higher)).normalized()


## The poses of whoever gets it and whoever gives it.
static func _while_patting(angle: float, sits: bool, further_ := 0.0) -> Array[Joints]:
	var got := Joints.new()
	bow(got, angle, 0.0, sits, 1.0)
	var given := Joints.new()
	give(given, 0.0, 1.0, 0.0, further_)
	if angle >= 0.0: given.mirror()
	return [got, given]


## How far apart they are while it pats, in metres, so that there's air between their heads and hats, but less of it if the paw wouldn't
## get there. `higher` is by how much the other one is further up.
static func apart(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return _remember(&"apart", _find_apart, angle, sits, hat, own_hat, higher)


static func _find_apart(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return _closest(_while_patting(angle, sits, further(angle, sits, hat, own_hat, higher)), angle >= 0.0, angle, sits, hat, own_hat, higher)


static func _closest(both: Array[Joints], is_left: bool, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var far := _between(both[0], both[1], angle, sits, hat, own_hat, higher)
	return far - clampf(_between_arm_and_head(both, is_left, angle, sits, hat, higher, far) - TOO_FAR, 0.0, SPARE_AIR)


## How far apart two have to stay for the swim rings they wear, in metres.
static func beside_rings(one: Animal, other: Animal) -> float: return BESIDE_RINGS[int(one.has_floatie) + int(other.has_floatie)]

const BESIDE_RINGS: Array[float] = [0.0, 0.54, 0.68]
## How far apart two who pat each other are at least when one or both of them wear something like glasses, in metres. Brims keep those apart.
static func beside_glasses(one: Animal, other: Animal, higher: float) -> float:
	var room := BESIDE_GLASSES[int(CharacterShapes.is_out_ahead(one.look)) + int(CharacterShapes.is_out_ahead(other.look))]
	return apart_from_each_other("none", "none", higher) + room if room else 0.0

## How much further apart than without it.
const BESIDE_GLASSES: Array[float] = [0.0, 0.01, 0.09]
## How much further two who pat each other lean over then, in radians, as there are two rings between them.
static func over_rings(least: float) -> float: return OVER_RINGS if least == BESIDE_RINGS[2] else 0.0

const OVER_RINGS := 0.12


## The same for two who pat each other. Nobody bows then: both lean over to the same side, with their heads past each other. `least` is how
## far apart they have to stay.
static func apart_from_each_other(hat: String, own_hat: String, higher: float, least := 0.0) -> float:
	return maxf(least, _remember(StringName("each other from %.2f" % least), _find_apart_from_each_other.bind(least), 0.0, false, hat, own_hat, higher))


static func spot_on_each_other(is_left: bool, hat: String, own_hat: String, higher: float, least := 0.0) -> Vector3:
	var what := StringName("spot on each other from %.2f" % least)
	var spot: Vector3 = _remember(what, _find_spot_on_each_other.bind(least), 0.0, false, hat, own_hat, higher)
	return Vector3(-spot.x, spot.y, spot.z) if is_left else spot


static func _find_spot_on_each_other(angle: float, sits: bool, hat: String, own_hat: String, higher: float, least: float) -> Vector3:
	return _spot_of(_while_patting_each_other(least), false, angle, sits, hat, higher, apart_from_each_other(hat, own_hat, higher, least)).normalized()


static func _while_patting_each_other(least: float) -> Array[Joints]:
	var both: Array[Joints] = [Joints.new(), Joints.new()]
	for one in both: give(one, 0.0, 1.0, 0.0, 0.0, over_rings(least))
	return both


static func _find_apart_from_each_other(angle: float, sits: bool, hat: String, own_hat: String, higher: float, least: float) -> float:
	return _closest(_while_patting_each_other(least), false, angle, sits, hat, own_hat, higher)


## The same for where they stand before and after it, when both have their heads up. From there it takes a step closer.
static func stands(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	return _remember(&"stands", _find_stands, angle, sits, hat, own_hat, higher)


static func _find_stands(angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var got := Joints.new()
	bow(got, angle, 0.0, sits, 1.0)
	# The bow begins first and ends last
	var around := maxf(_between(Joints.new(), Joints.new(), angle, sits, hat, own_hat, higher) + LOOKS_AROUND + (wider(hat) + wider(own_hat)) * SWAYS, _between(got, Joints.new(), angle, sits, hat, own_hat, higher))
	return maxf(around, apart(angle, sits, hat, own_hat, higher))


## How far apart two who are about to hug stand, facing each other, with room for what's on their faces.
static func stands_to_hug(one: Animal, other: Animal) -> float:
	var wearing := int(CharacterShapes.is_out_ahead(one.look)) + int(CharacterShapes.is_out_ahead(other.look))
	return stands(0.0, false, CharacterShapes.hat_on(other.look), CharacterShapes.hat_on(one.look), 0.0) + BEFORE_FACES * wearing

const BEFORE_FACES := 0.06


static func _between(got: Joints, given: Joints, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> float:
	var head := Animal.head_of(got)
	head.origin.y += higher - (SITS_LOWER if sits else 0.0)
	var own := Transform3D(Basis(Vector3.UP, angle + PI), Vector3.ZERO) * Animal.head_of(given)
	var way := Vector3(sin(angle), 0.0, cos(angle))
	# Only the half of it that's towards the other one
	var outline := _outline(hat, head.basis.inverse() * way)
	# A brim gets into the way with its edge, which no spot of the other head may be close to
	var brim := _outline(own_hat, own.basis.inverse() * -way) if wider(own_hat) > wider(hat) else PackedVector3Array()
	# Closer by the air there is, until that's right. Nothing can get into the way sooner than that.
	var far := FURTHEST
	for time in TRIES:
		var own_place := own.translated(way * far)
		var over := (_air(own_place, brim, head, hat) if brim else _air(head, outline, own_place, own_hat)) - AIR
		far = maxf(CLOSEST, far - over)
		if absf(over) < CLOSE_ENOUGH: break
	return far


## Finds something out about two of them only once. A few centimetres of height or a few degrees make no difference to where they stand.
static func _remember(what: StringName, find: Callable, angle: float, sits: bool, hat: String, own_hat: String, higher: float) -> Variant:
	var turn := roundi(absf(angle) / SAME_ANGLE)
	var up := roundi(higher / SAME_HEIGHT)
	var key := "%s %s %s %d %d %s" % [what, hat, own_hat, turn, up, sits]
	if key not in _known:
		if _known.size() >= MOST_KNOWN: _known.clear()
		_known[key] = find.call(turn * SAME_ANGLE, sits, hat, own_hat, up * SAME_HEIGHT)
	return _known[key]

static var _known: Dictionary[String, Variant] = {}
const MOST_KNOWN := 2000
const SAME_ANGLE := 0.05
const SAME_HEIGHT := 0.03


## How far a hat goes out further than a head, in metres.
static func wider(hat: String) -> float: return _width(hat) - _width("none")


static func _width(hat: String) -> float:
	var out := 0.0
	for spot in _outline(hat): out = maxf(out, Vector2(spot.x, spot.z).length())
	return out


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
