class_name Leg
extends RefCounted
## One leg of a character, seen from its hips, and the foot at its end.

## Whoever sits with their feet up has them further ahead, as with bent knees, or they'd be in the belly and cloth would come through
## the soles: from which angle on, and by how much for each radian further, in metres.
const FEET_UP := -1.36
const FEET_AHEAD := 0.11
## How much soles go along with a slope.
const SOLES_CLIMB := 0.8
## From where to where legs and feet count as moved, as the cosine of how far they're turned: 0.3 and 0.6 radians for legs, and 0.6 and
## 0.9 for feet, which tip a little on those who just stand there.
const LEG_MOVED := Vector2(0.955, 0.825)
const FOOT_MOVED := Vector2(0.825, 0.62)

var is_left: bool
## 1 for the left one and -1 for the right one.
var side: float
## Where it is, and its foot, which is seen from the leg.
var place := Transform3D.IDENTITY
var foot := Transform3D.IDENTITY

var _trunk: Trunk
var _skeleton: Skeleton3D
var _leg_bone: int
var _foot_bone: int
var _foot_shown := Transform3D.IDENTITY


func _init(is_left_: bool, trunk: Trunk, skeleton: Skeleton3D) -> void:
	is_left = is_left_
	side = 1.0 if is_left else -1.0
	_trunk = trunk
	_skeleton = skeleton
	_leg_bone = Bones.LEFT_LEG if is_left else Bones.RIGHT_LEG
	_foot_bone = Bones.LEFT_FOOT if is_left else Bones.RIGHT_FOOT


## Its bones are new ones, which nothing was shown with yet.
func start_over() -> void: _foot_shown = Transform3D.IDENTITY


## As a pose has it, but `swing` far ahead or back, and lifted by `lift`. `planted` is how much its owner stands on their feet, `up` which
## way is up from there, and `ring` how much of a swim ring is around them.
func follow(pose: Joints, swing: float, lift: float, up: Vector3, planted: float, ring: float) -> void:
	var out := pose.left_leg_out if is_left else pose.right_leg_out
	place = at(pose, swing, out, pose.left_leg_turn if is_left else pose.right_leg_turn, lift, planted, ring)
	foot = LegJoints.foot(side, up * place.basis * lift, pose.left_toes if is_left else pose.right_toes, pose.left_knee if is_left else pose.right_knee, out, planted)


## Puts the foot on a slope as it is on level ground: as far above it, and as flat on it. `slope` is how much the ground climbs to the left
## and ahead, as height for each metre.
func climb(pose: Joints, slope: Vector2, lift: float, up: Vector3, planted: float, ring: float) -> void:
	var toes := pose.left_toes if is_left else pose.right_toes
	var knee := pose.left_knee if is_left else pose.right_knee
	var out := pose.left_leg_out if is_left else pose.right_leg_out
	var hips := Transform3D(Basis(_trunk.hips_turn) * Basis.from_scale(_trunk.hips_size), _trunk.hips.origin)
	var leg := hips * place
	var above := minf((leg * (foot * LegJoints.TOES)).y, (leg * (foot * LegJoints.HEEL)).y)
	toes += atan(slope.y) * SOLES_CLIMB * planted
	foot = LegJoints.foot(side, up * place.basis * lift, toes, knee, out, planted)
	var on_toes := leg * (foot * LegJoints.TOES)
	var on_heel := leg * (foot * LegJoints.HEEL)
	lift += (above - minf(on_toes.y - slope.dot(Vector2(on_toes.x, on_toes.z)), on_heel.y - slope.dot(Vector2(on_heel.x, on_heel.z)))) * planted
	place = at(pose, pose.left_leg if is_left else pose.right_leg, out, pose.left_leg_turn if is_left else pose.right_leg_turn, lift, planted, ring)
	foot = LegJoints.foot(side, up * place.basis * lift, toes, knee, out, planted)


## Where it is then. While its owner stands, the feet stay where they are and the hips move over them.
func at(pose: Joints, swing: float, out: float, turn: float, lift: float, planted: float, ring: float) -> Transform3D:
	var turned := LegJoints.turned(side, swing, pose.leg_spread, out, turn)
	# Not in a swim ring, which has no room for that
	var ahead := (1.0 - ring) * pose.rest * maxf(0.0, FEET_UP - swing) * FEET_AHEAD
	var spot := Vector3(Trunk.LEG_AT.x * side, Trunk.LEG_AT.y - Trunk.HIPS_AT.y + lift * LegJoints.THIGH_LIFTS, ahead)
	if planted < 0.01: return Transform3D(Basis(turned), spot)
	var back := _trunk.hips_turn.inverse()
	# Where the leg would be if the hips were straight up
	var straight := spot * _trunk.hips_size
	straight.x -= pose.shift
	spot = spot.lerp((back * straight) / _trunk.hips_size, planted)
	return Transform3D(Basis(turned.slerp(back * turned, planted)), spot)


## How far it has moved from how it was made, from 0 to 1, which opens the folds around it.
func moved() -> float:
	return maxf(smoothstep(LEG_MOVED.x, LEG_MOVED.y, _alike(place.basis)), smoothstep(FOOT_MOVED.x, FOOT_MOVED.y, _alike(foot.basis)))


# The cosine of how far something is turned
static func _alike(way: Basis) -> float: return (way.x.x + way.y.y + way.z.z - 1.0) / 2.0


## Hands it to the skeleton.
func show() -> void:
	_skeleton.set_bone_pose(_leg_bone, place)
	# Most feet do the same as their legs
	if foot == _foot_shown: return
	_skeleton.set_bone_pose(_foot_bone, foot)
	_foot_shown = foot
