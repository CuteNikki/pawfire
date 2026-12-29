class_name LegJoints
extends RefCounted
## How a leg stands, swings and bends. Its upper part goes with the hip, and its foot is a joint of its own, with soft fur or cloth between
## the two: so a short leg like that has a knee and an ankle, though nobody sees a bone in it.

const LENGTH := 0.183
## Where it bends, and what a foot tips over, seen from the hip: on its toes and on its heel. And the tip of its toes,
## and the middle of its sole.
const KNEE := Vector3(0, -0.085, 0)
const TOES := Vector3(0, -LENGTH, 0.085)
const HEEL := Vector3(0, -LENGTH, -0.055)
const TIP := Vector3(0, -LENGTH + 0.03, 0.125)
const SOLE := Vector3(0, -LENGTH, 0.02)
## A leg that's out to the side by up to so many radians still stands on all of its sole, and further out than the second it's in the air.
const STANDS_OUT := Vector2(0.35, 0.65)
## The upper part of a leg does this much of what lifts its foot, or fur between the two would be in a sharp fold.
const THIGH_LIFTS := 0.5


## Which way it points: how far back it swings, how far out to its own side, and how far its toes are turned out, in radians. `spread` is
## the same as that for one that hangs down, and for one that's ahead it's how far out that is. `side` is 1 for the left one.
static func turned(side: float, swing: float, spread: float, out: float, turn: float) -> Quaternion:
	var way := Quaternion(Basis.from_euler(Vector3(swing, spread * side, 0.0), EULER_ORDER_YXZ))
	if out: way = Quaternion(Vector3.BACK, out * side) * way
	if turn: way *= Quaternion(Vector3.UP, turn * side)
	return way


## Where its foot is, seen from its hip and against where the rest of the leg has it. `lift` is how far it's drawn up, in metres and the
## way that's up for this leg, and `stands` is from 0 to 1.
static func foot(side: float, lift: Vector3, toes: float, knee: float, out: float, stands: float) -> Transform3D:
	var placed := Transform3D.IDENTITY
	if toes: placed = _around(TOES if toes < 0.0 else HEEL, Quaternion(Vector3.LEFT, toes))
	if out:
		var flat := stands * (1.0 - smoothstep(STANDS_OUT.x, STANDS_OUT.y, absf(out)))
		placed = _around(SOLE, Quaternion(Vector3.FORWARD, out * side * flat)) * placed
		placed.origin.y -= LENGTH * (1.0 - cos(out)) * flat
	if knee:
		placed = _around(KNEE, Quaternion(Vector3.RIGHT, knee)) * placed
		# Its toes would be in the ground, as they're far ahead of the shin
		placed.origin.y += maxf(0.0, -LENGTH - minf((placed * TIP).y, (placed * HEEL).y))
	placed.origin += lift * (1.0 - THIGH_LIFTS)
	return placed


static func _around(at: Vector3, turn: Quaternion) -> Transform3D:
	return Transform3D(Basis(turn), at - turn * at)


## What a leg has to do for its foot to be `ahead` of where it stands and `up` from there, in metres, with its toes up by `tip` radians,
## or its heel below 0. As how far it swings, how far its foot tips, and how far that's lifted.
static func standing(ahead: float, up: float, tip: float) -> Vector3:
	# What's on the ground is its heel or its toes, which are where they were while it was flat
	var on := TOES.z if tip < 0.0 else HEEL.z
	var over := TOES.z
	var swing := _swing_to(ahead + on - (on - over) * cos(tip), over)
	if tip + swing > 0.0:
		over = HEEL.z
		swing = _swing_to(ahead + on - (on - over) * cos(tip), over)
	return Vector3(swing, tip + swing, up - LENGTH + LENGTH * cos(swing) + over * sin(swing) - (on - over) * sin(tip))


# How far back a leg swings for a point of its sole, so far ahead in it, to be so far ahead
static func _swing_to(ahead: float, on: float) -> float:
	return atan2(on, LENGTH) - asin(clampf(ahead / sqrt(LENGTH * LENGTH + on * on), -1.0, 1.0))
