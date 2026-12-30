class_name Trunk
extends RefCounted
## Hips, chest and head of a character: how they're turned, how big they are right now and where. And where a paw has to be for it to be
## outside of them and of what's worn there.

## Room for the drawn line under whatever touches the ground.
const GAP := 0.012
const HIPS_AT := Vector3(0, 0.2, 0)
const CHEST_AT := Vector3(0, 0.33, 0)
const HEAD_AT := Vector3(0, 0.795, 0.01)
const LEG_AT := Vector3(0.1, 0.18, 0)
const NECK := HEAD_AT - CHEST_AT
## How wide and deep half a body is at its middle and further down, how far that is below the chest's middle, and how much narrower it
## gets with every metre up from there, in metres.
const MIDDLE := Vector2(0.185, 0.165)
const BELLY := Vector2(0.198, 0.176)
const BELLY_BELOW := 0.1
const NARROWS := 0.24
## How far it goes out at most, for what isn't to touch it.
const WIDE := 0.22
const CLOTH_TRIES := 6
## How far the middle of a paw stays away from a head it touches, in metres.
const PAW_OUT := 0.045
const REACH_TRIES := 6
## How thick a paw is without cloth, from its middle to its fur, and how far it sinks into a swim ring, in metres.
const PAW_THICK := 0.08
const RING_GIVES := 0.002
const RING_TRIES := 3
const CHEST_OVER_RING := CHEST_AT.y - SwimRing.HEIGHT
## Where the most room is below a head, in radians from its side to the front, and how far a paw is in the head to go all the way there.
const BELOW_CHIN := 1.37
const GOES_BELOW := 0.12
## How far from the shoulder a paw goes for that at first, in metres.
const FAR_ON_RING := 0.208
const ALMOST_OUT := 0.001

## Where they are, seen from where it stands.
var hips := Transform3D.IDENTITY
var chest := Transform3D.IDENTITY
var head := Transform3D.IDENTITY
## The way its head is turned, without its size.
var head_way := Basis.IDENTITY
## What those are made of: each is turned against the one below it. While a pose is put together, `head` is still seen from the chest.
var hips_turn := Quaternion.IDENTITY
var chest_turn := Quaternion.IDENTITY
var head_turn := Quaternion.IDENTITY
var hips_size := Vector3.ONE
var head_size := Vector3.ONE
## Where its head is, seen from its chest.
var head_at := NECK
## The name of its hat, as it sits on this animal.
var hat := "none"
## How far what it wears on its face goes out of its head, by direction, or nothing.
var mask := PackedFloat32Array()
## How much further its arms are from its body because of its clothes, and how thick their sleeves are, in metres.
var room := 0.0
var sleeve := 0.0
## How far up its swim ring is, in metres.
var ring_up := 0.0


## Where hips, chest and head are, seen from where it stands.
func find_places() -> void:
	hips.basis = Basis(hips_turn) * Basis.from_scale(hips_size)
	chest = hips * Transform3D(Basis(chest_turn), CHEST_AT - HIPS_AT)
	head_at = head.origin
	head_way = Basis(hips_turn * chest_turn * head_turn)
	head = Transform3D(head_way * Basis.from_scale(head_size), chest * head_at)


## Where its head is, seen from its chest: whatever gives there, the head does so less.
func head_on_chest() -> Transform3D:
	if hips_size == Vector3.ONE: return Transform3D(Basis(head_turn), head_at)
	return Transform3D(Basis(chest_turn.inverse()) * Basis.from_scale(Vector3.ONE / hips_size) * Basis(chest_turn * head_turn) * Basis.from_scale(head_size), head_at)


## Where the middle of a paw is that would be in the body, seen from the chest: out from there, to the side or ahead, and so far away.
func beside_body(paw: Vector3, away: float) -> Vector3:
	var out := Vector2.ONE * (away + room)
	# Most raised paws are nowhere near it
	var widest := MIDDLE.x + away + room
	if paw.y > 0.0 and paw.x * paw.x + paw.z * paw.z >= widest * widest: return paw
	var half := MIDDLE - Vector2.ONE * paw.y * NARROWS if paw.y > 0.0 else MIDDLE.lerp(BELLY, minf(-paw.y / BELLY_BELOW, 1.0))
	var outside := _out_of(half + out, paw)
	if outside.y > 0.0: return outside
	# The hips turn and tilt by themselves
	var on_hips := chest_turn * outside + CHEST_AT - HIPS_AT
	return outside.lerp(chest_turn.inverse() * (_out_of(BELLY + out, on_hips) - CHEST_AT + HIPS_AT), minf(1.0, -outside.y / BELLY_BELOW))


## The same in clothes, which push it further out than the arm gets with a bent elbow: then it moves along the cloth, closer to its shoulder.
func beside_cloth(shoulder: Vector3, paw: Vector3, away: float, longest: float) -> Vector3:
	var spot := beside_body(paw, away)
	if not room: return spot
	for time in CLOTH_TRIES:
		var arm := spot - shoulder
		if arm.length() <= longest: break
		spot = beside_body(shoulder + arm.limit_length(longest), away)
	return spot


static func _out_of(size: Vector2, paw: Vector3) -> Vector3:
	var far := (Vector2(paw.x, paw.z) / size).length()
	return paw if far >= 1.0 or far == 0.0 else Vector3(paw.x / far, paw.y, paw.z / far)


## Where the middle of a paw is that touches the head, hat, mask and all, in a direction from the middle of the head.
func beside_head(way: Vector3) -> Vector3:
	var out := way.normalized()
	var on := CharacterShapes.on_head(out, hat)
	if mask: on = out * maxf(on.length(), CharacterShapes.on_head(out, "none").length() + Ways.between(mask, out))
	return on + out * PAW_OUT


## Where the paw really gets, seen from the chest, if the head is at `place`. Heads are big and arms are short: what's too far up is touched further down, as close as it gets.
func on_head_in_reach(place: Transform3D, shoulder: Vector3, way: Vector3, reach: float) -> Vector3:
	var wanted := place * beside_head(way)
	if shoulder.distance_to(wanted) <= reach: return wanted
	var closest := (place.affine_inverse() * shoulder).normalized()
	var near := 1.0
	var far := 0.0
	for time in REACH_TRIES:
		var middle := (near + far) / 2.0
		if shoulder.distance_to(place * beside_head(way.lerp(closest, middle))) > reach: far = middle
		else: near = middle
	return place * beside_head(way.lerp(closest, near))


## Where a paw that lies on the swim ring gets instead, seen from its shoulder, if it's in the head there: further to the front, as there's
## more room below a chin than below a cheek.
func beside_head_on_ring(shoulder: Vector3, paw: Vector3, side: float) -> Vector3:
	var place := Transform3D(Basis.from_scale(Vector3.ONE / hips_size) * Basis(chest_turn * head_turn) * Basis.from_scale(head_size), chest_turn * head_at + Vector3.UP * (CHEST_OVER_RING - ring_up))
	var back := place.affine_inverse()
	for time in RING_TRIES:
		var spot := back * (shoulder + paw)
		var outside := beside_head(spot)
		var inside := outside.length() - spot.length()
		if inside < ALMOST_OUT: break
		# Further out as long as the arm goes there, and then around the outside: 0 is to its side, and a fourth of a turn ahead
		var far := Vector2(paw.x, paw.z).length()
		var further := clampf(inside, 0.0, maxf(0.0, FAR_ON_RING - far))
		far += further
		var way := lerpf(atan2(paw.z, paw.x * side), BELOW_CHIN, minf(1.0, (inside - further) / GOES_BELOW))
		paw = Vector3(cos(way) * side * far, paw.y, sin(way) * far)
	paw.y = maxf(paw.y, SwimRing.lies_at(Vector2(shoulder.x + paw.x, shoulder.z + paw.z).length(), PAW_THICK + sleeve - RING_GIVES) - shoulder.y)
	return paw


## Where a chest is in a pose, seen from where someone stands on their feet.
static func chest_of(joints: Joints) -> Transform3D:
	var body := Basis(turned(joints.lean, joints.twist + joints.roll, joints.sway))
	var squash := Springy.gives(joints.squash)
	var size := Basis.from_scale(Springy.size_of(squash))
	var at := Vector3(joints.shift, GAP + joints.hop + joints.rise + (HIPS_AT.y - float(CharacterShapes.info.soles)) * (1.0 + squash), joints.surge)
	return Transform3D(body * size, at) * Transform3D(Basis(turned(joints.chest_lean, joints.chest_twist, joints.chest_sway)), CHEST_AT - HIPS_AT)


## The same for the middle of a head.
static func head_of(joints: Joints) -> Transform3D:
	var neck := NECK + Vector3(joints.head_shift, 0.0, joints.head_ahead)
	return (chest_of(joints) * Transform3D(Basis(turned(joints.nod, joints.head_turn, joints.tilt)), neck)).orthonormalized()


static func turned(x: float, y: float, z: float) -> Quaternion:
	return Quaternion(Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ))
