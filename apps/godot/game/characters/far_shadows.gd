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

var heads := _make(true)
var hips := _make(false)


func update(avatars: Array, player: Vector3) -> void:
	var count := 0
	var box := AABB(player, Vector3.ZERO)
	for one: Avatar in avatars:
		var animal := one.animal
		var at := animal.position
		if not animal.is_far or not one.visible or count == MOST or at.distance_to(player) > REACH: continue
		heads.multimesh.set_instance_transform(count, animal.head_place())
		hips.multimesh.set_instance_transform(count, animal.hips_place())
		box = box.expand(at) if count else AABB(at, Vector3.ZERO)
		count += 1
	box = box.grow(AROUND)
	for node: MultiMeshInstance3D in [heads, hips]:
		node.visible = count > 0
		node.multimesh.visible_instance_count = count
		node.custom_aabb = box


static func _make(is_head: bool) -> MultiMeshInstance3D:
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
	node.layers = Animal.IS_ONE
	return node


func _init() -> void: for node: MultiMeshInstance3D in [heads, hips]: add_child(node)
