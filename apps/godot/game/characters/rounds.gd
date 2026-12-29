class_name Rounds
extends RefCounted
## Goes through several things over and over, in another order every time, and never the same one twice in a row. What's on
## only depends on the time and the seed, so everyone who has these sees the same, whenever they start to watch.

const MASK := 0xffffffff

## Which of them is on, how many there were before it, a number between 0 and 1 for anything else that's up to chance
## about it, and for how long it has been on, in seconds: all as of the last call of `at`.
var which := 0
var count := 0
var chance := 0.0
var since := 0.0
## From when to when the one that's on is on, for those who keep what comes out of it that long.
var starts := 0.0
var ends := 0.0

var _lengths: PackedFloat64Array
var _gap: Vector2
## How long a round is, in seconds. All of them are the same, or one would have to know those before it.
var _long := 0.0
var _round := 0
var _seed := 0
var _is_new := true
## When the round began, and from when to when in it the one that's on is on.
var _began := 0.0
var _from := 0.0
var _until := 0.0
var _turns_which: PackedInt32Array
var _turns_from: PackedFloat64Array
var _turns_chance: PackedFloat64Array


## `lengths` is how long each of them takes, and `gap` how much longer it stays until the next one, at least and at most.
func _init(lengths: PackedFloat64Array, gap := Vector2.ZERO) -> void:
	_lengths = lengths
	_gap = gap
	for length: float in lengths: _long += length
	_long += lengths.size() * (_least() + _most()) / 2.0


func _least() -> float:
	return snappedf(_gap.x, 0.0001)


func _most() -> float:
	return snappedf(_gap.y, 0.0001)


func at(seed_: int, time: float) -> Rounds:
	# Most of the time it's still the same one
	var into := time - _began
	if seed_ == _seed and into >= _from and into < _until and not _is_new:
		since = into - _from
		return self
	var now := floori(time / _long)
	if _is_new or now != _round or seed_ != _seed:
		_shuffle(seed_, now)
		_round = now
		_seed = seed_
		_is_new = false
	_began = now * _long
	var passed := time - _began
	var index := _turns_from.size() - 1
	while index > 0 and _turns_from[index] > passed: index -= 1
	which = _turns_which[index]
	chance = _turns_chance[index]
	_from = _turns_from[index]
	_until = _turns_from[index + 1] if index + 1 < _turns_from.size() else _long
	since = passed - _from
	starts = _began + _from
	ends = _began + _until
	count = now * _lengths.size() + index
	return self


func _shuffle(seed_: int, now: int) -> void:
	var order := _order_of(seed_, now)
	var length := order.size()
	# Two of them could only change places by coming twice in a row
	if length > 2 and order[0] == _order_of(seed_, now - 1)[length - 1]:
		var first := order[0]
		order[0] = order[1]
		order[1] = first
	var random := Chance.new(seed_of([seed_, now, "gaps"]))
	var from := 0.0
	var more := 0.0
	_turns_which = order
	_turns_from.resize(length)
	_turns_chance.resize(length)
	for i in length:
		_turns_from[i] = from
		_turns_chance[i] = random.next()
		# What one of them stays longer than usual, the next one stays shorter, for the round to end in time
		if i % 2: more = -more
		elif i == length - 1: more = 0.0
		else: more = (random.next() - 0.5) * (_most() - _least())
		from += _lengths[order[i]] + (_least() + _most()) / 2.0 + more


func _order_of(seed_: int, now: int) -> PackedInt32Array:
	var order := PackedInt32Array(range(_lengths.size()))
	if order.size() < 3: return order
	var random := Chance.new(seed_of([seed_, now]))
	for i in range(order.size() - 1, 0, -1):
		var other := int(random.next() * (i + 1))
		var kept := order[i]
		order[i] = order[other]
		order[other] = kept
	return order


## A number out of anything, the same one on every screen. Only whole numbers and texts.
static func seed_of(parts: Array) -> int:
	var hashed := 0x811c9dc5
	var text := " ".join(parts.map(str))
	for i in text.length(): hashed = ((hashed ^ text.unicode_at(i)) * 0x01000193) & MASK
	return hashed


## One number between 0 and 1 for that, always the same.
static func chance_of(parts: Array) -> float:
	return Chance.new(seed_of(parts)).next()


## Random numbers that are the same everywhere for the same seed, as `createRandom` of Pawfire's rules gives them.
class Chance:
	var _state: int

	func _init(seed_: int) -> void:
		_state = seed_ & MASK

	func next() -> float:
		_state = (_state + 0x6d2b79f5) & MASK
		var t := ((_state ^ (_state >> 15)) * (1 | _state)) & MASK
		t = ((t + ((t ^ (t >> 7)) * (61 | t))) & MASK) ^ t
		return ((t ^ (t >> 14)) & MASK) / 4294967296.0
