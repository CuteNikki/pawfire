class_name ArmSpots
extends RefCounted
# Where the arms of an animal are, seen from its chest, and how far they are out of its head and chest, for tests

# How many directions it looks in, for whether something is outside of a chest
const WAYS := 200
# From where on an arm counts, from its shoulder at 0 to its wrist at 10
const ARM_FROM := 3

static var _ways: Array[Vector3] = _all_around()

static func turn(animal: Animal, is_left: bool) -> Quaternion: return animal.left_arm.turn if is_left else animal.right_arm.turn

static func shoulder(animal: Animal, is_left: bool) -> Vector3: return animal.left_arm.at if is_left else animal.right_arm.at

static func _straight(animal: Animal, is_left: bool) -> Vector3:
	return Vector3.DOWN * Arm.LENGTH * (1.0 + (animal.left_arm.longer if is_left else animal.right_arm.longer))

# The middle of a paw
static func paw(animal: Animal, is_left: bool) -> Vector3: return shoulder(animal, is_left) + turn(animal, is_left) * _straight(animal, is_left)

# The corner that the arm goes around
static func elbow(animal: Animal, is_left: bool) -> Vector3:
	return shoulder(animal, is_left) + turn(animal, is_left) * ArmCurve.elbow_of(_straight(animal, is_left), animal.left_arm.bend if is_left else animal.right_arm.bend)

# How far the lower part of an arm turns from where its upper part goes, in radians, and how far the paw is from hanging straight down
static func bend(animal: Animal, is_left: bool) -> float:
	var corner := elbow(animal, is_left)
	return (corner - shoulder(animal, is_left)).angle_to(paw(animal, is_left) - corner)

static func raised(animal: Animal, is_left: bool) -> float: return Vector3.DOWN.angle_to(paw(animal, is_left) - shoulder(animal, is_left))

# How long the arm is, from its shoulder over its elbow to the middle of its paw
static func length(animal: Animal, is_left: bool) -> float:
	var corner := elbow(animal, is_left)
	return corner.distance_to(shoulder(animal, is_left)) + corner.distance_to(paw(animal, is_left))

# How far something is out of the head, or below 0 inside of it
static func out_of_head(animal: Animal, spot: Vector3, hat := "none") -> float:
	var on := animal.trunk.head.affine_inverse() * (animal.trunk.chest * spot)
	return on.length() - CharacterShapes.on_head(on.normalized(), hat).length()

# The same with what's worn on the face
static func out_of_face(animal: Animal, spot: Vector3) -> float:
	var way := (animal.trunk.head.affine_inverse() * (animal.trunk.chest * spot)).normalized()
	return out_of_head(animal, spot) - (Ways.between(animal.trunk.mask, way) if animal.trunk.mask else 0.0)

# The same for the closest spot of an arm. Without a hat, as brims are above it.
static func arm_out_of_head(animal: Animal, is_left: bool) -> float:
	var straight := _straight(animal, is_left)
	var corner := ArmCurve.elbow_of(straight, animal.left_arm.bend if is_left else animal.right_arm.bend)
	var wrist := straight + (corner - straight).normalized() * Arm.WRIST_TO_PAW
	var least := INF
	for i in range(ARM_FROM, 11): least = minf(least, out_of_head(animal, shoulder(animal, is_left) + turn(animal, is_left) * ArmCurve.at(corner, wrist, i / 10.0)))
	return least

# How much steeper the lower part of an arm goes down than the upper one, in radians
static func drops(animal: Animal, is_left: bool) -> float:
	var corner := elbow(animal, is_left)
	return _down(paw(animal, is_left) - corner) - _down(corner - shoulder(animal, is_left))

static func _down(way: Vector3) -> float: return asin(clampf(-way.normalized().y, -1.0, 1.0))

# The same as `out_of_chest`, for the hips and what's below them
static func out_of_hips(animal: Animal, spot: Vector3) -> float: return _out_of(&"hips", animal.trunk.hips.affine_inverse() * (animal.trunk.chest * spot))

# How far something is out of the chest without clothes: beyond its outermost corner, in the direction where that's the furthest
static func out_of_chest(spot: Vector3) -> float: return _out_of(&"chest", spot)

static func _out_of(part: StringName, spot: Vector3) -> float:
	var corners: PackedVector3Array = CharacterShapes.info.low[part]
	var most := -INF
	for way in _ways: most = maxf(most, way.dot(spot - corners[Ways.nearest(-way)]))
	return most

static func _all_around() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for i in WAYS:
		var up := 1.0 - 2.0 * (i + 0.5) / WAYS
		var around := i * PI * (3.0 - sqrt(5.0))
		found.append(Vector3(sqrt(1.0 - up * up) * cos(around), up, sqrt(1.0 - up * up) * sin(around)))
	return found
