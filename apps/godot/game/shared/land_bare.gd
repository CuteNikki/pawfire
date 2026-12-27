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

var paths: LandPaths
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
