class_name ArmCurve
extends RefCounted
## The curve that all of an arm above its paw is, seen from its shoulder: from there around a corner at the elbow to the wrist.

## How much of the way from the straight line to the elbow's corner the middle of an arm gets: it goes around it closely, or it would
## look like a hose.
const ELBOW_SHARE := 0.75
## In how many parts it's measured.
const PARTS := 6

## How far down each of its parts ends, for the arm that's worked on. One for everyone, as making them takes time.
static var _down := _zeros()
## What each part takes from the elbow, from both and from the wrist, for the square of its length.
static var _parts: Array[Vector3] = _parts_of_curve()


## The corner that an arm goes around whose middle is `bend` off the straight line.
static func elbow_of(paw: Vector3, bend: Vector3) -> Vector3:
	return paw.normalized() * (paw.length() - Arm.WRIST_TO_PAW) / 2.0 + bend / ELBOW_SHARE


## Where the arm is, `along` of the way from the shoulder at 0 to the wrist at 1.
static func at(elbow: Vector3, wrist: Vector3, along: float) -> Vector3:
	return elbow * 3.0 * along * (1.0 - along) + wrist * along * along * along


## Which way it goes there.
static func way_at(elbow: Vector3, wrist: Vector3, along: float) -> Vector3:
	return elbow * 3.0 * (1.0 - 2.0 * along) + wrist * 3.0 * along * along


## How long an arm is over its elbow, whose paw is that far away from its shoulder.
static func length_of(far: float, bend: Vector3) -> float:
	var paw := Vector3.DOWN * far
	var elbow := elbow_of(paw, bend)
	return elbow.length() + elbow.distance_to(paw)


## How long the curve is, which `along` goes by from then on.
static func measure(elbow: Vector3, wrist: Vector3) -> float:
	var elbows := elbow.length_squared()
	var both := elbow.dot(wrist)
	var wrists := wrist.length_squared()
	var down := 0.0
	var i := 0
	for part in _parts:
		down += sqrt(elbows * part.x + both * part.y + wrists * part.z)
		_down[i] = down
		i += 1
	return down


## How much of the curve that was measured there is until so far down it, from 0 to 1.
static func along(far: float) -> float:
	var before := 0.0
	for i in PARTS:
		var here := _down[i]
		if here >= far: return (i + (far - before) / (here - before)) / PARTS
		before = here
	return 1.0


static func _zeros() -> PackedFloat32Array:
	var zeros := PackedFloat32Array()
	zeros.resize(PARTS)
	return zeros


static func _parts_of_curve() -> Array[Vector3]:
	var parts: Array[Vector3] = []
	for i in PARTS:
		var from := float(i) / PARTS
		var to := (i + 1.0) / PARTS
		var elbow := 3.0 * (to * (1.0 - to) - from * (1.0 - from))
		var wrist := to * to * to - from * from * from
		parts.append(Vector3(elbow * elbow, 2.0 * elbow * wrist, wrist * wrist))
	return parts
