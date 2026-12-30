class_name FarShadows
extends Node3D
# The shadows of everyone who isn't close, as a head and a body each: far-shadows.ts of Pawfire. Their own shapes would have to be
# drawn one by one for every side of every light, and these are drawn all at once.

# Beyond what any shadow of the sun reaches, there's no need for one, in metres from the player
const REACH := 46.0
# How far their shapes go beyond their middle, in metres
const AROUND := 1.0
const MOST := Camps.HUB_PLAYERS
const HEAD := [Vector3(0, 0.03, 0), Vector3(0.39, 0.31, 0.3)]
const HIPS := [Vector3(0, 0.05, 0), Vector3(0.19, 0.26, 0.17)]
# How far its ears lean to the side, in radians, and where their middle is
const EAR_LEANS := 0.3
const EAR_AT := Vector3(0.25, 0.4, 0)

var plain: Array[MultiMeshInstance3D] = [_make(true, Figure.IS_ONE), _make(false, Figure.IS_ONE)]
# Of those with a light in their paw, which would shine on nothing but the inside of these
var lit: Array[MultiMeshInstance3D] = [_make(true, Figure.HAS_LIGHT), _make(false, Figure.HAS_LIGHT)]
# How many of both kinds there were the last time, which nobody knows at first
var _before: Array[int] = [-1, -1]


func update(avatars: Array, player: Vector3) -> void:
	var counts: Array[int] = [0, 0]
	var boxes: Array[AABB] = [AABB(player, Vector3.ZERO), AABB(player, Vector3.ZERO)]
	for one: Avatar in avatars:
		var animal := one.animal
		if not animal.is_far or not one.visible: continue
		var at := animal.position
		var kind := int(animal.has_lamp)
		var count := counts[kind]
		if count == MOST or at.distance_to(player) > REACH: continue
		var copies := lit if kind else plain
		copies[0].multimesh.set_instance_transform(count, animal.head_place())
		copies[1].multimesh.set_instance_transform(count, animal.hips_place())
		boxes[kind] = boxes[kind].expand(at) if count else AABB(at, Vector3.ZERO)
		counts[kind] = count + 1
	for kind in 2:
		if counts[kind] == 0 and _before[kind] == 0: continue
		_before[kind] = counts[kind]
		for node in lit if kind else plain:
			node.visible = counts[kind] > 0
			node.multimesh.visible_instance_count = counts[kind]
			node.custom_aabb = boxes[kind].grow(AROUND)


static func _make(is_head: bool, layer: int) -> MultiMeshInstance3D:
	var parts := SurfaceTool.new()
	parts.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	var spot: Array = HEAD if is_head else HIPS
	parts.append_from(ball, 0, Transform3D(Basis.from_scale(spot[1]), spot[0]))
	if is_head:
		var ear := CylinderMesh.new()
		ear.top_radius = 0.0
		ear.bottom_radius = 0.12
		ear.height = 0.3
		ear.radial_segments = 4
		ear.rings = 0
		for side: float in [-1.0, 1.0]: parts.append_from(ear, 0, Transform3D(Basis(Vector3.BACK, -side * EAR_LEANS), EAR_AT * Vector3(side, 1, 1)))
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = parts.commit()
	copies.instance_count = MOST
	copies.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.layers = layer
	return node


func _init() -> void: for node in plain + lit: add_child(node)
