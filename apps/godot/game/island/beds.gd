class_name Beds
extends RefCounted
# Patches that one kind of plant grows in, and spots in them: `makeBeds` and `spotsIn` of scatter.ts

class Bed:
	extends RefCounted
	var x: float
	var z: float
	var radius: float
	# The heaps it's made of, one next to the other, so that no two beds have the same shape: x, z and radius of each
	var heaps := PackedFloat64Array()
	func _init(at_x: float, at_z: float, its_radius: float) -> void:
		x = at_x
		z = at_z
		radius = its_radius

var all: Array[Bed] = []
var random: Lots
var heaps := PackedFloat64Array()
var bed_of: Array[Bed] = []
var widest := 0.0
# The last spot that was found
var x := 0.0
var z := 0.0
var bed: Bed

func _init(its_random: Lots) -> void: random = its_random

func add(one: Bed) -> void:
	all.append(one)
	for i in range(0, one.heaps.size(), 3):
		heaps.append_array([one.heaps[i], one.heaps[i + 1], one.heaps[i + 2]])
		bed_of.append(one)
		widest = maxf(widest, one.heaps[i + 2])

# Picks places for beds that fit, apart from each other and from the `taken` ones, to which it adds them. Not
# static, as it would go on by itself then after an island is gone, with `fits` asking plants that are gone too.
func fill(pause: Pause, land: Land, count: int, least: float, most: float, fits: Callable, taken: Array[Bed] = []) -> void:
	for attempt in count * 200:
		if all.size() >= count: break
		if attempt % 16 == 0 and pause.is_due(): await pause.over()
		var spot := land.anywhere(random.next)
		var radius := random.between(least, most)
		if not fits.call(spot.x, land.terrain_height(spot.x, spot.z), spot.z): continue
		var is_taken := false
		for other in taken:
			if sqrt((other.x - spot.x) ** 2 + (other.z - spot.z) ** 2) < (other.radius + radius) * 0.9:
				is_taken = true
				break
		if is_taken: continue
		var one := Bed.new(spot.x, spot.z, radius)
		one.heaps = heaps_of(random, spot.x, spot.z, radius)
		add(one)
		taken.append(one)

# Wanders off from a spot, leaving heaps of any size behind
static func heaps_of(random: Lots, x: float, z: float, radius: float) -> PackedFloat64Array:
	var heaps := PackedFloat64Array()
	var turn := random.next() * TAU
	for left in floori(random.between(2, 6)):
		var size := radius * random.between(0.25, 0.7)
		heaps.append_array([x, z, size])
		turn += random.between(-1.3, 1.3)
		x += cos(turn) * size * 1.3
		z += sin(turn) * size * 1.3
	return heaps

# Finds a spot: close together in the middle, and thinning out until there's only one here and there. False without any beds.
func find() -> bool:
	if bed_of.is_empty(): return false
	while true:
		var i := floori(random.next() * bed_of.size())
		var radius := heaps[i * 3 + 2]
		# Big heaps hold more
		if random.next() > pow(radius / widest, 1.6): continue
		var reach := radius * (1.7 if random.next() < 0.2 else 0.62)
		x = heaps[i * 3] + spread() * reach
		z = heaps[i * 3 + 1] + spread() * reach
		# With holes in it
		if random.next() > patches(x * 7, z * 7) * 1.7: continue
		bed = bed_of[i]
		return true
	return false

# Around 0, mostly within 1 of it, and sometimes far off
func spread() -> float:
	var far := sqrt(-2 * log(1 - random.next()))
	return far * cos(random.next() * TAU)

# Between 0 and 1, in soft patches a few metres wide
static func patches(at_x: float, at_z: float) -> float:
	return (sin(at_x * 0.21 + sin(at_z * 0.17) * 1.7) + sin(at_z * 0.26 + sin(at_x * 0.13) * 2.1)) / 4 + 0.5
