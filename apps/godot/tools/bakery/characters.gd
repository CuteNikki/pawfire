extends SceneTree
# Makes Godot files of the shapes that tools/bakery/characters.ts converted: godot --headless --path . --script tools/bakery/characters.gd

const OUT := "res://made/characters/"
# How exact numbers have to be. The files get smaller with less.
const FINE := Vector3.ONE / 16384.0
const ROUGH := Vector3.ONE / 512.0
var bytes: PackedByteArray
var base := 0

func part(at: Array) -> PackedByteArray: return bytes.slice(base + int(at[0]), base + int(at[0]) + int(at[1]))

# Numbers with half the bits, which is plenty for something this small
func halves(from: PackedFloat32Array) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(from.size() * 2)
	for i in from.size(): all.encode_half(i * 2, from[i])
	return all

func snapped_to(from: PackedVector3Array, size: Vector3) -> PackedVector3Array:
	for i in from.size(): from[i] = from[i].snapped(size)
	return from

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
		made.positions = snapped_to(part(from.position).to_vector3_array(), FINE)
		made.normals = snapped_to(part(from.normal).to_vector3_array(), ROUGH)
		made.own = halves(part(from.own).to_float32_array())
		made.joints = part(from.joints).to_int32_array()
		made.weights = part(from.weights).to_float32_array()
		for i in made.weights.size(): made.weights[i] = roundf(made.weights[i] * 255.0) / 255.0
		made.index = part(from.index).to_int32_array()
		corners += made.positions.size()
		ResourceSaver.save(made, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	info.erase("meshes")
	var low := {}
	for name: String in info.touching: low[name] = lowest(info.touching[name])
	info.erase("touching")
	info.low = low
	for hat: String in info.crowns: info.crowns[hat] = PackedFloat32Array(info.crowns[hat])
	var kept := FileAccess.open(OUT + "characters.bytes", FileAccess.WRITE)
	kept.store_var(info)
	kept.close()
	print(corners, " corners")
	quit()
