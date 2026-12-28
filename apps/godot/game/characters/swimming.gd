class_name Swimming
extends RefCounted
## Someone in deep water without a swim ring: they keep their chin above it with all four paws, for a while. They get tired first, with enough
## time left to turn around, and only then go under. Out of the deep it all comes back, faster than it went.

## For how many seconds someone can swim, and from when on they get tired.
const LASTS := 13.0
const TIRES := 5.0
## How much faster than that they recover.
const RECOVERS := 2.5
## How much slower they are in the end.
const SLOWER := 0.35
## How quickly paws go around, in radians a second, and how much more on their way.
const PADDLES := 6.2
const PADDLES_MORE := 2.6
## How much higher all that paddling keeps them than standing in it would, in metres, for their mouth to be out of the water.
const KEEPS_UP := 0.075
## How far down someone bobs, how much further when they're tired, in metres, and how quickly.
const BOBS := 0.02
const BOBS_TIRED := 0.05
const BOB_PACE := 2.9

## For how long they have been swimming, in seconds, less what they recovered from.
var time := 0.0
## Where their paws are, in radians.
var _beat := 0.0


func update(swims: bool, speed: float, seconds: float) -> void:
	time = clampf(time + seconds, 0.0, LASTS) if swims else maxf(0.0, time - seconds * RECOVERS)
	if swims: _beat += seconds * (PADDLES + PADDLES_MORE * minf(1.0, speed / 2.0))


## Washed ashore, or put somewhere else.
func rest() -> void: time = 0.0


## From 0 to 1 once nothing is left.
func tired() -> float: return smoothstep(TIRES, LASTS, time)


func is_tired() -> bool: return time > TIRES


func is_over() -> bool: return time >= LASTS


## Changes the pose: one paw after the other pulls the water down in front of its chest, legs kick, and the head stays up.
func paddle(pose: Joints, speed: float) -> void:
	var goes := minf(1.0, speed / 2.0)
	var tires := tired()
	Poses.kick(pose, _beat / 2.4, 0.25)
	pose.surge = 0.0
	pose.shift = 0.0
	pose.lean = 0.1 + goes * 0.24
	pose.chest_lean = 0.04 + goes * 0.06
	pose.nod = -(pose.lean + pose.chest_lean) * 0.85 - 0.1 - tires * 0.12
	# Out of its rhythm, and sometimes almost under
	var gasps := maxf(0.0, sin(_beat * 0.37)) * tires
	pose.hop = KEEPS_UP + sin(_beat * BOB_PACE / PADDLES) * BOBS - tires * BOBS_TIRED * 0.5 - gasps * BOBS_TIRED
	pose.rise = 0.0
	pose.twist = sin(_beat) * 0.07
	pose.chest_twist = sin(_beat) * (0.12 + tires * 0.06)
	pose.sway = sin(_beat - 0.5) * (0.04 + tires * 0.07)
	pose.chest_sway = 0.0
	pose.tilt = sin(_beat * 0.5) * tires * 0.09
	for is_left: bool in [true, false]:
		var at := _beat + (0.0 if is_left else PI)
		# Ahead just below the surface, down, and back up close to the chest
		var arm := 1.12 + cos(at) * (0.42 + tires * 0.14)
		var swing := -1.0 + sin(at) * 0.42
		var elbow := 0.75 - sin(at - 0.6) * 0.5
		if is_left: Landing.left_arm(pose, 1.0, arm, swing, elbow, 0.5)
		else: Landing.right_arm(pose, 1.0, arm, swing, elbow, 0.5)


## Puffing, or with eyes shut from all that work.
static var _PUFFS := Expressions.Beat.new(&"open", &"oh", 0.0)
static var _WORKS := Expressions.Beat.new(&"squeezed", &"pout", 0.0)
func face() -> Expressions.Beat: return _WORKS if sin(_beat * 0.37 + 0.8) > 0.2 else _PUFFS
