class_name LandPaths
extends LandField
## Metres to the edge of the closest way, below 0 on it.

## It doesn't matter how much further away than this a way is, in metres.
const FAR := 20.0
const BLOCK := LandCoast.BLOCK
const BLOCK_REACH := LandCoast.BLOCK_REACH
## How many numbers a piece of a way takes: its beginning, how far it goes from there, the square of that, and half its width.
const PIECE := 6
## Squares are made of so many smaller ones in a row, for finding the pieces of ways close to them.
const LARGE := 4

var _pieces := PackedFloat64Array()
var _blocks: int
var _large_blocks: int
var _close: Array[PackedFloat64Array] = []
## At least so far is it from anywhere in a square to a way. NAN for those that nobody asked for yet.
var _low: PackedFloat64Array
var _close_to_large: Array[PackedFloat64Array] = []
var _is_large_known: PackedByteArray


func _init(its_half: float, ways: Array[Way]) -> void:
	super(its_half)
	for way in ways:
		for i in range(1, way.spots.size()):
			var a := way.spots[i - 1]
			var b := way.spots[i]
			var dx := b.x - a.x
			var dz := b.z - a.z
			_pieces.append_array([a.x, a.z, dx, dz, dx * dx + dz * dz, way.half])
	_blocks = ceili(half * 2 / BLOCK)
	_large_blocks = ceili(_blocks / float(LARGE))
	_close.resize(_blocks * _blocks)
	_low.resize(_blocks * _blocks)
	_low.fill(NAN)
	_close_to_large.resize(_large_blocks * _large_blocks)
	_is_large_known.resize(_large_blocks * _large_blocks)


## Those that can be the closest to anywhere so close to a spot, and close enough to matter there.
static func _closest(pieces: PackedFloat64Array, x: float, z: float, reach: float) -> PackedFloat64Array:
	var least := FAR + reach
	var away := PackedFloat64Array()
	for k in range(0, pieces.size(), PIECE):
		var px := x - pieces[k]
		var pz := z - pieces[k + 1]
		var dx := pieces[k + 2]
		var dz := pieces[k + 3]
		var long := pieces[k + 4]
		var part := clampf((px * dx + pz * dz) / long, 0, 1) if long else 0.0
		px -= dx * part
		pz -= dz * part
		var far := sqrt(px * px + pz * pz) - pieces[k + 5]
		away.append(far)
		if far + reach < least: least = far + reach
	var found := PackedFloat64Array()
	for i in away.size():
		if away[i] - reach <= least: found.append_array(pieces.slice(i * PIECE, i * PIECE + PIECE))
	return found


func _look_around(block: int) -> void:
	var column := block % _blocks
	var row := block / _blocks
	var large := row / LARGE * _large_blocks + column / LARGE
	if _is_large_known[large] == 0:
		_is_large_known[large] = 1
		_close_to_large[large] = _closest(
			_pieces, (column / LARGE + 0.5) * BLOCK * LARGE - half, (row / LARGE + 0.5) * BLOCK * LARGE - half,
			BLOCK_REACH * LARGE
		)
	var x := (column + 0.5) * BLOCK - half
	var z := (row + 0.5) * BLOCK - half
	var pieces := _closest(_close_to_large[large], x, z, BLOCK_REACH)
	_close[block] = pieces
	_low[block] = _to_way(pieces, x, z) - BLOCK_REACH


static func _to_way(pieces: PackedFloat64Array, x: float, z: float) -> float:
	var least := FAR
	for k in range(0, pieces.size(), PIECE):
		var px := x - pieces[k]
		var pz := z - pieces[k + 1]
		var dx := pieces[k + 2]
		var dz := pieces[k + 3]
		var long := pieces[k + 4]
		var part := clampf((px * dx + pz * dz) / long, 0, 1) if long else 0.0
		px -= dx * part
		pz -= dz * part
		var far := sqrt(px * px + pz * pz) - pieces[k + 5]
		if far < least: least = far
	return least


## At least so far is it to a way from anywhere in a square.
func low(block: int) -> float:
	if is_nan(_low[block]): _look_around(block)
	return _low[block]


func _work_out(column: int, row: int) -> float:
	var block := mini(_blocks - 1, row >> 4) * _blocks + mini(_blocks - 1, column >> 4)
	if is_nan(_low[block]): _look_around(block)
	return _to_way(_close[block], column * Land.CELL - half, row * Land.CELL - half)


## Whether a spot is closer to a way than that. Most are so far from any that this doesn't have to look closely.
func is_within(x: float, z: float, margin: float) -> bool:
	var column := clampi(int((x + half) / BLOCK), 0, _blocks - 1)
	var row := clampi(int((z + half) / BLOCK), 0, _blocks - 1)
	var low := _low[row * _blocks + column]
	if is_nan(low):
		_look_around(row * _blocks + column)
		low = _low[row * _blocks + column]
	# Corners of its square can be in the next one, and what's in between is as close as the closest of them
	if low - Land.CELL * 1.5 > margin: return false
	return at(x, z) < margin
