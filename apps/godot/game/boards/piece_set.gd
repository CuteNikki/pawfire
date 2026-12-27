class_name PieceSet
extends Node3D
# The pieces of all tables. Those of the same shape are drawn at once, wherever they are, each in a place of its own among them,
# which `take` gives and `free_place` takes back.

const FIRST_ROOM := 32
const GONE := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var shapes := BoardShapes.open()
var paint := ShaderMaterial.new()
# Everything there could be is in there
var reach := AABB()
var kinds: Dictionary[String, Kind] = {}

class Kind:
	var copies := MultiMesh.new()
	var node := MultiMeshInstance3D.new()
	var free: PackedInt32Array = []
	var used := 0

func _init() -> void: paint.shader = preload("res://game/boards/piece.gdshader")

# A place for a piece, for `put` and `free_place`
func take(kind_name: String, color: Color) -> int:
	var kind := _kind_of(kind_name)
	kind.node.visible = true
	var place := kind.used
	if kind.free:
		place = kind.free[-1]
		kind.free.remove_at(kind.free.size() - 1)
	else:
		kind.used += 1
		if kind.used > kind.copies.instance_count: _grow(kind)
		kind.copies.visible_instance_count = kind.used
	kind.copies.set_instance_color(place, color)
	kind.copies.set_instance_transform(place, GONE)
	return place

func put(kind_name: String, place: int, at: Transform3D) -> void: kinds[kind_name].copies.set_instance_transform(place, at)

func free_place(kind_name: String, place: int) -> void:
	var kind := kinds[kind_name]
	kind.copies.set_instance_transform(place, GONE)
	kind.free.append(place)
	if kind.free.size() < kind.used: return
	# None left, so there's nothing to draw
	kind.free.clear()
	kind.used = 0
	kind.node.visible = false

func _kind_of(kind_name: String) -> Kind:
	if kinds.has(kind_name): return kinds[kind_name]
	var kind := Kind.new()
	kind.copies.transform_format = MultiMesh.TRANSFORM_3D
	kind.copies.use_colors = true
	kind.copies.mesh = shapes.meshes[kind_name]
	kind.copies.instance_count = FIRST_ROOM
	kind.copies.visible_instance_count = 0
	kind.node.multimesh = kind.copies
	kind.node.material_override = paint
	kind.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kind.node.custom_aabb = reach
	add_child(kind.node)
	kinds[kind_name] = kind
	return kind

# Room for twice as many, with those there are where they were
func _grow(kind: Kind) -> void:
	var before := kind.copies.buffer
	kind.copies.instance_count *= 2
	var after := kind.copies.buffer
	for i in before.size(): after[i] = before[i]
	kind.copies.buffer = after
