class_name LandBeach
extends LandField
## Height of the ground as if the beach went on evenly into the sea: hills, level ground around the camp, the river, and what
## was made level.

## The ground is this high where there are no hills.
const LEVEL := 1.6
const ROLLING := 0.22
const SEABED := Land.SEABED
## Around the middle of a bridge the ground is as high as its ends, up to where it's as usual, in metres.
const CROSSING_INNER := 6.5
const CROSSING_OUTER := 12.0
const CROSSING_HEIGHT := 1.27 - 0.02
## The beach a way leads to is flat and full of sand, all of it up to `STRAND_INNER` metres away and none past `STRAND_OUTER`,
## with edges that waver by up to `STRAND_UNEVEN`. It rises from `STRAND_LOW` by the water by `STRAND_SLOPE` for every metre,
## up to `STRAND_HIGH`.
const STRAND_INNER := 8.0
const STRAND_OUTER := 17.0
const STRAND_UNEVEN := 9.0
const STRAND_LUMPS := 6.0
const STRAND_LOW := 0.3
const STRAND_SLOPE := 0.04
const STRAND_HIGH := 0.74
const STRAND_REACH := STRAND_OUTER + STRAND_UNEVEN
## Where the beach begins and where the seabed does, in metres from the coast. Some beaches are narrower than others.
const BEACH_WIDE := 12.0
const BEACH_NARROW := 6.0
const BEACH_OUT := 13.0
## Beaches slope down gently at some places and steeply at others, but no spot this close to the coast or on land is ever
## under deep water, and all of those further out than the other one are.
const NEVER_DEEP := 1.0
const ALWAYS_DEEP := 4.9
## Corners closer to land than that were never looked at before there were hills.
const SEEN_FROM := -7.0
## A hill is so flat further away than so many times its spread that it changes nothing, not even the last digit.
const HILL_REACH := 6.1

## What matters in a square, besides land and sea: any of these.
const NEAR_CROSSING := 1
const NEAR_LEVELED := 2
const NEAR_STRAND := 4
const NEAR_RIVER := 8
const KNOWN := 16


class Hill:
	extends Point
	var height: float
	var spread: float


## Ground that is made level, all of it up to `inner` metres away and none past `outer`.
class Leveled:
	extends Point
	var inner: float
	var outer: float
	var height: float


var coast: LandCoast
var river: River
var hills: Array[Hill] = []
## The middles of the bridges.
var crossings: Array[Point] = []
## What is made level, and how high it is there.
var leveled: Array[Leveled] = []
var springs: Array[Spring] = []
## Where the beach is that a way leads to.
var strand: Point
var shift_x: float
var shift_z: float

var _strand_noise: LandNoise
var _level_from: float
var _level_to: float
var _dry_at_camp: float
## For squares of `LandCoast.BLOCK`: what matters there, and the hills that reach it.
var _blocks: int
var _matters: PackedByteArray
var _hills: Array[PackedFloat64Array] = []
## In Pawfire some corners are worked out before there are hills and bridges, while it looks for the open sea, and they stay
## as they were then. So they have to be the same here: `seen` has a 1 for each square metre that was looked at.
var seen: PackedByteArray
var seen_side: int
## Of an island whose corners are all known: the ground, which the beach is a part of where it has no height of its own.
var ground: LandField
## The corners that were worked out anew once everything had its place, as a 1 for each.
var _anew: PackedByteArray
var _is_early := true


func _init(its_coast: LandCoast, its_river: River, plan: Dictionary, shift: Point, seed: int) -> void:
	super(its_coast.half)
	coast = its_coast
	river = its_river
	shift_x = shift.x
	shift_z = shift.z
	_strand_noise = LandNoise.new(seed + 3, ceili(half / STRAND_LUMPS) + 1)
	_level_from = plan.level[0]
	_level_to = plan.level[1]
	_dry_at_camp = plan.core * 0.6
	_blocks = coast._blocks
	seen_side = int(half) * 2 + 1
	_anew.resize(side * side)
	forget_squares()


## After anything changed that matters around it.
func forget_squares() -> void:
	_matters.resize(_blocks * _blocks)
	_matters.fill(0)
	_hills.clear()
	_hills.resize(_blocks * _blocks)


## From now on there are hills and bridges.
func settle_hills(its_hills: Array[Hill]) -> void:
	hills = its_hills
	_is_early = false
	forget_squares()


## Works out all corners anew that are close enough to any of these spots, with x, z and how far for each.
func renew(changed: PackedFloat64Array) -> void:
	forget_squares()
	for k in range(0, changed.size(), 3):
		var x := changed[k]
		var z := changed[k + 1]
		var reach := changed[k + 2]
		for row in range(maxi(0, ceili((z - reach + half) * 2)), mini(side - 1, floori((z + reach + half) * 2)) + 1):
			var dz := row * Land.CELL - half - z
			for column in range(maxi(0, ceili((x - reach + half) * 2)), mini(side - 1, floori((x + reach + half) * 2)) + 1):
				var dx := column * Land.CELL - half - x
				if sqrt(dx * dx + dz * dz) > reach: continue
				var i := row * side + column
				_anew[i] = 1
				values[i] = NAN


## Whether a corner was worked out anew.
func is_anew(i: int) -> bool:
	return _anew[i] == 1


## How much a spot belongs to the beach that a way leads to, from 0 to 1.
func on_strand(x: float, z: float) -> float:
	if not strand: return 0.0
	var away := Exact.hypot(x - strand.x, z - strand.z)
	if away > STRAND_REACH: return 0.0
	var wavers := (_strand_noise.at(x / STRAND_LUMPS, z / STRAND_LUMPS) - 0.5) * STRAND_UNEVEN
	return 1 - smoothstep(STRAND_INNER, STRAND_OUTER, away + wavers)


## Whether a corner was looked at before there were hills.
func _was_seen(column: int, row: int) -> bool:
	if seen.is_empty() or column & row & 1 or _anew[row * side + column]: return false
	return seen[(row >> 1) * seen_side + (column >> 1)] == 1


## Whether there's nothing but the seabed in a square.
func is_seabed(block: int) -> bool:
	var matters := _matters[block]
	if matters == 0: matters = _look_around(block)
	return matters & (NEAR_LEVELED | NEAR_STRAND) == 0 and coast.low(block) >= BEACH_OUT


## Whether it matters in a square how far the coast is: not out at sea, and not far inland.
func is_coast_needed(block: int) -> bool:
	return coast.low(block) < BEACH_OUT and (coast.high(block) >= -BEACH_WIDE or _matters[block] & NEAR_STRAND != 0)


## Finds out what matters in a square.
func _look_around(block: int) -> int:
	var x := (block % _blocks + 0.5) * LandCoast.BLOCK - half
	var z := (block / _blocks + 0.5) * LandCoast.BLOCK - half
	var reach := LandCoast.BLOCK_REACH
	var found := KNOWN
	for one in crossings: if Exact.hypot(one.x - x, one.z - z) < CROSSING_OUTER + reach: found |= NEAR_CROSSING
	for one in leveled: if Exact.hypot(one.x - x, one.z - z) < one.outer + reach: found |= NEAR_LEVELED
	for one in springs:
		if Exact.hypot(one.x - x, one.z - z) < Spot.SPRING.radius + Spot.SPRING.shore + reach: found |= NEAR_LEVELED
	if strand and Exact.hypot(strand.x - x, strand.z - z) < STRAND_REACH + reach: found |= NEAR_STRAND
	if river and not river.is_far_from(x, z): found |= NEAR_RIVER
	var close := PackedFloat64Array()
	for hill in hills:
		if Exact.hypot(hill.x - x, hill.z - z) > hill.spread * HILL_REACH + reach: continue
		close.append_array([hill.x, hill.z, hill.height, hill.spread * hill.spread])
	_hills[block] = close
	_matters[block] = found
	return found


func _work_out(column: int, row: int) -> float:
	if ground: return ground.values[row * side + column]
	return raw(column, row, _is_early or _was_seen(column, row))


## How high it is at a corner. `early` is how it was before there were hills and bridges.
func raw(column: int, row: int, early: bool) -> float:
	var x := column * Land.CELL - half
	var z := row * Land.CELL - half
	var block := mini(_blocks - 1, row >> 4) * _blocks + mini(_blocks - 1, column >> 4)
	var matters := _matters[block]
	if matters == 0: matters = _look_around(block)
	var height := SEABED
	var from_middle := sqrt(x * x + z * z)
	var to_coast := INF
	# Far out there's nothing but the seabed
	if coast.low(block) < BEACH_OUT:
		to_coast = coast.corner(row * side + column) if is_coast_needed(block) else -BEACH_WIDE
	if to_coast < BEACH_OUT or from_middle < _dry_at_camp:
		var land := LEVEL
		if not early:
			var close := _hills[block]
			for k in range(0, close.size(), 4):
				var dx := x - close[k]
				var dz := z - close[k + 1]
				land += close[k + 2] * exp(-(dx * dx + dz * dz) / close[k + 3])
		var px := x + shift_x
		var pz := z + shift_z
		land += (sin(px * 0.31) * cos(pz * 0.27) + sin(px * 0.13 + pz * 0.19)) * ROLLING
		if from_middle < _level_to:
			var flat := 1 - smoothstep(_level_from, _level_to, from_middle)
			land = land * (1 - flat) + LEVEL * flat
		if matters & NEAR_CROSSING and not early:
			for crossing in crossings:
				var part := 1 - smoothstep(CROSSING_INNER, CROSSING_OUTER, Exact.hypot(x - crossing.x, z - crossing.z))
				land = land * (1 - part) + CROSSING_HEIGHT * part
		# Always all of it at the camp, which stays dry
		var dry := minf(to_coast, -BEACH_WIDE if from_middle < _dry_at_camp else to_coast)
		if dry > -BEACH_WIDE:
			# Some of the coast slopes down gently, and some of it doesn't
			var gentle := sin(px * 0.047 + sin(pz * 0.031) * 2) * 0.5 + 0.5
			var from := BEACH_NARROW + (BEACH_WIDE - BEACH_NARROW) * gentle
			var sea := smoothstep(-from, BEACH_OUT, dry)
			height = land * (1 - sea) + SEABED * sea
		else: height = land
	if not early:
		if matters & NEAR_STRAND and height > 0:
			height += (minf(minf(height, STRAND_LOW - to_coast * STRAND_SLOPE), STRAND_HIGH) - height) * on_strand(x, z)
		if matters & NEAR_LEVELED:
			for one in leveled:
				var level := 1 - smoothstep(one.inner, one.outer, Exact.hypot(x - one.x, z - one.z))
				height += (one.height - height) * level
			for spring in springs:
				var info := Spot.SPRING
				height -= (info.below + info.deep) * (1 - smoothstep(
					info.radius - info.shore, info.radius + info.shore / 2, Exact.hypot(x - spring.x, z - spring.z)
				))
	if matters & NEAR_RIVER and height > -River.BED:
		var to_water := river.away(x, z, NO_BRIDGES if early else crossings)
		if to_water < river.banks: height = River.carve(height, to_water, river.banks)
	return height


const NO_BRIDGES: Array[Point] = []
