class_name Springy
extends RefCounted
## How a whole body gives: taller and thinner, or flatter and wider, from its feet up and always with the same volume. A pose only says how much,
## with `Joints.squash`: 0.05 is 5 % taller, and -0.05 is 5 % flatter. A spring takes the body there and a little too far, so there's no need to
## time what comes after. What's done here on top comes from how someone moves, whatever they do meanwhile.

## No body gives more than this, whatever is asked for.
const MOST := 0.13
## And this much is the most for a pose on the ground, as that may stay for a while.
const MOST_IN_POSES := 0.07
## How much of it a head joins in, or faces would look odd.
const HEAD := 0.45
## And everyone, for those who want less motion.
const CALMER := 0.35
## How much of what a pose asks for is left for those who pat, hug or get patted.
const TOUCHED := 0.5
## How quickly the spring swings, in radians a second, and how much of that is taken out: nothing would be left to swing at 1.
const PACE := 26.0
const SOFT := 0.42
## As late as it is for something slow, in seconds.
const LATE := 2.0 * SOFT / PACE
## Closer than this it's there.
const THERE := 0.00002

## Down before a jump, and how soon that's the most, in seconds. Down after one, and after a long fall, and when that's the most.
const PUSHES := 0.17
const PUSHES_AT := 0.035
const LANDS := 0.15
const LANDS_HARD := 0.11
const LANDS_AT := 0.032
const LANDS_HARDER_AT := 0.012
## After this long nothing is left of either, in seconds.
const OVER := 1.0
## For each m/s that someone is still faster or slower than they were, and for each radian a second that they turn beyond so many.
const SPEEDS_UP := 0.011
const SPEEDS_UP_MOST := 0.035
const TURNS := 0.007
const TURNS_FROM := 2.5
const TURNS_MOST := 0.02

var _speed := 0.0


## The size of what gives by this much, on each side. The volume stays.
static func size_of(gives: float) -> Vector3:
	var wide := 1.0 / sqrt(1.0 + gives)
	return Vector3(wide, 1.0 + gives, wide)


## What becomes of what was asked for.
static func gives(squash: float) -> float: return MOST * tanh(squash / MOST) * (CALMER if WeatherNow.less_motion else 1.0)


## The same for what a pose asks for on the ground.
static func of_pose(squash: float) -> float: return MOST_IN_POSES * tanh(squash / MOST_IN_POSES)


## Where the spring is so many seconds later, on its way from `from` to `to`. It's the same however long frames are.
func go(from: float, to: float, seconds: float) -> float:
	var off := from - to
	if absf(off) < THERE and absf(_speed) < THERE * PACE:
		_speed = 0.0
		return to
	const SLOWS := SOFT * PACE
	var swings := PACE * sqrt(1.0 - SOFT * SOFT)
	var left := exp(-SLOWS * seconds)
	var along := cos(swings * seconds)
	var across := sin(swings * seconds) / swings
	var at := to + left * (off * along + (_speed + SLOWS * off) * across)
	_speed = left * (_speed * along - (SLOWS * _speed + PACE * PACE * off) * across)
	return at


func rest() -> void: _speed = 0.0


## For someone who pushed off the ground so many seconds ago.
static func push(ago: float) -> float: return -PUSHES * Poses.knock(ago, PUSHES_AT) if ago < OVER else 0.0


## For someone who landed so many seconds ago, up to 1 for `hard`.
static func landing(ago: float, hard: float) -> float:
	if ago >= OVER: return 0.0
	return -(LANDS + LANDS_HARD * hard) * Poses.knock(ago, LANDS_AT + LANDS_HARDER_AT * hard)


## For someone who is `faster` than a moment ago, in m/s, and turns, in radians a second.
static func effort(faster: float, turning: float) -> float:
	return -minf(absf(faster) * SPEEDS_UP, SPEEDS_UP_MOST) - clampf((absf(turning) - TURNS_FROM) * TURNS, 0.0, TURNS_MOST)
