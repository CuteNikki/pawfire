class_name Arms
extends RefCounted
## Where arms with elbows go, for all poses that need one of these places. Measured for a paw out of the chest and the head.

## An arm on its left side: where its upper part goes, how far it's folded, which way, and how much longer both have to be.
class Held:
	var out: float
	var swing: float
	var elbow: float
	var way: float
	var stretch: float

	func _init(out_: float, swing_: float, elbow_: float, way_: float, stretch_: float) -> void:
		out = out_
		swing = swing_
		elbow = elbow_
		way = way_
		stretch = stretch_

static var HIP := Held.new(1.2, 0.1, 1.92, -0.39, 0.35)
static var BEHIND := Held.new(0.8, 1.2, 2.2, -1.2, 0.2)
static var BELLY := Held.new(0.7, 0.0, 1.97, -0.81, 0.2)
## Both paws together ahead of the chest.
static var CLASPED := Held.new(0.64, -0.7, 1.69, -0.98, 0.15)
## Crossed, one above the other, or both would be in the same place.
static var FOLDED := Held.new(0.4, -1.4, 1.6, -1.4, 0.0)
static var FOLDED_BELOW := Held.new(0.3, -1.0, 1.4, -1.2, 0.0)
## Around both legs pulled up while sitting.
static var AROUND_KNEES := Held.new(0.62, -0.75, 0.95, -1.35, 0.6)
## Clapping: the paws apart, and together.
static var APART := Held.new(0.93, -1.17, 0.89, -1.08, 0.15)
static var TOGETHER := Held.new(0.64, -0.85, 1.72, -1.05, 0.15)
## A paw to look at, or for the other one to count on.
static var PALM := Held.new(0.55, -1.0, 1.1, -1.2, 0.12)
## Beside the cheek, for waving and threatening. With the shoulder up, or the arm goes into the head.
static var RAISED := Held.new(1.7, 0.3, 0.42, 1.26, 0.35)

## Off while there's something on the back of whoever poses, or a swim ring around it, which paws would go into: they go on the hips instead.
static var is_back_free := true


## `share` is how much of the way there, from 0 to 1.
static func left(pose: Joints, spot: Held, share := 1.0) -> void:
	if spot == BEHIND and not is_back_free: spot = HIP
	pose.left_arm = lerpf(pose.left_arm, spot.out, share)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, spot.swing, share)
	pose.left_elbow = lerpf(pose.left_elbow, spot.elbow, share)
	pose.left_elbow_way = lerpf(pose.left_elbow_way, spot.way, share)
	pose.stretch = maxf(pose.stretch, spot.stretch * share)


static func right(pose: Joints, spot: Held, share := 1.0) -> void:
	if spot == BEHIND and not is_back_free: spot = HIP
	pose.right_arm = lerpf(pose.right_arm, spot.out, share)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, spot.swing, share)
	pose.right_elbow = lerpf(pose.right_elbow, spot.elbow, share)
	pose.right_elbow_way = lerpf(pose.right_elbow_way, spot.way, share)
	pose.stretch = maxf(pose.stretch, spot.stretch * share)


static func both(pose: Joints, spot: Held, share := 1.0) -> void:
	left(pose, spot, share)
	right(pose, spot, share)


## Clapping, where `open` is how far the paws are apart, from 0 to 1.
static func clap(pose: Joints, open: float, share := 1.0) -> void:
	both(pose, TOGETHER, share)
	both(pose, APART, open * share)


static func fold(pose: Joints, share := 1.0) -> void:
	left(pose, FOLDED_BELOW, share)
	right(pose, FOLDED, share)
