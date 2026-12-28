class_name Outings
extends RefCounted
## Finds out when someone sets off for another walk, from where they are at which moment. What's up to chance about it comes from the spot they
## stood on, which everyone knows exactly, however late: so they walk the same way on every screen, and nothing has to be sent for it.

## Whoever stops for less than this only turned around or bumped into something, in ms.
const SHORT := 800.0
## Whoever is on their way for this long gets into another way of walking the next time it's their turn, which is about this often, in ms, by
## the server's clock: also those who came later know when that is. How much of that is up to chance.
const LONG := 20000.0
const TURNS := 35000.0
const TURNS_VARY := 0.3
## How many of the last ones are remembered, as none may come twice in a row. More would hardly ever change anything.
const KEPT := 40
## Slower than this isn't moving at all, in m/s, and slower than this is standing: in steps, as others get to know it.
const RESTS := 0.001
const STANDS := 2

var outing := Outing.new([])
## A number for who it is, for not everyone to change at once: `Animal.who`.
var who := 0

var _chances: PackedInt64Array
var _is_new := true
var _moves := false
var _rested_at := Vector2.ZERO
var _stopped := 0.0
var _set_off := 0.0
## Below 0 until it's known.
var _turn := -1


## Where they are at a moment on the server's clock, in ms. Returns the walk they are on.
func add(time: float, pose: Pose) -> Outing:
	var moves := MovePackets.rounded(pose.speed * MovePackets.SPEED) >= STANDS
	if _is_new:
		_is_new = false
		_stopped = -INF
		_moves = moves
		# Nobody knows for how long they have been on their way
		if moves: _begin([who], -INF)
	if pose.speed < RESTS: _rested_at = Vector2(pose.x, pose.z)
	if moves == _moves:
		if moves: _go_on(time)
		return outing
	_moves = moves
	if not moves:
		_stopped = time
		return outing
	# Those far away are heard of a while after they set off
	var since := time - _rested_at.distance_to(Vector2(pose.x, pose.z)) / pose.speed * 1000.0
	if since - _stopped >= SHORT: _begin([who, _step(_rested_at.x), _step(_rested_at.y)], time)
	return outing


# As exactly as others know where they are
static func _step(at: float) -> int: return MovePackets.rounded(snappedf(at, 0.001) * MovePackets.FLAT)


func _begin(about: Array, time: float) -> void:
	_set_off = time
	_add(Rounds.seed_of(about))


func _go_on(time: float) -> void:
	var turn := _turn_at(time)
	if turn == _turn: return
	var is_known := _turn >= 0
	_turn = turn
	if is_known and time - _set_off >= LONG: _add(-1 - Rounds.seed_of([who, turn, "on"]))


# Whose turn it is comes a little earlier or later each time
func _turn_at(time: float) -> int:
	var now := floori(time / TURNS)
	return now if time >= (now + Rounds.chance_of([who, now, "turn"]) * TURNS_VARY) * TURNS else now - 1


func _add(one: int) -> void:
	_chances.append(one)
	if _chances.size() > KEPT: _chances.remove_at(0)
	outing = Outing.new(_chances.duplicate())
