class_name ThingJoiner
extends RefCounted
# Puts many things that stand still into one mesh, for all of them to be drawn at once, and their shadows into another one

const ERRORS: Array[float] = [0.005, 0.015, 0.04, 0.15]
# The kind of the glowing coals, in game/island/thing.gdshaderinc
const COALS := 13

var places := PackedVector3Array()
var normals := PackedVector3Array()
var paints := PackedByteArray()
# Only once something has them
var uvs := PackedVector2Array()
var more := PackedFloat32Array()
var index := PackedInt32Array()
var lods: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var cast_places := PackedVector3Array()
var cast_index := PackedInt32Array()


# Adds a thing where it stands. `fire` is which one it is, for a campfire, and `casts` whether its shadow is made here too.
func add(shape: ThingShape, at: Transform3D, fire := -1, casts := true) -> void:
	var first := places.size()
	places.append_array(at * shape.places)
	normals.append_array(Transform3D(at.basis.orthonormalized()) * shape.normals)
	if fire < 0: paints.append_array(shape.paints)
	else:
		var own := shape.paints.duplicate()
		for i in shape.places.size():
			if roundi(own.decode_half(i * 8 + 6)) == COALS: own.encode_half(i * 8, fire)
		paints.append_array(own)
	if shape.uvs or uvs:
		uvs.resize(first)
		uvs.append_array(shape.uvs)
		uvs.resize(places.size())
	if shape.more or more:
		more.resize(first * 4)
		more.append_array(_turned(shape.more, at.basis))
		more.resize(places.size() * 4)
	index.append_array(_moved(shape.index, first))
	var less := shape.index
	for i in ERRORS.size():
		less = shape.lods.get(ERRORS[i], less)
		lods[i].append_array(_moved(less, first))
	if casts: add_shadow(shape, at)


# Only what its shadow is made of
func add_shadow(shape: ThingShape, at: Transform3D) -> void:
	if shape.cast_index.is_empty(): return
	cast_index.append_array(_moved(shape.cast_index, cast_places.size()))
	cast_places.append_array(at * shape.cast_places)


func shape() -> ThingShape:
	var made := ThingShape.new()
	made.places = places
	made.normals = normals
	made.paints = paints
	made.uvs = uvs
	made.more = more
	made.index = index
	var last := index.size()
	for i in ERRORS.size():
		if lods[i].size() < last * 0.9:
			made.lods[ERRORS[i]] = lods[i]
			last = lods[i].size()
	made.cast_places = cast_places
	made.cast_index = cast_index
	return made


# What hangs says where it is, seen from what holds it: see `ThingShape`
static func _turned(numbers: PackedFloat32Array, basis: Basis) -> PackedFloat32Array:
	if basis == Basis.IDENTITY: return numbers
	var turned := numbers.duplicate()
	for i in range(0, turned.size(), 4):
		if turned[i + 3] < ThingShape.HANGS: continue
		var from := basis * Vector3(turned[i], turned[i + 1], turned[i + 2])
		for k in 3: turned[i + k] = from[k]
	return turned


static func _moved(corners: PackedInt32Array, by: int) -> PackedInt32Array:
	if by == 0: return corners
	var moved := corners.duplicate()
	for i in moved.size(): moved[i] += by
	return moved
