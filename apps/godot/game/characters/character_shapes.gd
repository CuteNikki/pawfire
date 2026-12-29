class_name CharacterShapes
extends RefCounted
## All shapes of characters, and what's to know about them. A character is one mesh of all its parts, shared by everyone who
## is made of the same ones: each part on its own would be another thing to draw, for the picture and for every shadow.

const FOLDER := "res://made/characters/"
## Of meshes that nobody uses, those with this many corners in all are kept: as many as there are in 48 of the finest. Whoever turns the
## camera in a full camp needs about 90 other ones, again and again.
const KEPT := 432_000
## No more than one is put together within so many ms, as each takes a moment.
const EVERY := 12
## Four numbers with half the bits.
const OWN_BYTES := 8
const ROUND_BYTES := 4

## How far around the head a paw holds a hat, from the front, in degrees. It's one to hold on to if it begins no higher than this,
## covers the head this far up, both in degrees, and is so thick there, in metres. Paws hold it from below, with their tips at its edge.
const HAT_TURN := 76.0
const HAT_LOWEST := 38
const HAT_COVERS := 66.0
const HAT_HIGH := 0.05
const HAT_THICK := 0.02
const HAT_GRIP := -9.0
const NO_HAT := Vector3(0.95, 0.04, 0.32)

static var info: Dictionary = _load_info()
static var _edges: Dictionary[String, Vector3] = {}
static var _parts: Dictionary[String, CharacterPart] = {}
## Those that are made, and how many use them.
static var _made: Dictionary[String, ArrayMesh] = {}
static var _unused: Array[String] = []
## How many corners those have.
static var _unused_corners := 0
# Whose turn it is, and who is the closest of those who asked in this frame
static var _frame := -1
static var _next := ""
static var _closest := ""
static var _closest_away := INF
static var _users: Dictionary[String, int] = {}
static var _last_at := -EVERY


static func _load_info() -> Dictionary:
	var from := FileAccess.open(FOLDER + "characters.bytes", FileAccess.READ)
	var size := from.get_32()
	return bytes_to_var(from.get_buffer(from.get_length() - 4).decompress(size, FileAccess.COMPRESSION_ZSTD))


static func species(kind: String) -> Dictionary: return info.species[kind]
## Whether a hat covers the ears' roots.
static func covers(hat: String) -> bool: return info.hats[hat].covers


## The name of a hat as it sits on an animal: those that leave the top of a head free have another shape on wool, and a bow next to each
## kind of ears.
static func hat_on(look: Dictionary) -> String: return info.hats[look.hat].files[look.species]


## How big a hat leaves the ears, and how far it pushes them down, in metres.
static func ear_room(look: Dictionary) -> Dictionary: return info.hats[look.hat].ears.get(look.species, { size = 1.0, down = 0.0 })


## How far a head with a hat reaches in a direction, in metres. `hat` is its name on that animal.
static func on_head(way: Vector3, hat: String) -> Vector3:
	return way * Ways.between(info.crowns[hat], way)


## How far what someone wears on their face goes out of their head in each direction, or nothing without it.
static func out_of_face(look: Dictionary) -> PackedFloat32Array: return info.outOfFaces.get(look.get("face", "none"), PackedFloat32Array())


## Whether they wear something on their face that gets into the face of someone right in front of them.
static func is_out_ahead(look: Dictionary) -> bool: return look.glasses != "none" or look.get("face", "none") in OUT_AHEAD

const OUT_AHEAD: Array[String] = ["snorkel", "eyepatch", "bandit", "blossom"]


## How far a bare head goes out at most, from its middle. Whatever is further away than that can't be in it.
static func widest_head() -> float:
	if not _widest_head: for out: float in info.crowns["none"]: _widest_head = maxf(_widest_head, out)
	return _widest_head

static var _widest_head := 0.0


## Where a paw takes hold of a hat, as a direction from the middle of the head to its left. That goes by how far down it comes and how
## much it covers: for those who wear none, or something small on top, it's the forehead.
static func hat_edge(hat: String) -> Vector3:
	if hat not in _edges: _edges[hat] = _find_edge(hat)
	return _edges[hat]


static func _find_edge(hat: String) -> Vector3:
	if _adds(hat, HAT_COVERS) < HAT_HIGH: return NO_HAT.normalized()
	for up in range(0, HAT_LOWEST): if _adds(hat, up) > HAT_THICK: return _way_up(up + HAT_GRIP)
	return NO_HAT.normalized()


## How far it sticks out, so many degrees up from the middle of the head.
static func _adds(hat: String, up: float) -> float:
	var way := _way_up(up)
	return on_head(way, hat).length() - on_head(way, "none").length()


static func _way_up(up: float) -> Vector3: return Vector3.BACK.rotated(Vector3.LEFT, deg_to_rad(up)).rotated(Vector3.UP, deg_to_rad(HAT_TURN))


## How low a part of the body reaches when it's placed like this. Between those of the directions around it, or a slow turn would go in steps.
static func lowest(part: String, placed: Transform3D) -> float:
	var up := Vector3(placed.basis.x.y, placed.basis.y.y, placed.basis.z.y)
	var low: PackedVector3Array = info.low[part]
	var spot := Ways.spot_of(up)
	var x := mini(int(spot.x), Ways.CELLS - 2)
	var z := mini(int(spot.y), Ways.CELLS - 2)
	var at := z * Ways.CELLS + x
	var near := low[at].lerp(low[at + 1], spot.x - x)
	var far := low[at + Ways.CELLS].lerp(low[at + Ways.CELLS + 1], spot.x - x)
	return up.dot(near.lerp(far, spot.y - z)) + placed.origin.y


## What someone is made of: the names of the files, some with what covers a part of that.
static func key_of(look: Dictionary, level: int) -> String:
	var body := "%s-body-%d" % [look.species, level]
	if look.clothes != "none": body += "/" + look.clothes
	var parts := PackedStringArray([body, "%s-covered-%d/%s" % [look.species, level, look.hat] if covers(look.hat) else "%s-bare-%d" % [look.species, level]])
	# Some have another shape below what's tied over their collar
	if look.clothes != "none": parts.append("clothes-%s-%d" % [info.belowNeckwear.get(look.clothes, {}).get(look.neck, look.clothes), level])
	# The line on the cloth around where its tail comes out
	var tail := "%s-%s" % [look.clothes, look.species]
	if tail in info.rims: parts.append("tail-%s-%d" % [tail, level])
	# Those are of several pieces, as most of them are the same on everyone
	if look.hat != "none": for piece: String in info.hats[look.hat].pieces[look.species][str(level)]: parts.append("%s-%d" % [piece, level])
	if look.glasses != "none": for piece: String in info.glasses[look.glasses][look.species][str(level)]: parts.append("%s-%d" % [piece, level])
	# Looks from before there were any don't have it
	var face: String = look.get("face", "none")
	if face != "none": for piece: String in info.faces[face][look.species][str(level)]: parts.append("%s-%d" % [piece, level])
	if look.neck != "none": parts.append("neck-%s-%d" % [look.neck, level])
	if look.back != "none": parts.append("back-%s-%d" % [look.back, level])
	return " ".join(parts)


## The mesh for a key, or null if it's still somebody else's turn: that of whoever is closest comes first. `now` doesn't wait.
## Whoever gets one has to `release` it again.
static func take(key: String, now := false, away := 0.0) -> ArrayMesh:
	if key not in _made:
		if not now and not _is_next(key, away): return null
		_made[key] = _join(key)
		_last_at = Time.get_ticks_msec()
	_users[key] = _users.get(key, 0) + 1
	if key in _unused:
		_unused.erase(key)
		_unused_corners -= _made[key].surface_get_array_len(0)
	return _made[key]


static func _is_next(key: String, away: float) -> bool:
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_next = _closest
		_closest = ""
		_closest_away = INF
	if away < _closest_away:
		_closest = key
		_closest_away = away
	if key != _next or Time.get_ticks_msec() - _last_at < EVERY: return false
	_next = ""
	return true


## The last ones nobody uses are kept, as people walk back and forth.
static func release(key: String) -> void:
	_users[key] -= 1
	if _users[key] > 0: return
	_users.erase(key)
	_unused.append(key)
	_unused_corners += _made[key].surface_get_array_len(0)
	while _unused_corners > KEPT:
		var last: String = _unused.pop_front()
		_unused_corners -= _made[last].surface_get_array_len(0)
		_made.erase(last)


static func _part(name: String) -> CharacterPart:
	if name not in _parts: _parts[name] = load(FOLDER + name + ".res")
	return _parts[name]


static func _join(key: String) -> ArrayMesh:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var own := PackedByteArray()
	var rounds := PackedByteArray()
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()
	for name in key.split(" "):
		var part := _part(name.get_slice("/", 0))
		var by := name.get_slice("/", 1) if "/" in name else ""
		index.append_array(part.index(by, positions.size()))
		if by:
			var corners := part.under_corners[by]
			for i in range(0, corners.size(), 2):
				var first := corners[i]
				var last := corners[i + 1]
				positions.append_array(part.positions.slice(first, last))
				normals.append_array(part.normals.slice(first, last))
				own.append_array(part.own.slice(first * OWN_BYTES, last * OWN_BYTES))
				rounds.append_array(part.rounds.slice(first * ROUND_BYTES, last * ROUND_BYTES))
				joints.append_array(part.joints.slice(first * 4, last * 4))
				weights.append_array(part.weights.slice(first * 4, last * 4))
		else:
			positions.append_array(part.positions)
			normals.append_array(part.normals)
			own.append_array(part.own)
			rounds.append_array(part.rounds)
			joints.append_array(part.joints)
			weights.append_array(part.weights)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = own
	# Where each corner was before it's bent, for its paint
	arrays[Mesh.ARRAY_CUSTOM1] = positions.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_CUSTOM2] = rounds
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	var custom := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom)
	return mesh

