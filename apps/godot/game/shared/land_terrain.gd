class_name LandTerrain
extends LandField
## Height of the ground, without docks and bridges. Under water it stays shallow for a while, and then it suddenly gets deep.
## Deep water is always a part of the open sea: holes in the shallows of a bay are filled up.

## The shallows: down to `SHALLOW_BEACH` the beach just goes on, and then it levels off until it's almost `WADE_DEPTH` deep.
const SHALLOW_BEACH := 0.35
const SHALLOW_FLOOR := 0.6
const SHALLOW_ROOM := SHALLOW_FLOOR - SHALLOW_BEACH
## Where they end, as how deep the beach would be there if it went on, and where the seabed is reached again.
const DROP_FROM := 1.6
const DROP_TO := 2.4
## How deep holes in the shallows are at most, in metres.
const FILLED := 0.6
## Square metres in one square of `LandCoast.BLOCK`, in a row.
const METRES := LandCoast.BLOCK
## The ground around shelters: how far below them it is, for all of their step to show, how far it's level past that, which has
## to be more than one of the squares it's made of, and how far it takes to be as before, in metres.
const AROUND_BELOW := 0.07
const AROUND_MARGIN := 0.75
const AROUND_SLOPE := 1.25

var beach: LandBeach
## A 1 for every square metre that is deep and a part of the open sea, `metres` in a row, and for every one that is deep.
var open: PackedByteArray
var metres: int
var _deep: PackedByteArray
## What is deep, but not a part of the open sea.
var _cut_off := PackedInt32Array()
var _scratch: PackedFloat32Array = [0.0]
## As high as the seabed is, with half of the digits.
var _seabed: PackedFloat32Array


func _init(its_beach: LandBeach) -> void:
	super(its_beach.half)
	beach = its_beach
	metres = beach.seen_side


func _work_out(column: int, row: int) -> float:
	var own := shallows(beach.corner(row * side + column))
	if own > -FILLED: return own
	return own if open[((row + 1) >> 1) * metres + ((column + 1) >> 1)] else -FILLED


## The same as for any field, but most of the sea is nothing but its bed, whose height is known. Only from one square up to
## another one, if those are there.
func finish_row(row: int, begins := 0, ends := -1) -> void:
	var cells := LandCoast.BLOCK_CELLS
	var blocks := beach.coast._blocks
	var is_last := row == blocks - 1
	if _seabed.is_empty():
		_seabed.resize(cells + 1)
		_seabed.fill(shallows(Land.SEABED))
	for block_column in range(begins, ends if ends >= 0 else blocks):
		var wide := cells + 1 if block_column == blocks - 1 else cells
		var first_row := row * cells
		var first := block_column * cells
		var is_seabed := beach.is_seabed(row * blocks + block_column) and _is_all_open(row, block_column)
		if not is_seabed and beach.is_coast_needed(row * blocks + block_column):
			beach.coast.finish_block(row * blocks + block_column)
		for at_row in range(first_row, first_row + cells + (1 if is_last else 0)):
			var begin := at_row * side + first
			if is_seabed:
				for i in range(begin, begin + wide): values[i] = _seabed[0]
				continue
			for i in range(begin, begin + wide):
				if is_nan(values[i]): values[i] = _work_out(i - at_row * side, at_row)


## Whether all of a square belongs to the open sea.
func _is_all_open(row: int, column: int) -> bool:
	for at_row in range(row * METRES, row * METRES + METRES + 1):
		var begin := at_row * metres + column * METRES
		var closed := open.find(0, begin)
		if closed >= 0 and closed <= begin + METRES: return false
	return true


## What becomes of the beach under water.
static func shallows(height: float) -> float:
	if height > -SHALLOW_BEACH: return height
	var shallow := SHALLOW_BEACH + SHALLOW_ROOM * (1 - exp((height + SHALLOW_BEACH) / SHALLOW_ROOM))
	var drop := smoothstep(DROP_FROM, DROP_TO, -height)
	return -(shallow + (maxf(-height, SHALLOW_FLOOR - Land.SEABED / 2) - shallow) * drop)


func _is_deep(height: float) -> bool:
	# As it is with half of the digits
	_scratch[0] = height
	return shallows(_scratch[0]) <= -FILLED


## Finds the open sea, before there are hills.
## `breathe` may let frames pass meanwhile.
func find_sea(breathe: Callable) -> void:
	var coast := beach.coast
	var deep := PackedByteArray()
	deep.resize(metres * metres)
	var blocks := coast._blocks
	for block in blocks * blocks:
		if block % blocks == 0: await breathe.call()
		if coast.high(block) < LandBeach.NEVER_DEEP: continue
		var first_row := block / blocks * METRES
		var first_column := block % blocks * METRES
		var is_all := coast.low(block) > LandBeach.ALWAYS_DEEP
		for row in range(first_row, first_row + METRES):
			for column in range(first_column, first_column + METRES):
				if is_all:
					deep[row * metres + column] = 1
					continue
				var away := coast.corner(row * 2 * side + column * 2)
				if away < LandBeach.NEVER_DEEP: continue
				if away > LandBeach.ALWAYS_DEEP or _is_deep(beach.raw(column * 2, row * 2, true)):
					deep[row * metres + column] = 1
	# The last row and column are the edge of the sea
	for i in metres:
		deep[i * metres + metres - 1] = 1
		deep[(metres - 1) * metres + i] = 1
	_deep = deep
	open = _reach_from_corner(deep)
	# Pawfire has looked at everything that is open, and at what is right beside it
	var seen := open.duplicate()
	for row in range(1, metres - 1):
		var begin := row * metres
		var at := begin
		while true:
			# Only where it begins and ends
			var from := open.find(1, at)
			if from < 0 or from >= begin + metres: break
			var to := open.find(0, from)
			if to < 0 or to > begin + metres: to = begin + metres
			if from > begin: seen[from - 1] = 1
			if to < begin + metres: seen[to] = 1
			at = to
	for i in range(metres, metres * (metres - 1)):
		if open[i] == 0 and (open[i - metres] or open[i + metres]): seen[i] = 1
	beach.seen = seen


## Finds it again once everything has its place. `changed` has x, z and how far for each spot around which anything may have.
func find_sea_again(changed: PackedFloat64Array) -> void:
	values.fill(NAN)
	var deep := _deep.duplicate()
	# What was cut off then can be a part of it now
	for i in _cut_off: deep[i] = _is_deep_now(i)
	for k in range(0, changed.size(), 3):
		var x := changed[k] + half
		var z := changed[k + 1] + half
		var reach := changed[k + 2]
		for row in range(maxi(0, ceili(z - reach)), mini(metres - 1, floori(z + reach)) + 1):
			for column in range(maxi(0, ceili(x - reach)), mini(metres - 1, floori(x + reach)) + 1):
				deep[row * metres + column] = _is_deep_now(row * metres + column)
	open = _reach_from_corner(deep)
	_deep = deep


func _is_deep_now(i: int) -> int:
	var row := i / metres
	var column := i % metres
	return 1 if shallows(beach.corner(row * 2 * side + column * 2)) <= -FILLED else 0


## Everything that is deep and connected to the first corner, which is far out at sea.
func _reach_from_corner(deep: PackedByteArray) -> PackedByteArray:
	# As rows of runs, with the first ones of each row
	var froms := PackedInt32Array()
	var tos := PackedInt32Array()
	var rows := PackedInt32Array()
	for row in metres:
		rows.append(froms.size())
		var end := (row + 1) * metres
		var at := row * metres
		while at < end:
			var from := deep.find(1, at)
			if from < 0 or from >= end: break
			var to := deep.find(0, from)
			if to < 0 or to > end: to = end
			froms.append(from - row * metres)
			tos.append(to - row * metres)
			at = to
	rows.append(froms.size())
	var reached := PackedByteArray()
	reached.resize(froms.size())
	reached[0] = 1
	var left := PackedInt32Array([0, 0])
	while left:
		var row := left[-1]
		var run := left[-2]
		left.resize(left.size() - 2)
		for next: int in [row - 1, row + 1]:
			if next < 0 or next >= metres: continue
			for other in range(rows[next], rows[next + 1]):
				if reached[other] or froms[other] >= tos[run] or tos[other] <= froms[run]: continue
				reached[other] = 1
				left.append(other)
				left.append(next)
	var found := deep.duplicate()
	_cut_off.clear()
	for row in metres:
		for run in range(rows[row], rows[row + 1]):
			if reached[run]: continue
			for i in range(row * metres + froms[run], row * metres + tos[run]):
				found[i] = 0
				_cut_off.append(i)
	return found


## Evens out the ground around what has a step, or it would be under the grass on one side of it.
func level_around(shelters: Array[Prop]) -> void:
	for shelter in shelters:
		var info: Dictionary = Shelters.KINDS[shelter.shape]
		if not info.step: continue
		var level := shelter.y - AROUND_BELOW
		var step: Dictionary = info.step
		var is_round: bool = info.floor.get('round', false)
		var most := Exact.hypot(step.half, step.depth) + AROUND_MARGIN + AROUND_SLOPE
		var ahead := Exact.sin(shelter.rotation)
		var aside := Exact.cos(shelter.rotation)
		for row in range(ceili((shelter.z - most + half) * 2), floori((shelter.z + most + half) * 2) + 1):
			for column in range(ceili((shelter.x - most + half) * 2), floori((shelter.x + most + half) * 2) + 1):
				var dx := column * Land.CELL - half - shelter.x
				var dz := row * Land.CELL - half - shelter.z
				if Exact.hypot(dx, dz) > most: continue
				var along := dx * ahead + dz * aside
				var across := dx * aside - dz * ahead
				var away: float = Exact.hypot(across, along) - step.half if is_round else Exact.hypot(
					maxf(0, absf(across) - step.half), maxf(0, absf(along) - step.depth)
				)
				var i := row * side + column
				var height := corner(i)
				values[i] = height + (level - height) * (1 - smoothstep(AROUND_MARGIN, AROUND_MARGIN + AROUND_SLOPE, away))
