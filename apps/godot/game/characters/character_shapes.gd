class_name CharacterShapes
extends RefCounted
## All shapes of characters, and what's to know about them. A character is one mesh of all its parts, shared by everyone who
## is made of the same ones: each part on its own would be another thing to draw, for the picture and for every shadow.

const FOLDER := "res://made/characters/"
## No more than one is put together within so many ms, as each takes a moment.
const EVERY := 12

static var info: Dictionary = _load_info()
static var _parts: Dictionary[String, CharacterPart] = {}
## Those that are made, and how many use them.
static var _made: Dictionary[String, ArrayMesh] = {}
static var _users: Dictionary[String, int] = {}
static var _last_at := -EVERY


static func _load_info() -> Dictionary:
	return FileAccess.open(FOLDER + "characters.bytes", FileAccess.READ).get_var()


static func species(kind: String) -> Dictionary: return info.species[kind]
## Whether a hat covers the ears' roots.
static func covers(hat: String) -> bool: return info.hats[hat].covers


## How far a head with a hat reaches in a direction, in metres.
static func on_head(way: Vector3, hat: String) -> Vector3:
	return way * Ways.between(info.crowns[hat], way)


## How low a part of the body reaches when it's placed like this.
static func lowest(part: String, placed: Transform3D) -> float:
	var up := Vector3(placed.basis.x.y, placed.basis.y.y, placed.basis.z.y)
	return up.dot((info.low[part] as PackedVector3Array)[Ways.nearest(up)]) + placed.origin.y


## What someone is made of: the names of the files.
static func key_of(look: Dictionary, level: int) -> String:
	var parts := PackedStringArray(["%s-body-%d" % [look.species, level], "%s-%s-%d" % [look.species, "covered" if covers(look.hat) else "bare", level]])
	if look.clothes != "none": parts.append("clothes-%s-%d" % [look.clothes, level])
	if look.hat != "none": parts.append("hat-%s-%d" % [look.hat, level])
	if look.neck != "none": parts.append("neck-%s-%d" % [look.neck, level])
	return " ".join(parts)


## The mesh for a key, or null if there was no time to make it. Whoever gets one has to `release` it again.
static func take(key: String, now := false) -> ArrayMesh:
	if key not in _made:
		var at := Time.get_ticks_msec()
		if not now and at - _last_at < EVERY: return null
		_made[key] = _join(key)
		_last_at = Time.get_ticks_msec()
	_users[key] = _users.get(key, 0) + 1
	return _made[key]


static func release(key: String) -> void:
	_users[key] -= 1
	if _users[key] > 0: return
	_users.erase(key)
	_made.erase(key)


static func _part(name: String) -> CharacterPart:
	if name not in _parts: _parts[name] = load(FOLDER + name + ".res")
	return _parts[name]


static func _join(key: String) -> ArrayMesh:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var own := PackedByteArray()
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()
	for name in key.split(" "):
		var part := _part(name)
		var from := positions.size()
		positions.append_array(part.positions)
		normals.append_array(part.normals)
		own.append_array(part.own)
		joints.append_array(part.joints)
		weights.append_array(part.weights)
		var at := index.size()
		index.append_array(part.index)
		if from: for i in range(at, index.size()): index[i] += from
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = own
	# Where each corner was before it's bent, for its paint
	arrays[Mesh.ARRAY_CUSTOM1] = positions.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	var custom := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom)
	return mesh
