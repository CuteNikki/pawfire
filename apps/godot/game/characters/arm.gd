class_name Arm
extends RefCounted
## One arm of a character, seen from its chest. In each frame it goes from where the pose has it to where it can be:
##
##   arm.follow(...)                             # what the pose says
##   arm.hang(...)                               # folded at its elbow, and beside the body
##   arm.touch_head(...), hold(...), put(...)    # what its paw is on
##   arm.keep_pace(...), pass_head()             # not too fast, and not through its own head
##   arm.lift_over_ring(...), keep_length()      # not through a swim ring, and never longer than an arm
##   arm.show(...)

## Where its joint is when it's made, how long it is, where the paw begins, and how far it is from the middle of a paw to where it touches
## something, in metres.
const AT := Vector3(0.112, 0.425, 0)
const LEFT_SHOULDER := AT - Trunk.CHEST_AT
const RIGHT_SHOULDER := Vector3(-0.112, 0.095, 0)
const LENGTH := 0.2
const WRIST := -0.12
const WRIST_TO_PAW := LENGTH + WRIST
const PAW := 0.07
## How far down the paw it holds something, from its middle at 0 to where it ends at 1.
const GRIPPED := 0.7
## Never longer than that from its shoulder over its elbow to the middle of its paw, in metres, whatever it does: a fourth more than it
## is, which nobody notices. Much longer ones look like hoses. A paw gets so far away from its shoulder with an elbow left to be seen.
const LONGEST := 0.255
const EASY_CHORD := 0.205
const LENGTH_TRIES := 6
const LONGEST_REACH := LONGEST / LENGTH - 1.0
## An arm is up from here on, and all the way there, by how much of it goes up, for `Joints.raised_stretch`.
const UP := Vector2(-0.62, 0.13)

## By how much it can turn before it's worked out again how it hangs, in radians: up close, and from far away.
const SAME := 0.003
const SAME_FAR := 0.045
## One that's folded less than this still hangs like a straight one, the more so the less it is, in radians.
const HANGS_UNTIL := 0.3
const HANG_TRIES := 4
## From how many radians on it counts as folded, and how much longer it is if it's folded all the way, as its curve cuts the corner at the
## elbow.
const FOLDED := 0.5
const FOLDED_LONGER := 0.23
## How much steeper the lower part of an arm goes down than the upper one, in radians. All beyond that comes from the shoulder: arms are
## short, and one that hangs down from an elbow up there looks broken.
const ELBOW_DROPS := 0.4
const SINK_TRIES := 3
## In thick clothes elbows stay bent this far, in radians, if that's how far they are folded.
const KEEPS_BENT := 0.9
## How far the middle of a paw stays away from the body, in metres: enough for its line to show if its arm only hangs there, and for all of
## the paw if it's folded.
const PAW_HANGS := 0.014
const PAW_BESIDE := 0.066
## The least that an arm bends whose paw is put somewhere, how long it is before it bends less than its elbow would, how short it gets,
## in metres and by how much of its length, and where its elbow goes: out, down and back.
const LEAST_BEND := 0.05
const EASY_LENGTH := 0.25
const SHORTEST_REACH := -0.4
const ELBOW_HANGS := Vector3(0.7, -1.0, -0.35)

## How fast a paw gets from one place to another at most, in m/s, and how far it's behind when its elbow only follows it, in metres.
const SPEED := 4.2
const ELBOW_FOLLOWS := 0.1

## How long it takes to take hold of something, and to come back from there, in seconds.
const TAKES_HOLD := 0.3
const LETS_GO := 0.42
## From how far an arm swings back its paw takes longer for both, up to how far and how much, as it goes all the way around from behind the back.
const COMES_AROUND := Vector2(0.4, 1.1)
const COMES_LATER := 0.8
## How quickly a paw follows what it holds, a second, and from how much of its hold on.
const FOLLOWS := 24.0
const HOLDS_FROM := 0.05
## How far a shoulder goes along, and how much shorter an arm gets at most before its elbow folds instead, in metres.
const SHRUG := 0.05
const SLEEVE_GIVES := 0.011
## The direction an arm takes on its way up to a spot, for the left one, from ahead or from behind the back, and how much of it.
const WAY_UP := Vector3(0.6, 0.0, 0.8)
const WAY_AROUND := Vector3(1.0, 0.0, 0.0)
const IS_BEHIND := 0.5
const WAY_OUT := 2.0

## Where a paw goes on its own head: on its cheek beside the mouth, below its chin, at its mouth, its eye, and its cheek below the ear. Higher up there's only
## something to hold for those with a hat.
const AT_CHEEK := Vector3(0.85, -0.6, 0.6)
const AT_CHIN := Vector3(0.5, -1.0, 0.75)
const AT_MOUTH := Vector3(0.2, -0.5, 1.0)
const AT_EYE := Vector3(0.62, 0.0, 1.0)
const AT_SIDE := Vector3(1.0, 0.0, 0.2)
## How far its shoulder moves out of the way of its head and up to it for a paw there, in metres.
const HEAD_SHRUG := Vector2(0.05, 0.03)
## From this share of the way to its head on, a paw goes around it instead of through it.
const HEAD_AROUND := 0.3
## From how high up on a paw may be in the head, in metres, and how often it moves out.
const RAISED_FROM := 0.1
const PASS_TRIES := 5
## How far the middle of an arm stays away from the head, in metres, where on it that's looked at, from its shoulder to its wrist, and
## how often it moves out for that.
const OUT_OF_HEAD := 0.04
const SPOTS: Array[float] = [0.35, 0.5, 0.65, 0.8]
const BEND_TRIES := 4

## How thick an arm and its shoulder are without cloth, from their middle to their fur, in metres. Where on an arm that counts for a swim
## ring, from its shoulder at 0 to its wrist at 1.
const THICK := 0.07
const SHOULDER_THICK := 0.065
const RING_SPOTS: Array[float] = [0.15, 0.3, 0.45, 0.6, 0.75, 0.9]
## How far a paw on the ring is from its shoulder, in metres, from how far it's lifted on, and how much too short an arm is for all of that.
const RING_CHORD := 0.19
const RING_CHORD_FROM := 0.05
const RING_LACKS := 0.02
const LEAST_UP := 0.3
## A paw that the ring lifts by less than this, in metres, doesn't go all the way around the head yet, or it would be there from one moment to the next.
const LIFTED_ENOUGH := 0.012
## Where paws go that hung down in the hole of the ring, and the most a shoulder makes room for it, in metres.
const ONTO_RING := Vector3(0.9, 0.0, 0.45)
const SHOULDER_YIELDS := 0.05

## By how much it can change before its curve is worked out again, in metres: up close, and from far away.
const UNSEEN := 0.0003
const UNSEEN_FAR := 0.008
## How much a palm has to be turned for it to matter, as in `Joints`.
const PALM_TURNS_FROM := 0.004
const SLEEVE_HOLDS := 0.4

## How much of the elbow and of the wrist each of `SPOTS` is, as in `ArmCurve.at`, and how much the middle has to move to move it by 1:
## the more, the closer it is to one of the ends.
static var _weights: Array[Vector3] = _weights_of_spots()

var is_left: bool
## 1 for the left one and -1 for the right one.
var side: float
## Whether its owner is far away, where nobody sees that much of it.
var is_far := false
## Where its shoulder is, which way it goes from there, with straight down as no turn, by how much of its length it's longer, and how far its
## middle is off the straight line to the paw, seen from that.
var at := Vector3.ZERO
var turn := Quaternion.IDENTITY
var longer := 0.0
var bend := Vector3.ZERO
## Where its paw ended in the last frame.
var paw := Vector3.INF
## From 0 to 1, how much its paw is on what it holds, how far that is, and where.
var holds := 0.0
var grips := 0.0
var holds_at := Vector3.ZERO

var _trunk: Trunk
var _skeleton: Skeleton3D
var _shoulder_bone: int
var _upper_bone: int
var _lower_bone: int
## What it was told the last time it was worked out how it hangs, and what that made of it.
var _told_turn := Quaternion.IDENTITY
var _told_chest := Quaternion.IDENTITY
var _told_far := INF
var _told_way := 0.0
var _told_longer := 0.0
var _hung_turn := Quaternion.IDENTITY
var _hung_longer := 0.0
var _hung_bend := Vector3.ZERO
## Which way around its elbow gets over a swim ring, in radians.
var _swings_around := 0.0
## What it looks like right now.
var _longer_shown := 0.0
var _bend_shown := Vector3.ZERO
var _first := Quaternion.IDENTITY


func _init(is_left_: bool, trunk: Trunk, skeleton: Skeleton3D) -> void:
	is_left = is_left_
	side = 1.0 if is_left else -1.0
	_trunk = trunk
	_skeleton = skeleton
	_shoulder_bone = Bones.LEFT_ARM if is_left else Bones.RIGHT_ARM
	_upper_bone = Bones.STRETCH if is_left else Bones.STRETCH + 2
	_lower_bone = Bones.LOWER_ARM if is_left else Bones.LOWER_ARM + 1


## Its owner wears something else, so it may hang in another way.
func forget() -> void: _told_far = INF


## Its bones are new ones, which nothing was shown with yet.
func start_over() -> void:
	_longer_shown = 0.0
	_bend_shown = Vector3.ZERO
	_first = Quaternion.IDENTITY


## Where its paw ends, for what's in it, on a chest that's at `chest`.
func grip(chest: Transform3D) -> Vector3: return chest * Transform3D(Basis(turn), at) * Vector3(0.0, -LENGTH * (1.0 + longer) - PAW * GRIPPED, 0.0)


## A spot, or where the paw gets on the way there, if it's too far away.
func within_reach(spot: Vector3) -> Vector3:
	var from := LEFT_SHOULDER if is_left else RIGHT_SHOULDER
	return (spot - from).limit_length(LENGTH * (1.0 + LONGEST_REACH) + PAW + SHRUG) + from


## Straight, as a pose has it: how far out and back it swings in radians, and how much longer it is, also only if it's up, as in `Joints`.
func follow(out: float, back: float, stretch: float, raised_stretch: float) -> void:
	turn = Trunk.turned(back, 0.0, out * side)
	at = LEFT_SHOULDER if is_left else RIGHT_SHOULDER
	longer = stretch
	bend = Vector3.ZERO
	if raised_stretch: longer += raised_stretch * smoothstep(UP.x, UP.y, -cos(out) * cos(back))


## Folds it at its elbow or lets it hang straight, beside the body: `far` in radians and `way` as in `Joints`. What that takes stays the
## same while hardly anything about it changes, as with everyone who only stands or sits there.
func hang(far: float, way: float) -> void:
	var told := turn
	var told_longer := longer
	var chest := _trunk.chest_turn
	var same := SAME_FAR if is_far else SAME
	var alike := 1.0 - same * same / 8.0
	if told.dot(_told_turn) >= alike and chest.dot(_told_chest) >= alike and absf(far - _told_far) + absf(way - _told_way) + absf(longer - _told_longer) <= same and (far == 0.0) == (_told_far == 0.0):
		turn = told * _hung_turn
		longer = _hung_longer
		bend = _hung_bend
		return
	# An arm that only begins to fold still hangs beside the body as a straight one does
	if absf(far) < HANGS_UNTIL: turn = told.slerp(_hung(), 1.0 - absf(far) / HANGS_UNTIL)
	if far: _fold(far, way)
	_told_turn = told
	_told_chest = chest
	_told_far = far
	_told_way = way
	_told_longer = told_longer
	_hung_turn = told.inverse() * turn
	_hung_longer = longer
	_hung_bend = bend


## Its upper part stays where it is, and what's below the elbow goes `way`. Only if that would hang down from there, the upper part goes
## along, and a paw never gets into the body.
func _fold(far: float, way: float) -> void:
	var length := minf(LONGEST, LENGTH * (1.0 + longer) * (1.0 + FOLDED_LONGER * (1.0 - cos(far))))
	var to := Vector3(sin(way) * side, 0.0, cos(way))
	var lower := Vector3.DOWN * cos(far) + to * sin(far)
	var upper := Vector3.DOWN
	# Which way is down for this arm, as only heights matter here
	var down := turn.inverse() * Vector3.DOWN
	var least := asin(clampf(down.dot(lower), -1.0, 1.0)) - ELBOW_DROPS
	var sinks := 0.0
	# A fold to the front takes more than that much to go down by it
	for time in SINK_TRIES:
		var lacks := least - asin(clampf(down.dot(upper), -1.0, 1.0))
		if lacks <= 0.0: break
		sinks = minf(sinks + lacks, absf(far))
		upper = Vector3.DOWN * cos(sinks) + to * sin(sinks) * signf(far)
	var elbow := upper * (length - WRIST_TO_PAW) / 2.0
	var to_paw := elbow + lower * (length + WRIST_TO_PAW) / 2.0
	var away := lerpf(PAW_HANGS, PAW_BESIDE, minf(absf(far) / FOLDED, 1.0))
	to_paw = turn.inverse() * (_trunk.beside_cloth(at, at + turn * to_paw, away, length * cos(minf(absf(far), KEEPS_BENT) / 2.0)) - at)
	# Everything else goes by the straight line from the shoulder to the paw, and by how far the arm is off it
	var straight := Quaternion(Vector3.DOWN, to_paw.normalized())
	bend = (straight.inverse() * elbow - Vector3.DOWN * (to_paw.length() - WRIST_TO_PAW) / 2.0) * ArmCurve.ELBOW_SHARE
	longer = to_paw.length() / LENGTH - 1.0
	turn *= straight


## The way it goes if it's straight, away from the body if its paw would hang in there.
func _hung() -> Quaternion:
	var length := LENGTH * (1.0 + longer)
	var hung := turn
	# It keeps its length, so it isn't quite there after the first turn
	for time in HANG_TRIES:
		var to_paw := hung * Vector3.DOWN * length
		var spot := at + to_paw
		var outside := _trunk.beside_body(spot, PAW_HANGS)
		if outside == spot: break
		hung = Quaternion(to_paw.normalized(), (outside - at).normalized()) * hung
	return hung


## How far its middle is off the straight line if its paw is put somewhere, seen from its shoulder: its elbow hangs down beside the body,
## the more so the closer the paw is.
func _hanging(to_paw: Vector3, elbow_to := ELBOW_HANGS) -> Vector3:
	var out := elbow_to if is_left else Vector3(-elbow_to.x, elbow_to.y, elbow_to.z)
	var off := out - out.project(to_paw)
	return off.normalized() * sqrt(LEAST_BEND * LEAST_BEND + maxf(0.0, EASY_LENGTH * EASY_LENGTH - to_paw.length_squared())) * ArmCurve.ELBOW_SHARE / 2.0


## No paw gets further than an arm can swing, as it would be in front of the body in one moment and behind it in the next. What's too far
## for that is done bit by bit, around its own side.
func keep_pace(seconds: float) -> void:
	var down := turn * Vector3.DOWN
	var before := paw
	paw = at + down * LENGTH * (1.0 + longer)
	var most := SPEED * seconds
	var left := paw.distance_to(before)
	if is_far or left <= most or not before.is_finite(): return
	var from := _around_middle(before)
	var way := _around_middle(paw) - from
	var share := minf(1.0, most / Vector3(way.x * (from.y + way.y / 2.0), way.y, way.z).length())
	var now := from + way * share
	paw = Vector3(sin(now.x) * now.y * side, now.z, cos(now.x) * now.y)
	var to_paw := (paw - at).limit_length(LONGEST)
	var turned := Quaternion(down, to_paw.normalized()) * turn
	bend = turned.inverse() * (turn * bend).lerp(_hanging(to_paw), minf(1.0, (left - most) / ELBOW_FOLLOWS))
	turn = turned
	longer = to_paw.length() / LENGTH - 1.0


## Where something is around the middle of the body: how far to its own side from straight ahead in radians, which goes on behind the back,
## how far away, and how high.
func _around_middle(spot: Vector3) -> Vector3:
	var around := atan2(spot.x * side, spot.z)
	return Vector3(around + TAU if around < -PI / 2.0 else around, Vector2(spot.x, spot.z).length(), spot.y)


## Brings the paw to its own head, `height` as in `Joints.paw_height`, or on the way there, and never into it, whichever way that's turned.
func touch_head(amount: float, height: float) -> void:
	var head := _trunk.head_on_chest()
	var shoulder := at + Vector3(side * HEAD_SHRUG.x, HEAD_SHRUG.y, 0.0) * amount
	var usual := turn * Vector3.DOWN * LENGTH * (1.0 + longer)
	var wanted := _trunk.on_head_in_reach(head, shoulder, _spot_on_head(height * 2.0), EASY_CHORD) - shoulder
	# Turned and stretched on the way there, as arms are
	var arm := Quaternion(usual.normalized(), wanted.normalized()) if usual.normalized().dot(wanted.normalized()) > -0.99 else Quaternion.IDENTITY
	var to_paw := Quaternion.IDENTITY.slerp(arm, amount) * usual.normalized() * lerpf(usual.length(), wanted.length(), amount)
	var spot := head.affine_inverse() * (shoulder + to_paw)
	var outside := _trunk.beside_head(spot)
	if outside.length_squared() > spot.length_squared(): to_paw = to_paw.lerp(head * outside - shoulder, minf(1.0, amount / HEAD_AROUND))
	# On its way there it passes the chest
	to_paw = _trunk.beside_cloth(shoulder, shoulder + to_paw, PAW_BESIDE * amount, maxf(to_paw.length(), EASY_LENGTH * cos(KEEPS_BENT / 2.0))) - shoulder
	var turned := (Quaternion(usual.normalized(), to_paw.normalized()) * turn).slerp(Quaternion(Vector3.DOWN, to_paw.normalized()), amount)
	bend = turned.inverse() * _around_head(head, shoulder, shoulder + to_paw, (turn * bend).lerp(_hanging(to_paw), amount))
	at = shoulder
	turn = turned
	longer = to_paw.length() / LENGTH - 1.0


## Where on its head a paw goes on that side, as a direction from its middle.
func _spot_on_head(height: float) -> Vector3:
	var way := AT_MOUTH.lerp(AT_EYE, height)
	if height < 0.0: way = AT_MOUTH.lerp(AT_CHIN, -height)
	if height < -1.0: way = AT_CHIN.lerp(AT_CHEEK, -1.0 - height)
	if height > 1.0: way = AT_EYE.lerp(AT_SIDE, height - 1.0)
	if height > 2.0: way = AT_SIDE.lerp(CharacterShapes.hat_edge(_trunk.hat), height - 2.0)
	way.x *= side
	return way.normalized()


## Takes a raised arm out of its own head, whichever way that's turned and however wide it is: it goes further down to the side.
func pass_head() -> void:
	var usual := turn * Vector3.DOWN * minf(LONGEST, LENGTH * (1.0 + longer))
	if at.y + usual.y < RAISED_FROM: return
	var head := _trunk.head_on_chest()
	var back := head.affine_inverse()
	var to_paw := usual
	for time in PASS_TRIES:
		var spot := back * (at + to_paw)
		var outside := _trunk.beside_head(spot)
		if outside.length_squared() <= spot.length_squared(): break
		to_paw = (head * outside - at).normalized() * usual.length()
	if to_paw != usual: turn = Quaternion(usual.normalized(), to_paw.normalized()) * turn
	# From far away nobody sees the middle of an arm touch some fur
	if not is_far: bend = turn.inverse() * _around_head(head, at, at + to_paw, turn * bend)


## How far its middle has to go off the straight line from a shoulder to a paw, for all of it to stay outside of the head, if it is `own`
## by itself.
func _around_head(head: Transform3D, shoulder: Vector3, to: Vector3, own: Vector3) -> Vector3:
	var to_head := head.affine_inverse()
	var from := to_head * shoulder
	var reach := to - shoulder
	var skull: PackedFloat32Array = CharacterShapes.info.crowns["none"]
	var widest := CharacterShapes.widest_head() + OUT_OF_HEAD
	for time in BEND_TRIES:
		var most := 0.0
		var aside := Vector3.ZERO
		var elbow := ArmCurve.elbow_of(reach, own)
		var wrist := reach + (elbow - reach).normalized() * WRIST_TO_PAW
		for part in _weights:
			var on := from + to_head.basis * (elbow * part.x + wrist * part.y)
			var away := on.length()
			if away >= widest: continue
			var way := on / away
			var inside := Ways.between(skull, way) + OUT_OF_HEAD - away
			if inside <= most: continue
			most = inside * part.z
			aside = way * most
		if not most: break
		own += head.basis * aside
	return own


static func _weights_of_spots() -> Array[Vector3]:
	var weights: Array[Vector3] = []
	for along: float in SPOTS: weights.append(Vector3(3.0 * along * (1.0 - along), along * along * along, 1.0 / (4.0 * along * (1.0 - along))))
	return weights


## Its paw on what it holds at `spot`, if it `has` something, while it would swing back by `back` otherwise.
func hold(has: bool, spot: Vector3, back: float, seconds: float) -> void:
	# An empty paw has time to come back, which may be all the way from behind its back
	var takes := (TAKES_HOLD if has else LETS_GO) * (1.0 + smoothstep(COMES_AROUND.x, COMES_AROUND.y, back) * COMES_LATER)
	grips = move_toward(grips, float(has), seconds / takes)
	holds = smoothstep(0.0, 1.0, grips)
	if has: holds_at = holds_at.lerp(spot, 1.0 if holds < HOLDS_FROM else 1.0 - exp(-FOLLOWS * seconds))
	if holds > 0.01: put(holds, holds_at)


## Brings its paw to a spot, or as close as it gets. `folds` is how much of the usual its elbow folds for that.
func put(amount: float, to: Vector3, elbow_to := ELBOW_HANGS, folds := 1.0) -> void:
	var spot := to - at
	# The arm's joint goes along a little, and is put back by the next pose
	var shrug := spot.normalized() * SHRUG * amount
	spot -= shrug
	longer = lerpf(longer, clampf((spot.length() - PAW) / LENGTH - 1.0, SHORTEST_REACH, LONGEST_REACH), amount)
	# Out to its own side and ahead on the way there, never straight past the shoulder, where an arm would whirl around
	var from := turn * Vector3.DOWN
	var over := WAY_UP.lerp(WAY_AROUND, smoothstep(0.0, IS_BEHIND, -from.z)).normalized()
	over.x *= side
	var goes := (from.lerp(spot.normalized(), amount) + over * amount * (1.0 - amount) * WAY_OUT).normalized()
	var turned := Quaternion(over, goes) * Quaternion(from, over) * turn
	# A straight one still folds rather than get much shorter, or a sleeve would as well
	if folds < 1.0 and longer < 0.0: folds = maxf(folds, sqrt(maxf(0.0, 1.0 + SLEEVE_GIVES / (LENGTH * longer))))
	bend = turned.inverse() * (turn * bend).lerp(_hanging(spot.normalized() * LENGTH * (1.0 + longer), elbow_to) * folds, amount)
	at += shrug
	turn = turned


## Takes it out of the swim ring its owner wears, whatever that does: the paw lies on it or hangs beside it, and the arm goes over it.
## `share` is how much of that while the ring is blown up.
func lift_over_ring(share: float) -> void:
	var out := Vector3(ONTO_RING.x * side, 0.0, ONTO_RING.z)
	var chest := _trunk.chest_turn
	# Seen from the middle of the ring, which sits on the hips
	var shoulder := chest * at + Vector3.UP * (Trunk.CHEST_OVER_RING - _trunk.ring_up)
	var tube := Vector3(shoulder.x, 0.0, shoulder.z).normalized() * SwimRing.RADIUS
	var yields := (shoulder - tube).normalized() * clampf(SwimRing.THICKNESS + SHOULDER_THICK + _trunk.sleeve - shoulder.distance_to(tube), 0.0, SHOULDER_YIELDS)
	shoulder += yields
	var before := chest * turn
	var usual := before * Vector3.DOWN * LENGTH * (1.0 + longer) - yields
	var to_paw := usual
	var turned := before
	var bent := Vector3.ZERO
	for time in 2:
		to_paw = _onto_ring(shoulder, usual, out)
		if to_paw != usual: to_paw = to_paw.lerp(_trunk.beside_head_on_ring(shoulder, to_paw, side), minf(1.0, to_paw.distance_to(usual) / LIFTED_ENOUGH))
		turned = Quaternion(before * Vector3.DOWN, to_paw.normalized()) * before
		bent = _bent_over_ring(shoulder, to_paw, turned * bend)
		# If the arm is too short to go over it like that, the paw comes closer
		var lacks := ArmCurve.length_of(to_paw.length(), turned.inverse() * bent) - LONGEST
		if lacks <= 0.0: break
		usual = usual.normalized() * lerpf(usual.length(), minf(usual.length(), RING_CHORD), minf(1.0, lacks / RING_LACKS))
	turned = chest.inverse() * turned
	at += chest.inverse() * yields * share
	turn = turn.slerp(turned, share)
	longer = lerpf(longer, to_paw.length() / LENGTH - 1.0, share)
	bend = _swung((chest * turned).inverse() * bent, share)


## Its elbow on the way to another place. It goes around the arm: halfway between two opposite ones it would be straight, and then flip to
## the other side. It stays on the way around that it took first. An arm that swings by itself does neither.
func _swung(to: Vector3, share: float) -> Vector3:
	if share >= 1.0: return to
	if not grips: return bend.lerp(to, share)
	var one := Vector2(bend.x, bend.z)
	var other := Vector2(to.x, to.z)
	var around := one.angle_to(other)
	if absf(around) > PI / 2 and around * _swings_around < 0.0: around -= signf(around) * TAU
	_swings_around = around
	var aside := Vector2.from_angle(one.angle() + around * share) * lerpf(one.length(), other.length(), share)
	return Vector3(aside.x, lerpf(bend.y, to.y, share), aside.y)


## Where a paw gets instead, seen from its shoulder. The arm keeps its length: what's below the ring goes out to the side.
func _onto_ring(shoulder: Vector3, usual: Vector3, out: Vector3) -> Vector3:
	var thick := Trunk.PAW_THICK + _trunk.sleeve - Trunk.RING_GIVES
	# Not so far that there's nothing left of the arm to go over it
	var length := usual.length()
	var to_paw := usual
	for time in Trunk.RING_TRIES:
		var lifted := SwimRing.lies_at(Vector2(shoulder.x + to_paw.x, shoulder.z + to_paw.z).length(), thick) - shoulder.y - usual.y
		if lifted <= 0.0: return to_paw
		if time == 0: length = lerpf(length, minf(length, RING_CHORD), minf(1.0, lifted / RING_CHORD_FROM))
		var flat := Vector3(usual.x, 0.0, usual.z)
		flat += out * maxf(0.0, lifted - flat.length())
		to_paw = flat.normalized() * sqrt(maxf(0.0, length * length - (usual.y + lifted) * (usual.y + lifted))) + Vector3.UP * (usual.y + lifted)
	to_paw.y = maxf(to_paw.y, SwimRing.lies_at(Vector2(shoulder.x + to_paw.x, shoulder.z + to_paw.z).length(), thick) - shoulder.y)
	return to_paw


## How far its middle has to go off the straight line for all of it to go over the ring, if it is `own` by itself.
func _bent_over_ring(shoulder: Vector3, to_paw: Vector3, own: Vector3) -> Vector3:
	var thick := THICK + _trunk.sleeve - Trunk.RING_GIVES
	for time in Trunk.RING_TRIES:
		var most := Vector3.ZERO
		var elbow := ArmCurve.elbow_of(to_paw, own)
		var wrist := to_paw + (elbow - to_paw).normalized() * WRIST_TO_PAW
		for along: float in RING_SPOTS:
			var on := shoulder + ArmCurve.at(elbow, wrist, along)
			# Away from the closest spot in the middle of the ring's tube, but never down
			var off := on - Vector3(on.x, 0.0, on.z).normalized() * SwimRing.RADIUS
			var inside := SwimRing.THICKNESS + thick - off.length()
			if inside <= 0.0 and off.y > 0.0: continue
			off.y = maxf(off.y, off.length() * LEAST_UP)
			var out := off.normalized() * maxf(0.0, inside) / (4.0 * along * (1.0 - along))
			if out.length_squared() > most.length_squared(): most = out
		if not most: break
		own += most
	return own


## The last word about every arm: it's never longer than an arm. If it is, its elbow comes closer to the straight line, and if that's not
## enough, its paw to the shoulder.
func keep_length() -> void:
	var far := LENGTH * (1.0 + longer)
	if far >= LONGEST:
		longer = LONGEST_REACH
		bend = Vector3.ZERO
		return
	# What it takes in numbers only, as this is asked for every arm of everyone: how far the elbow is off the straight line, and on it
	var off := (bend.x * bend.x + bend.z * bend.z) / (ArmCurve.ELBOW_SHARE * ArmCurve.ELBOW_SHARE)
	var on := -bend.y / ArmCurve.ELBOW_SHARE
	var above := (far - WRIST_TO_PAW) / 2.0
	var below := far - above
	if sqrt(off + (above + on) * (above + on)) + sqrt(off + (below - on) * (below - on)) <= LONGEST: return
	var bends := 0.0
	var too_much := 1.0
	for time in LENGTH_TRIES:
		var middle := (bends + too_much) / 2.0
		var aside := off * middle * middle
		var along := on * middle
		if sqrt(aside + (above + along) * (above + along)) + sqrt(aside + (below - along) * (below - along)) > LONGEST: too_much = middle
		else: bends = middle
	bend *= bends


## Hands it to the skeleton, with the palm turned as in `Joints`: all that's above the paw is a curve through four joints, and the paw goes
## on in the direction it has there. That curve stays as it is until the arm has changed by more than anyone could see, which is a little
## more for those far away.
func show(palm: float) -> void:
	var turned := turn
	var bent := bend
	palm *= side
	if absf(palm) > PALM_TURNS_FROM:
		turned *= Quaternion(Vector3.DOWN, palm * PI)
		bent = Quaternion(Vector3.UP, palm * PI) * bent
	_skeleton.set_bone_pose_position(_shoulder_bone, at)
	var unseen := UNSEEN_FAR if is_far else UNSEEN
	if absf(_longer_shown - longer) * LENGTH <= unseen and _bend_shown.distance_squared_to(bent) <= unseen * unseen:
		_skeleton.set_bone_pose_rotation(_shoulder_bone, turned * _first)
		return
	var to_paw := Vector3.DOWN * LENGTH * (1.0 + longer)
	var elbow := ArmCurve.elbow_of(to_paw, bent)
	# A straight one's first joint points at its paw already
	_first = Quaternion(Vector3.DOWN, elbow.normalized()) if bent else Quaternion.IDENTITY
	_skeleton.set_bone_pose_rotation(_shoulder_bone, turned * _first)
	_longer_shown = longer
	_bend_shown = bent
	var wrist := to_paw + (elbow - to_paw).normalized() * WRIST_TO_PAW
	# Whatever it's longer goes below its joints, where no short sleeve is. They're even a bit higher up for it, as what's between two of
	# them follows both.
	var down := ArmCurve.measure(elbow, wrist)
	var more := maxf(0.0, down + WRIST)
	var usual := minf(down, -WRIST)
	var spot := ArmCurve.along(usual / 3.0 - more * SLEEVE_HOLDS / 2.0)
	_show_joint(_upper_bone, ArmCurve.at(elbow, wrist, spot), ArmCurve.way_at(elbow, wrist, spot), 1.0 / 3.0)
	spot = ArmCurve.along(usual * 2.0 / 3.0 - more * SLEEVE_HOLDS)
	_show_joint(_lower_bone, ArmCurve.at(elbow, wrist, spot), ArmCurve.way_at(elbow, wrist, spot), 2.0 / 3.0)
	_show_joint(_upper_bone + 1, wrist, wrist - elbow, 1.0)


# One of its joints, seen from its shoulder, which itself is turned by `_first`: where it is, which way the arm goes there, and how much of
# the way to the wrist that is
func _show_joint(joint: int, spot: Vector3, way: Vector3, along: float) -> void:
	var turned := Quaternion(Vector3.DOWN, way.normalized())
	var back := _first.inverse()
	_skeleton.set_bone_pose_rotation(joint, back * turned)
	_skeleton.set_bone_pose_position(joint, back * (spot - turned * Vector3(0.0, WRIST * along, 0.0)))
