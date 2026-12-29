class_name LandBare
extends LandField
## Metres to the bare ground of the ways and the camps, below 0 on it. It has uneven edges, unlike what is kept free.

## How far from straight and round the edges of bare ground are, in metres, and how wide the waves of that are. Ways bend, and
## get wider and narrower. Clearings are uneven by a `SHARE` of their size, with more of that on the outside.
const BEND := 1.7
const BENDS := 6.5
const WIDTH := 0.9
const WIDTHS := 3.2
const SHARE := 0.42
const INSIDE := 0.36
const LUMPS := 4.6
## Where ways and clearings meet, their edges run into each other over this many metres.
const MEETS := 1.6

## Nobody sees how far it is to bare ground if it's more than that, in metres.
const SEEN := 3.0
## Its picture has every so many corners.
const EVERY := 2
const SEEN_WAY := SEEN + (BEND + WIDTH) / 2 + MEETS / 4

var paths: LandPaths
## Every other of its corners for a picture of it, `picture_side` in a row. Those that are further away than `SEEN`, or in the
## sea, have that.
var picture: PackedFloat32Array
var picture_side: int
## The clearings: x, z, how far they reach, how wide their lumps are, and how far they can reach at most.
var _camps := PackedFloat64Array()
var _lumps: Array[LandNoise] = []
var _bends_x: LandNoise
var _bends_z: LandNoise
var _widths: LandNoise


func _init(land: Land, its_paths: LandPaths, seed: int) -> void:
	super(its_paths.half)
	paths = its_paths
	_bends_x = LandNoise.new(seed, ceili(half / BENDS) + 1)
	_bends_z = LandNoise.new(seed, ceili(half / BENDS) + 1, floori(300 / BENDS))
	_widths = LandNoise.new(seed, ceili(half / WIDTHS) + 1, 0, floori(300 / WIDTHS))
	_add(0, 0, land.clearing, land.clearing, seed)
	for one in land.hangouts: _add(one.x, one.z, one.clearing, land.clearing, seed)
	for one in land.springs: _add(one.x, one.z, Spot.SPRING.radius + Spot.SPRING.shore, land.clearing, seed)


func _add(x: float, z: float, clearing: float, widest: float, seed: int) -> void:
	var wide := LUMPS * minf(1, clearing / widest + 0.3)
	_camps.append_array([x, z, clearing, wide, clearing + (1 - INSIDE) * clearing * SHARE + 1e-6])
	_lumps.append(LandNoise.new(seed, 9, floori(x / wide), floori(z / wide + 600)))


func _work_out(column: int, row: int) -> float:
	var x := column * Land.CELL - half
	var z := row * Land.CELL - half
	var way := paths.at(
		x + (_bends_x.at(x / BENDS, z / BENDS) - 0.5) * BEND,
		z + (_bends_z.at((x + 300) / BENDS, z / BENDS) - 0.5) * BEND
	) + (_widths.at(x / WIDTHS, (z + 300) / WIDTHS) - 0.5) * WIDTH
	var camp := INF
	for i in _lumps.size():
		var k := i * 5
		var dx := x - _camps[k]
		var dz := z - _camps[k + 1]
		var away := sqrt(dx * dx + dz * dz)
		# Those that are too far away to change anything
		var least := away - _camps[k + 4]
		if least >= camp or least >= way + MEETS: continue
		var clearing := _camps[k + 2]
		var wide := _camps[k + 3]
		camp = minf(camp, away - clearing - (_lumps[i].at(x / wide, z / wide + 600) - INSIDE) * clearing * SHARE)
	if is_inf(camp): return way
	var apart := maxf(0, 1 - absf(way - camp) / MEETS)
	return minf(way, camp) - (apart * apart * MEETS) / 4


## Works out one row of the picture's squares of `LandCoast.BLOCK`, where the ground is higher than `above`. Only from one of them up to another
## one, if those are there.
func paint_row(row: int, heights: PackedFloat32Array, above: float, begins := 0, ends := -1) -> void:
	if picture.is_empty():
		picture_side = (side - 1) / EVERY + 1
		picture.resize(picture_side * picture_side)
		picture.fill(SEEN)
	var cells := LandCoast.BLOCK_CELLS
	var blocks := paths._blocks
	var z := (row + 0.5) * LandCoast.BLOCK - half
	for block_column in range(begins, ends if ends >= 0 else blocks):
		var x := (block_column + 0.5) * LandCoast.BLOCK - half
		var is_by_camp := _is_by_camp(x, z)
		if not is_by_camp and paths.low(row * blocks + block_column) >= SEEN_WAY: continue
		for at_row in range(row * cells, row * cells + cells, EVERY):
			for column in range(block_column * cells, block_column * cells + cells, EVERY):
				var i := at_row * side + column
				if heights[i] < above: continue
				if is_by_camp or paths.corner(i) < SEEN_WAY:
					picture[at_row / EVERY * picture_side + column / EVERY] = minf(SEEN, corner(i))


## Whether any bare ground of a camp may be seen in the square with its middle at a spot.
func _is_by_camp(x: float, z: float) -> bool:
	var reach := LandCoast.BLOCK_REACH + SEEN + MEETS / 4
	for k in range(0, _camps.size(), 5):
		if Exact.hypot(x - _camps[k], z - _camps[k + 1]) < _camps[k + 4] + reach: return true
	return false
