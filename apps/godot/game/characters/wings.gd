class_name Wings
extends RefCounted
## How someone moves through the air, which their body follows.

## What Pawfire's rules say about flying, in m/s.
const SPEED := 9.0
const FAST := 40.0
## From how fast on it gets going, and stretches out like a hero, and how much slower it is until it stops that, in m/s.
const FLIES := 1.6
const SOARS := (SPEED + FAST) / 3.0
const LESS := 0.75
## How quickly its body follows what it does.
const EASE := 6.0
## How far it leans into a turn, for every radian a second, and the most it does, in radians.
const BANK_SHARE := 0.22
const BANK_MOST := 0.75
## How much of the way up or down its body goes along with.
const STEEP := 0.75
## Straight up, chin first, and gently down like under an umbrella.
const RISING: Dictionary[StringName, float] = {
	&"lean": 0.04, &"nod": -0.32, &"left_arm": 0.3, &"right_arm": 0.3, &"left_arm_swing": 0.2, &"right_arm_swing": 0.2,
	&"left_leg": 0.22, &"right_leg": 0.05, &"leg_spread": 0.0, &"squash": 0.07, &"tail_lift": -0.45,
}
const SINKING: Dictionary[StringName, float] = {
	&"lean": 0.06, &"nod": 0.24, &"left_arm": 1.95, &"right_arm": 1.95, &"left_arm_swing": 0.15, &"right_arm_swing": 0.15,
	&"left_leg": -0.35, &"right_leg": -0.1, &"leg_spread": 0.15, &"tail_lift": 0.4,
}

## One of hover, fly and soar.
var action := &"hover"
## Whether there's anything left of a flight.
var flew := false
var _pace := 0.0
var _climb := 0.0
var _bank := 0.0


## `speed` is over the ground and `rising` up, in m/s, and `turning` in radians a second.
func update(speed: float, rising: float, turning: float, seconds: float) -> void:
	flew = true
	var ease_ := 1.0 - exp(-EASE * seconds)
	_pace += (speed - _pace) * ease_
	_climb += (rising - _climb) * ease_
	var bank := clampf(-turning * BANK_SHARE, -BANK_MOST, BANK_MOST) * minf(1.0, _pace / FLIES / 2.0)
	_bank += (bank - _bank) * ease_
	if _pace > SOARS * (LESS if action == &"soar" else 1.0): action = &"soar"
	else: action = &"hover" if _pace <= FLIES * (1.0 if action == &"hover" else LESS) else &"fly"


## Nothing of the last flight is left for the next one.
func rest() -> void:
	flew = false
	_pace = 0.0
	_climb = 0.0
	_bank = 0.0
	action = &"hover"


## Goes along with where it's going. Changes the pose.
func steer(pose: Joints) -> void:
	var flat := absf(sin(pose.lean))
	# Around its own length when it lies in the air, and to the side when it's upright
	pose.roll += _bank * flat
	pose.sway += _bank * (1.0 - flat)
	if action != &"hover":
		var way := atan2(_climb, maxf(_pace, 1.0)) * STEEP
		pose.lean -= way
		pose.nod += way * 0.6
		return
	pose.lean_to(RISING if _climb > 0.0 else SINKING, clampf(absf(_climb) / SPEED, 0.0, 1.0))
