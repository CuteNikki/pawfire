class_name Outings
extends RefCounted
## Finds out when someone sets off for another walk, and in which way they do that. Whoever walks tells everyone the number of it. For those who
## don't, as their game or the server is older, everyone finds it out like this: what's up to chance about it comes from the spot they stood on.

## Whoever stops for less than this only turned around or bumped into something, in ms.
const SHORT := 450.0
## Whoever is on their way for this long gets into another way of walking the next time it's their turn, which is about this often, in ms, by
## the server's clock: also those who came later know when that is. How much of that is up to chance.
const LONG := 20000.0
const TURNS := 35000.0
const TURNS_VARY := 0.3
## How much it matters that the ways to walk and to run aren't the same twice in a row where someone is, against those in other weather and in the air.
const OWN := 10
## This much of it is all right, as the best of all would always be one of a few.
const ENOUGH := 3
## Slower than this isn't moving at all, in m/s, and slower than this is standing: in steps, as others get to know it.
const RESTS := 0.001
const STANDS := 2
const GAITS: Array[StringName] = [&"walk", &"run"]
const OTHERS: Array[StringName] = [&"walk rain", &"run rain", &"walk storm", &"run storm", &"walk blizzard", &"run blizzard", &"fly", &"soar"]
## Steps through all the numbers that come past every one of them.
const STEPS: Array[int] = [1, 2, 4, 7, 8, 11, 13, 14]

var outing := Outing.new()
## A number for who it is, for not everyone to change at once: `Animal.who`.
var who := 0
## Which animal they are, as each has its own ways.
var species := ""
## In which of `Animal.BAD_WEATHER` they are, if any, where they walk in ways of their own.
var weather := &""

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


# Another way than the last time, whatever they do then
func _begin(about: Array, time: float) -> void:
	_set_off = time
	var first := Rounds.seed_of(about)
	var best := 0
	var least := INF
	for i in Outing.GAITS:
		var one := _nth(first, i)
		var same := _same(one)
		if same >= least: continue
		best = one
		least = same
		if same <= ENOUGH: break
	outing = Outing.new(best)


# On the way it's only one with the same steps, or none
func _change(first: int) -> void:
	for i in Outing.GAITS:
		var one := _nth(first, i)
		if _same(one) >= OWN or not _keeps_step(one): continue
		outing = Outing.new(one, true)
		return


# All the numbers, one after the other, in an order that comes from chance
@warning_ignore("integer_division")
static func _nth(chance: int, i: int) -> int: return 1 + (chance + i * STEPS[chance / Outing.GAITS % STEPS.size()]) % Outing.GAITS


func _same(one: int) -> int:
	var same := 0
	if not outing.number: return same
	for gait: StringName in GAITS:
		if Outing.way_of(Gaits.of(gait, species), one) == outing.way(Gaits.of(gait, species)): same += OWN
	for named: StringName in OTHERS: if Outing.way_of(named, one) == outing.way(named): same += OWN if weather and named.ends_with(" " + weather) else 1
	return same


func _keeps_step(one: int) -> bool:
	for gait: StringName in GAITS:
		for number: int in [one, outing.number]:
			if Outing.name_of(Gaits.of(gait, species), number) in Outing.OTHER_STEPS: return false
	return true


func _go_on(time: float) -> void:
	var turn := _turn_at(time)
	if turn == _turn: return
	var is_known := _turn >= 0
	_turn = turn
	if is_known and time - _set_off >= LONG: _change(Rounds.seed_of([who, turn, "on"]))


# Whose turn it is comes a little earlier or later each time
func _turn_at(time: float) -> int:
	var now := floori(time / TURNS)
	return now if time >= (now + Rounds.chance_of([who, now, "turn"]) * TURNS_VARY) * TURNS else now - 1

