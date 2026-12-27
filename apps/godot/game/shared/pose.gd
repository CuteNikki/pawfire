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

static func from(sent: Dictionary) -> Pose:
	var pose := Pose.new()
	pose.x = sent.x
	pose.y = sent.y
	pose.z = sent.z
	pose.yaw = sent.yaw
	pose.speed = sent.speed
	pose.grounded = sent.grounded
	pose.flies = sent.get("flies", false)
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

func place() -> Vector3: return Vector3(x, y, z)

# For a message. The game rounds to what matters.
func to_message() -> Dictionary:
	var sent := { x = snappedf(x, 0.001), y = snappedf(y, 0.001), z = snappedf(z, 0.001), yaw = snappedf(yaw, 0.001), speed = snappedf(speed, 0.001), grounded = grounded }
	if flies: sent.flies = true
	return sent
