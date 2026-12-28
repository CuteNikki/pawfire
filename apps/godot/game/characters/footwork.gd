class_name Footwork
extends RefCounted
## Where feet go while someone stays where they are: in steps that stand still on the ground, or in the air on their way to the next one.

## A foot is lifted this high for a step, in metres, takes this much of a count for it, and is over its new place a little before it's down.
const STEP_UP := 0.045
const STEP_TAKES := 0.46
const ARRIVES := 0.85
## And this high for touching the ground beside it.
const TAP_UP := 0.035
## A foot that's far out is tipped onto its toes by this at most, or its heel would push fur into the hip.
const TAP_TIPS := -0.2
## How far a knee folds for each metre that its foot goes up.
const KNEE_FOLDS := 13.0
## No leg reaches further than this from where it stands, as the sine of its way.
const FURTHEST := 0.56
## How much of the way a leg in the air goes along when the hips go over the other one. It would stay behind without that, and come through
## a skirt.
const WITH_HIPS := 0.9
## A leg that points ahead doesn't get aside by going out any further, so it counts as no higher than this, as the cosine of its swing.
const STILL_HANGS := 0.75
const SOLE_LONG := LegJoints.TOES.z - LegJoints.HEEL.z

## On while only what follows the rest is asked for, which no leg does: it would be worked out for nothing.
static var is_off := false


## Puts a foot somewhere, `up` metres above the ground. Of `spot`, x is how far out to its own side it is and y how far ahead, both in
## metres from where it always stands, z how far its toes are turned out, and w how far it's tipped, in radians: up on its heel, or below 0
## on its toes. The body has to be where it goes before that, as the foot stays where it is.
static func put(pose: Joints, is_left: bool, spot: Vector4, up := 0.0) -> void:
	if is_off: return
	var out := asin(clampf(spot.x / LegJoints.LENGTH, -FURTHEST, FURTHEST))
	var back := (pose.surge - spot.y) / LegJoints.LENGTH
	var swing := asin(clampf(back, -FURTHEST, FURTHEST))
	# Flat on the ground, wherever its leg points
	var toes := spot.w + swing
	var sine := sin(swing)
	var lowest := -LegJoints.LENGTH * sqrt(1.0 - sine * sine) - (LegJoints.TOES.z if toes < 0.0 else LegJoints.HEEL.z) * sine
	if (toes < 0.0) == (spot.w > 0.0): lowest -= SOLE_LONG * absf(sin(spot.w))
	var lift := -LegJoints.LENGTH - lowest + up
	if is_left:
		pose.left_leg = swing
		pose.left_leg_out = out
		pose.left_leg_turn = spot.z
		pose.left_toes = toes
		pose.left_lift = lift
		pose.left_knee = up * KNEE_FOLDS
	else:
		pose.right_leg = swing
		pose.right_leg_out = out
		pose.right_leg_turn = spot.z
		pose.right_toes = toes
		pose.right_lift = lift
		pose.right_knee = up * KNEE_FOLDS


## Steps from one spot to the next, one for each count: it leaves when the count begins and is there in the middle of it.
static func walk(pose: Joints, is_left: bool, count: float, spots: Array[Vector4], height := STEP_UP) -> void:
	if is_off: return
	var now := int(count)
	var to := spots[now % spots.size()]
	var from := spots[(now + spots.size() - 1) % spots.size()]
	if from == to:
		put(pose, is_left, to)
		return
	var gone := minf(1.0, (count - now) / STEP_TAKES)
	put(pose, is_left, from.lerp(to, Poses.smooth(0.0, ARRIVES, gone)), sin(gone * PI) * height)


## Takes a leg off the ground, as far as `share` says from 0 to 1: how far back it swings, how far out, how far its knee and its toes are
## folded, and how high its foot is drawn up. The body has to be where it goes before that.
static func raise(pose: Joints, is_left: bool, share: float, swing: float, knee: float, lift := 0.03, out := 0.0, toes := 0.0) -> void:
	if share <= 0.0 or is_off: return
	out += pose.shift / (LegJoints.LENGTH * maxf(STILL_HANGS, cos(swing))) * (WITH_HIPS if is_left else -WITH_HIPS)
	if is_left:
		pose.left_leg = lerpf(pose.left_leg, swing, share)
		pose.left_leg_out = lerpf(pose.left_leg_out, out, share)
		pose.left_toes = lerpf(pose.left_toes, toes, share)
		pose.left_lift = lerpf(pose.left_lift, lift, share)
		pose.left_knee = lerpf(pose.left_knee, knee, share)
	else:
		pose.right_leg = lerpf(pose.right_leg, swing, share)
		pose.right_leg_out = lerpf(pose.right_leg_out, out, share)
		pose.right_toes = lerpf(pose.right_toes, toes, share)
		pose.right_lift = lerpf(pose.right_lift, lift, share)
		pose.right_knee = lerpf(pose.right_knee, knee, share)


## Its heel comes up, and its knee gives: the foot that carries nothing.
static func rest_on_toes(pose: Joints, is_left: bool, share: float, turned := 0.0) -> void:
	put(pose, is_left, Vector4(0.0, 0.0, turned * share, -0.5 * share))


## The foot that carries nothing touches the ground further out, and comes back over the ground: by `share` of the way `out`, in metres,
## with its toes turned out by `turned`. It's off the ground before it goes anywhere.
static func tap(pose: Joints, is_left: bool, share: float, out: float, turned := 0.0) -> void:
	var gone := smoothstep(0.0, 1.0, share)
	put(pose, is_left, Vector4(out * gone, 0.0, turned * gone, TAP_TIPS * gone), sin(share * PI) * TAP_UP)


## Legs that hang down in the water, whatever they were doing on the ground.
static func hang(pose: Joints) -> void:
	pose.left_leg_out = 0.0
	pose.right_leg_out = 0.0
	pose.left_leg_turn = 0.0
	pose.right_leg_turn = 0.0
	pose.left_knee = 0.0
	pose.right_knee = 0.0
	pose.left_toes = 0.0
	pose.right_toes = 0.0
	pose.left_lift = 0.0
	pose.right_lift = 0.0
	pose.rise = 0.0
	pose.loose = 0.0
