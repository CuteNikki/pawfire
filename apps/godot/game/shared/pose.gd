class_name Pose
extends RefCounted
# Where a player is, and what their legs are doing. In messages it's a dictionary with the same names.

var x := 0.0
var y := 0.0
var z := 0.0
# Direction they face, in radians around y
var yaw := 0.0
# Speed over the ground in m/s, for the walk
var speed := 0.0
var grounded := true
# Whether they fly, which only those who look after the game can
var flies := false
# In which way they walk, run or fly this time, from 1 on, or 0 if their game doesn't say, see `Outing`
var gait := 0
# How low they are: standing at 0, crouched at 1 and on all fours at 2. Older games never say so.
var low := 0
# Whether they doze, as nothing has been done with them for long. Older games never say so.
var dozes := false

static func from(sent: Dictionary) -> Pose:
	var pose := Pose.new()
	pose.x = sent.x
	pose.y = sent.y
	pose.z = sent.z
	pose.yaw = sent.yaw
	pose.speed = sent.speed
	pose.grounded = sent.grounded
	pose.flies = sent.get("flies", false)
	pose.gait = int(sent.get("gait", 0))
	pose.low = int(sent.get("low", 0))
	pose.dozes = sent.get("dozes", false)
	return pose

static func at(place: Vector3, faces := 0.0, pace := 0.0, stands := true, is_flying := false) -> Pose:
	var pose := Pose.new()
	pose.x = place.x
	pose.y = place.y
	pose.z = place.z
	pose.yaw = faces
	pose.speed = pace
	pose.grounded = stands
	pose.flies = is_flying
	return pose

func copy(other: Pose) -> void:
	x = other.x
	y = other.y
	z = other.z
	yaw = other.yaw
	speed = other.speed
	grounded = other.grounded
	flies = other.flies
	gait = other.gait
	low = other.low
	dozes = other.dozes

func place() -> Vector3: return Vector3(x, y, z)

# For a message. The game rounds to what matters.
func to_message() -> Dictionary:
	var sent := { x = snappedf(x, 0.001), y = snappedf(y, 0.001), z = snappedf(z, 0.001), yaw = snappedf(yaw, 0.001), speed = snappedf(speed, 0.001), grounded = grounded }
	if flies: sent.flies = true
	if gait: sent.gait = gait
	if low: sent.low = low
	if dozes: sent.dozes = true
	return sent
