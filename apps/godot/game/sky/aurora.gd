class_name Aurora
extends MeshInstance3D
# Northern lights, all across the sky in some nights (aurora.ts). The shader hangs their curtains up.

const SHADER := "res://game/sky/aurora.gdshader"
const CURTAINS := 4
# Pieces of each one along it and up, where it's straight
const ALONG := 420
const UP := 2
# How quickly it comes and goes, as a share of the rest of the way per second
const EASE := 0.5
# Screens show faint light much brighter than it is, so it comes and goes evenly for how bright it looks
const GAMMA := 2.2
# Less than this, of how bright it looks, can't be seen
const FAINT := 0.002
const PRIORITY := -119

# How bright it looks, and how strong its light is, from 0 to 1
var looks := 0.0
var strength := 0.0
var time := 0.0

func _init() -> void:
	mesh = make_curtains()
	var material := ShaderMaterial.new()
	material.shader = load(SHADER)
	material.render_priority = PRIORITY
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	visible = false

static func make_curtains() -> ArrayMesh:
	var places := PackedVector3Array()
	var corners := PackedInt32Array()
	for which in CURTAINS:
		var first := places.size()
		for k in UP + 1:
			for i in ALONG + 1: places.append(Vector3(2.0 * i / ALONG - 1.0, float(k) / UP, which))
		for k in UP:
			for i in ALONG:
				var at := first + k * (ALONG + 1) + i
				corners.append_array([at, at + 1, at + ALONG + 1, at + 1, at + ALONG + 2, at + ALONG + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_INDEX] = corners
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

# `goal` is what its strength should get to
func update(goal: float, seconds: float) -> void:
	looks += (pow(goal, 1.0 / GAMMA) - looks) * (1.0 - exp(-EASE * seconds))
	visible = looks > FAINT
	strength = pow(looks, GAMMA) if visible else 0.0
	time += seconds
