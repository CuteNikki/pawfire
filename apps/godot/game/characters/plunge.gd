class_name Plunge
extends RefCounted
## How water catches a fall: whoever falls in is still on their way down when their feet are where they'll stand, slower and slower, sinks on into
## their knees and comes back up. With a swim ring they go under for a moment and bob until that's over. A spring does it, from the surface on.

## How much of the speed is left once someone is in, how quickly the spring swings, in radians a second, and how much is taken out of that,
## where 1 would leave nothing to swing: for those who stand in the end, and for those with a swim ring.
const KEEPS := Vector2(0.62, 0.4)
const PACE := Vector2(9.0, 5.6)
const SOFT := Vector2(0.62, 0.3)
## How far knees give at most, and how far a swim ring dips, in metres.
const KNEES := 0.085
const DIPS := 0.24
## How much taller someone is while they are still on their way down or up, for each metre, and at most, and flatter.
const STRETCHES := 0.35
const STRETCHES_MOST := 0.045
## Slower than this nobody falls in, in m/s, and after this many seconds nothing is left of it.
const FALLS_FROM := 1.2
const LASTS := 3.0

## Seconds since then, or `INF` if there's nothing left of it.
var ago := INF

var _at := 0.0
var _speed := 0.0
var _floats := false


## Falls in at so many m/s, with feet that are so far below the surface already.
func begin(deep: float, speed: float, floats: bool) -> void:
	if speed < FALLS_FROM: return
	ago = 0.0
	_floats = floats
	_at = deep
	_speed = -speed * _of(KEEPS)


func stop() -> void:
	ago = INF
	_at = 0.0


func is_on() -> bool: return ago < INF


## Goes on for so many seconds, in which its feet got so much further down. It's the same however long frames are.
func update(fell: float, seconds: float) -> void:
	if ago == INF: return
	ago += seconds
	if ago > LASTS:
		stop()
		return
	_at += fell
	var slows := _of(SOFT) * _of(PACE)
	var swings := _of(PACE) * sqrt(1.0 - _of(SOFT) ** 2)
	var left := exp(-slows * seconds)
	var along := cos(swings * seconds)
	var across := sin(swings * seconds) / swings
	var at := left * (_at * along + (_speed + slows * _at) * across)
	_speed = left * (_speed * along - (slows * _speed + _of(PACE) ** 2 * _at) * across)
	_at = at


## How far above the place where it will be all of it is, in metres, and below that with a swim ring.
func above() -> float:
	if _floats: return _at if _at > 0.0 else DIPS * tanh(_at / DIPS)
	# Up from its knees nobody leaves the ground
	return _at if _at > 0.0 and _speed < 0.0 else 0.0


## How far its knees give, in metres.
func low() -> float: return KNEES * tanh(maxf(0.0, -_at) / KNEES) if not _floats else 0.0


## How much taller it is, as for `Joints.squash`.
func squash() -> float: return clampf(_at * STRETCHES, -STRETCHES_MOST, STRETCHES_MOST) if ago < INF else 0.0


func _of(both: Vector2) -> float: return both.y if _floats else both.x
