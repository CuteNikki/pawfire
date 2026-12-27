class_name Clouds
extends Node3D
# Clouds all around that drift by slowly (clouds.ts). Their shapes come from tools/bakery/sky.ts.

const SHAPES := "res://made/clouds.res"
const SHADER := "res://game/sky/clouds.gdshader"
# How quickly they drift around the island, in radians per second
const DRIFT := 0.004
# Nobody sees them behind more haze than this
const GONE := 0.98
# After the sky, and before everything else that can be seen through
const PRIORITY := -120
const EVERYWHERE := AABB(Vector3.ONE * -500, Vector3.ONE * 1000)

var material := ShaderMaterial.new()
# Whether there are any
var shown := true
# How far they fade into the haze, from 0 to 1
var haze := 0.0
var time := 0.0

func _init() -> void:
	material.shader = load(SHADER)
	material.render_priority = PRIORITY
	var all: CloudShapes = load(SHAPES)
	for i in all.shapes.size():
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.mesh = all.shapes[i]
		copies.instance_count = all.places[i].size()
		for k in copies.instance_count: copies.set_instance_transform(k, all.places[i][k])
		var node := MultiMeshInstance3D.new()
		node.multimesh = copies
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = EVERYWHERE
		add_child(node)

func update(seconds: float) -> void:
	time += seconds
	rotation.y += seconds * DRIFT
	visible = shown and haze < GONE
	if not visible: return
	material.set_shader_parameter("time", time)
	material.set_shader_parameter("haze", haze)
