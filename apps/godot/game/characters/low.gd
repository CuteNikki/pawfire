class_name Low
extends RefCounted
## Down over its feet, with knees that point out and a back that folds over them: how someone lands, and crouches.

## How far down hips get, in metres: any further and they would be in the ground.
const DEEP := 0.088
## How far out and ahead of the hips feet are then, in metres, and how far their toes are turned out, in radians.
const FEET_OUT := 0.055
const FEET_AHEAD := 0.03
const TOES_OUT := 0.45
## How far everything leans over the feet then, and how much of it the head makes up for, in radians.
const LEANS := 0.44
const FOLDS := 0.62
const LOOKS_UP := 0.4


## Hips, back and head of someone so far down, from 0 to 1. Each goes there by its own share, as the head comes after the back. `folds` is
## how much of its back folds over its knees.
static func body(pose: Joints, deep: float, hips: float, back: float, head: float, folds := 1.0) -> void:
	pose.rise = lerpf(pose.rise, -DEEP * deep, hips)
	pose.surge = lerpf(pose.surge, 0.0, hips)
	pose.lean = lerpf(pose.lean, LEANS * deep * folds, hips)
	pose.sway = lerpf(pose.sway, 0.0, hips)
	pose.chest_lean = lerpf(pose.chest_lean, FOLDS * deep * folds, back)
	pose.chest_sway = lerpf(pose.chest_sway, 0.0, back)
	pose.chest_twist = lerpf(pose.chest_twist, 0.0, back)
	pose.nod = lerpf(pose.nod, -LOOKS_UP * deep * folds, head)
	pose.tilt = lerpf(pose.tilt, 0.0, head)


## Where a foot of someone is who is so far down, as `Footwork.put` takes it.
static func foot(deep: float) -> Vector4: return Vector4(FEET_OUT * deep, FEET_AHEAD * deep, TOES_OUT * deep, 0.0)
