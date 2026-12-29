class_name HangingEggs
extends Decorations.Moving
# The painted eggs on the tree at Easter. They swing when someone jumps into them.

# Half as wide as an egg is, and how far it is from its middle to its string, in metres
const EGG := 0.2
const EGG_TOP := EGG * 1.25
const STRING := 0.01
const DESIGNS := 5
# How fast they swing back, and how soon they are calm
const GRAVITY := 9.0
const CALM := 0.9
# How wide players are for what hangs in their way, and how far to the side it can get, as a share of its string
const WIDE := 0.35
const WIDEST := 0.8
const RESTING := 0.004

var from := PackedVector3Array()
var lengths := PackedFloat32Array()
# How far each one is to the side, and how fast that changes
var aside := PackedVector2Array()
var speeds := PackedVector2Array()
var eggs := MultiMesh.new()
var strings := MultiMesh.new()
var is_calm := false
# Whether only their shadows are left, as the tree they're on has made way for the camera
var is_gone := false:
	set(value):
		if is_gone == value: return
		is_gone = value
		var nodes := get_children()
		nodes[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if value else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		nodes[1].visible = not value


func _init(tree: Prop, shelf: ThingShelf, paint: Material) -> void:
	var at := Things.place_of(tree)
	for one: Array in shelf.about.hanging:
		from.append(at * Vector3(one[0], one[1], one[2]))
		lengths.append(one[3])
	aside.resize(from.size())
	speeds.resize(from.size())
	eggs.transform_format = MultiMesh.TRANSFORM_3D
	eggs.use_custom_data = true
	eggs.mesh = shelf.shape("egg").mesh()
	eggs.instance_count = from.size()
	var string := ThingBuilder.new()
	string.kind = ThingBuilder.BARE
	string.post(STRING, STRING, 1, 5, Transform3D.IDENTITY, Color("#fff6ea").srgb_to_linear())
	strings.transform_format = MultiMesh.TRANSFORM_3D
	strings.use_custom_data = true
	strings.mesh = string.shape().mesh()
	strings.instance_count = from.size()
	# How far below what it hangs on the middle of each is, and how high up in the tree that is: the wind takes them in the shader
	for i in from.size():
		var high := from[i].y - at.origin.y
		eggs.set_instance_custom_data(i, Color(i % DESIGNS, lengths[i], high))
		strings.set_instance_custom_data(i, Color(0, (lengths[i] - EGG_TOP) / 2, high))
	for copies: MultiMesh in [eggs, strings]:
		copies.custom_aabb = AABB(at.origin + Vector3(-4, 0, -4), Vector3(8, 7, 8))
		var node := FestiveSpots._many(copies, paint)
		node.layers = Crowd.SUN_ONLY | 1
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if copies == eggs else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_hang()


# `eyes` is the head of the player, which is about its middle
func move(seconds: float, eyes: Vector3, _dark: float) -> void:
	var step := minf(seconds, 0.05)
	var moved := false
	for i in from.size():
		var there := _middle(i)
		var away := there - eyes
		var room := EGG + WIDE
		if away.length_squared() < room * room:
			# Out of the way, as fast as that takes
			var way := Vector2(away.x, away.z)
			way = way.normalized() if way.length_squared() > 0.0001 else Vector2(1, 0)
			speeds[i] = way * maxf(speeds[i].dot(way), 2.2)
		elif aside[i].length_squared() < RESTING * RESTING and speeds[i].length_squared() < RESTING * RESTING: continue
		speeds[i] = (speeds[i] - aside[i] * GRAVITY / lengths[i] * step) * exp(-CALM * step)
		aside[i] = (aside[i] + speeds[i] * step).limit_length(lengths[i] * WIDEST)
		moved = true
	if moved: _hang()


func _middle(i: int) -> Vector3:
	return from[i] + Vector3(aside[i].x, -sqrt(lengths[i] ** 2 - aside[i].length_squared()), aside[i].y)


func _hang() -> void:
	for i in from.size():
		var middle := _middle(i)
		var up := (from[i] - middle).normalized()
		var right := up.cross(Vector3.BACK).normalized()
		var basis := Basis(right, up, right.cross(up))
		eggs.set_instance_transform(i, Transform3D(basis * Basis(Vector3.UP, i * 2.4), middle))
		var top := middle + up * EGG_TOP
		var long := from[i].distance_to(top)
		strings.set_instance_transform(i, Transform3D(Basis(right, up * long, right.cross(up)), (from[i] + top) / 2))
