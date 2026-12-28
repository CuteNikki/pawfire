extends SceneTree
# Makes Godot files of the shapes that tools/bakery/characters.ts converted: see characters.sh

const OUT := "res://made/characters/"
# How exact numbers have to be. The files get smaller with less.
const FINE := Vector3.ONE / 16384.0
const ROUGH := Vector3.ONE / 512.0
# The joints of what stretches of each arm, and what comes after those of both. Pawfire's arms are straight, and these can bend: there
# are joints at a third and at two thirds of the way from the shoulder to the wrist too, and each spot goes with all four as a Bezier
# curve goes with its points. That's smooth all along, and stretches without scaling anything.
const UPPER_ARMS: Array[int] = [15, 18]
const LOWER_ARMS := 20
const WRIST := -0.12
# Feet are joints of their own, which come next, and ears after those. What's below the first height is all foot, and above the second
# all leg, in metres.
const LEGS: Array[int] = [4, 5]
const FEET := LOWER_ARMS + 2
const ANKLE := Vector2(0.065, 0.15)
var bytes: PackedByteArray
var base := 0

func part(at: Array) -> PackedByteArray: return bytes.slice(base + int(at[0]), base + int(at[0]) + int(at[1]))

# Numbers with half the bits, which is plenty for something this small
func halves(from: PackedFloat32Array) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(from.size() * 2)
	for i in from.size(): all.encode_half(i * 2, from[i])
	return all

# Those of the ears come after them then
func bendable(made: CharacterPart) -> void:
	for i in made.joints.size(): if made.joints[i] >= LOWER_ARMS: made.joints[i] += UPPER_ARMS.size() + LEGS.size()
	for i in made.positions.size():
		var arm := UPPER_ARMS.find(made.joints[i * 4])
		if arm < 0: continue
		var upper := UPPER_ARMS[arm]
		var chain: Array[int] = [upper - 1, upper, LOWER_ARMS + arm, upper + 1]
		var t := clampf(made.positions[i].y / WRIST, 0.0, 1.0)
		var shares: Array[float] = [(1.0 - t) ** 3, 3.0 * t * (1.0 - t) ** 2, 3.0 * t * t * (1.0 - t), t ** 3]
		for k in 4:
			made.joints[i * 4 + k] = chain[k]
			made.weights[i * 4 + k] = shares[k]

# Each corner goes with four joints at most: the least of them makes room
func footed(made: CharacterPart) -> void:
	for i in made.positions.size():
		var foot := 1.0 - smoothstep(ANKLE.x, ANKLE.y, made.positions[i].y)
		var own := made.joints.slice(i * 4, i * 4 + 4)
		if foot == 0.0 or not LEGS.any(func(leg: int) -> bool: return leg in own): continue
		var shares: Dictionary[int, float] = {}
		for k in range(i * 4, i * 4 + 4):
			var joint := made.joints[k]
			var share := made.weights[k]
			if share == 0.0: continue
			var leg := LEGS.find(joint)
			if leg >= 0:
				shares[FEET + leg] = share * foot
				share *= 1.0 - foot
			if share: shares[joint] = share
		var order := shares.keys()
		order.sort_custom(func(a: int, b: int) -> bool: return shares[a] > shares[b])
		order.resize(mini(order.size(), 4))
		# In the steps they're kept in, and still all of it together
		var left := 1.0
		for k in range(3, -1, -1):
			var share := snappedf(shares[order[k]], 1.0 / 255.0) if k < order.size() else 0.0
			made.joints[i * 4 + k] = order[k] if k < order.size() else 0
			made.weights[i * 4 + k] = share if k else left
			left -= share

func snapped_to(from: PackedVector3Array, size: Vector3) -> PackedVector3Array:
	for i in from.size(): from[i] = from[i].snapped(size)
	return from

# How much of a fold each corner of cloth is in jumps from one to the next, and the line around it with that: goes by those next to
# them, a few times over. It's what is behind the point of the last of its own four numbers.
func even_folds(own: PackedFloat32Array, index: PackedInt32Array, times: int) -> PackedFloat32Array:
	for time in times:
		var sums := PackedFloat32Array()
		sums.resize(own.size() >> 2)
		var counts := PackedInt32Array()
		counts.resize(sums.size())
		for i in index.size():
			var next := index[i + 1 if i % 3 < 2 else i - 2]
			for pair: Vector2i in [Vector2i(index[i], next), Vector2i(next, index[i])]:
				sums[pair.x] += fmod(own[pair.y * 4 + 3], 1.0)
				counts[pair.x] += 1
		for i in sums.size():
			if counts[i]: own[i * 4 + 3] = floorf(own[i * 4 + 3]) + lerpf(fmod(own[i * 4 + 3], 1.0), sums[i] / counts[i], 0.7)
	return own

# Bumps in fur have a line each otherwise
func even_ways(ways: PackedVector3Array, index: PackedInt32Array, times: int) -> PackedVector3Array:
	for time in times:
		var sums := ways.duplicate()
		for i in index.size():
			var next := index[i + 1 if i % 3 < 2 else i - 2]
			sums[index[i]] += ways[next]
			sums[next] += ways[index[i]]
		for i in ways.size(): ways[i] = sums[i].normalized()
	return ways

# For each direction, the corner of a part that's the lowest one if that direction is up
func lowest(spots: Array) -> PackedVector3Array:
	var all := PackedVector3Array()
	for cell in Ways.CELLS * Ways.CELLS:
		var up := Ways.way_of(cell)
		var best := Vector3.ZERO
		var least := INF
		for spot: Array in spots:
			var height := up.dot(Vector3(spot[0], spot[1], spot[2]))
			if height < least:
				least = height
				best = Vector3(spot[0], spot[1], spot[2])
		all.append(best)
	return all

func _initialize() -> void:
	bytes = FileAccess.get_file_as_bytes(ProjectSettings.globalize_path("res://raw/characters/characters.bin"))
	base = 4 + bytes.decode_u32(0)
	var info: Dictionary = JSON.parse_string(bytes.slice(4, base).get_string_from_utf8())
	var corners := 0
	for name: String in info.meshes:
		var from: Dictionary = info.meshes[name]
		var made := CharacterPart.new()
		var index := part(from.index).to_int32_array()
		made.set_index(index)
		var normals := part(from.normal).to_vector3_array()
		var own := part(from.own).to_float32_array()
		if name.begins_with("neck-"): own = even_folds(own, index, 6)
		if name.begins_with("hat-santa"): normals = even_ways(normals, index, 3)
		made.positions = snapped_to(part(from.position).to_vector3_array(), FINE)
		made.normals = snapped_to(normals, ROUGH)
		made.own = halves(own)
		made.rounds = part(from.round)
		made.joints = part(from.joints).to_int32_array()
		made.weights = part(from.weights).to_float32_array()
		bendable(made)
		footed(made)
		for i in made.weights.size(): made.weights[i] = roundf(made.weights[i] * 255.0) / 255.0
		for by: String in from.under:
			made.set_index(part(from.under[by].index).to_int32_array(), by)
			made.under_corners[by] = PackedInt32Array(from.under[by].corners)
		corners += made.positions.size()
		# It's packed already
		ResourceSaver.save(made, OUT + name + ".res")
	info.erase("meshes")
	var ears: Dictionary = info.ears
	var map := part(ears.map)
	ResourceSaver.save(Image.create_from_data(int(ears.width), map.size() / 2 / int(ears.width), false, Image.FORMAT_RG8, map), OUT + "ears.res", ResourceSaver.FLAG_COMPRESS)
	info.erase("ears")
	var low := {}
	for name: String in info.touching: low[name] = lowest(info.touching[name])
	info.erase("touching")
	info.low = low
	for tables: Dictionary in [info.crowns, info.outOfFaces]:
		for name: String in tables: tables[name] = PackedFloat32Array(tables[name].map(func(far: float) -> float: return snappedf(far, FINE.x)))
	var kept := FileAccess.open(OUT + "characters.bytes", FileAccess.WRITE)
	var all := var_to_bytes(info)
	kept.store_32(all.size())
	kept.store_buffer(all.compress(FileAccess.COMPRESSION_ZSTD))
	kept.close()
	print(corners, " corners")
	quit()
