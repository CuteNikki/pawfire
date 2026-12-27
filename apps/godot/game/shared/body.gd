class_name Body
extends RefCounted
## Where a player is and how they move, for `Movement` to work with. Numbers of its own instead of a Vector3, as those only
## have half of the digits.

var x: float
var y: float
var z: float
## Speed over the ground, in m/s.
var vx: float
var vz: float
## Upward speed, while in the air.
var rise: float
## The most it can move at in the air, which is how fast it left the ground.
var pace := Movement.WALK_SPEED
var grounded := true


func _init(at_x := 0.0, at_y := 0.0, at_z := 0.0) -> void:
	x = at_x
	y = at_y
	z = at_z


func place() -> Vector3:
	return Vector3(x, y, z)


## Puts it somewhere else, standing still.
func put(at: Vector3) -> void:
	x = at.x
	y = at.y
	z = at.z
	stand()


## Back to standing still.
func stand() -> void:
	vx = 0
	vz = 0
	rise = 0
	pace = Movement.WALK_SPEED
	grounded = true
