class_name Crowd
extends Node3D
# Many copies of one shape, sorted into squares, for the graphics card to only see those that are in the picture and close enough:
# crowd.ts of Pawfire. Which of them are shown, and with which shape, is up to Godot, by how far away a square is.

# What only the sun has shadows of is in this layer: a fire would have to draw all of it six more times. Lights with shadows of
# their own leave it out by their `shadow_caster_mask`.
const SUN_ONLY := 1 << 1
# The same for plants, which may also be in no shadows of fires and lamps: see `Lamps.set_shadows`
const PLANTS := 1 << 11
# The wind may move it out of its box so far, as a share of how long it is
const SWAYS := 0.25
# Each copy has twelve numbers for its place and four for its color
const EACH := 16

# How it's drawn. `far`: not further away than this. `simple`: another shape from `simple_from` metres on. `caster`: what its shadow
# is made of. `whole` and `clear`: its material where nobody is behind it, and with holes for the player, if it gives way.
class Look:
	extends RefCounted
	var mesh: Mesh
	var square := 28.0
	var far := INF
	var simple: Mesh
	var simple_from := 0.0
	var whole: ShaderMaterial
	var clear: ShaderMaterial
	var caster: Mesh
	var caster_material: ShaderMaterial
	var has_shadow := false
	# Where its branches are, for those the camera may get into, see `OutOfBranches.Plant`
	var crown := Vector4.ZERO
	var trunk := 0.0

class Square:
	extends RefCounted
	var buffer := PackedFloat32Array()
	# Which copies are in it, of all there are
	var order := PackedInt32Array()
	var box := AABB()
	var largest := 0.0
	var drawn: Array[MultiMeshInstance3D] = []

var look: Look
var count := 0
var squares: Dictionary[Vector2i, Square] = {}

func _init(its_look: Look) -> void: look = its_look

# Another copy, turned around y
func add(x: float, y: float, z: float, turn: float, size: float, color: Color) -> void:
	var key := Vector2i(floori(x / look.square), floori(z / look.square))
	var square: Square = squares.get(key)
	if not square:
		square = Square.new()
		square.box = AABB(Vector3(x, y, z), Vector3.ZERO)
		squares[key] = square
	var c := cos(turn) * size
	var s := sin(turn) * size
	square.buffer.append_array([c, 0.0, s, x, 0.0, size, 0.0, y, -s, 0.0, c, z, color.r, color.g, color.b, 1.0])
	square.order.append(count)
	square.box = square.box.expand(Vector3(x, y, z))
	square.largest = maxf(square.largest, size)
	count += 1

# Once all copies are there. `giving_way` hears about everything that may be in front of the player.
func finish(giving_way: GivingWay = null) -> void:
	var bounds := look.mesh.get_aabb()
	for square: Square in squares.values():
		var reach := maxf(bounds.position.length(), bounds.end.length()) * square.largest
		square.box = square.box.grow(reach)
		var middle := square.box.get_center()
		# What's drawn up to where goes by the plants as they stand
		var around := square.box.size.length() / 2
		square.box = square.box.grow(reach * SWAYS)
		var until := 0.0 if look.far == INF else look.far + around
		var from := look.simple_from + around if look.simple else 0.0
		_draw(square, look.mesh, 0, from if from else until)
		if look.simple: _draw(square, look.simple, from, until)
		if look.caster:
			var shadow := _draw(square, look.caster, 0, until)
			shadow.material_override = look.caster_material if look.caster_material else look.whole
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			square.drawn.pop_back()
			shadow.set_meta("shadow", true)
			square.drawn.append(shadow)
		if look.clear and giving_way:
			for one in square.drawn:
				if one.material_override == look.whole and not one.has_meta("shadow"): giving_way.add(one, middle, around + reach * SWAYS + (OutOfBranches.AROUND if look.crown else 0.0), look.whole, look.clear)
		if look.crown and giving_way: _make_way(square, giving_way.branches)
		square.buffer = PackedFloat32Array()

func _make_way(square: Square, branches: OutOfBranches) -> void:
	var from := square.buffer
	for i in square.order.size():
		var n := i * EACH
		var plant := branches.add(Vector3(from[n + 3], from[n + 7], from[n + 11]), from[n + 5], look.crown, look.trunk)
		plant.copies = square.drawn[0].multimesh
		plant.index = i
		plant.color = Color(from[n + 12], from[n + 13], from[n + 14])

func _draw(square: Square, mesh: Mesh, from: float, until: float) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.mesh = mesh
	copies.instance_count = square.order.size()
	# Those that change later need all of them in memory as well, which Godot would have to ask the graphics card for otherwise, and wait
	if look.crown and mesh == look.mesh: copies.set_instance_color(0, Color.WHITE)
	copies.buffer = square.buffer
	copies.custom_aabb = square.box
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.material_override = look.whole
	node.layers = PLANTS
	node.visibility_range_begin = from
	node.visibility_range_end = until
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if look.has_shadow and not look.caster else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	square.drawn.append(node)
	return node

# Shows only this share of them, from 0 to 1
func set_share(share: float) -> void:
	var last := roundi(count * share)
	for square: Square in squares.values():
		var shown := square.order.bsearch(last)
		for one in square.drawn:
			one.multimesh.visible_instance_count = shown
			one.visible = shown > 0
