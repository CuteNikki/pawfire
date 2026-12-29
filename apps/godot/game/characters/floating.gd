class_name Floating
extends Node3D
## What floats up from a cat's head: little hearts when it feels loved, and Zs while it sleeps.

## Half as wide as one is, in metres.
const SIZE := 0.05
const COUNT := 3
## How long one takes to float away, in seconds, and how far up it gets, in metres. Zs stay below the name of whoever sleeps.
const LIFE := 1.4
const RISE := 0.4
const RISE_SNORES := 0.28
const SNORES := 0.5

static var _meshes: Dictionary[bool, ArrayMesh] = {}

## How fast they come and go.
var _pace: float
var _rise: float
var _ages := PackedFloat32Array()
var _alive: Array[bool] = []
var _pieces: Array[MeshInstance3D] = []


func _init(is_heart: bool) -> void:
	_pace = 1.0 if is_heart else SNORES
	_rise = RISE if is_heart else RISE_SNORES
	if is_heart not in _meshes: _meshes[is_heart] = _shape(is_heart)
	for i in COUNT:
		var piece := MeshInstance3D.new()
		piece.mesh = _meshes[is_heart]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.top_level = true
		piece.visible = false
		_pieces.append(piece)
		_alive.append(false)
		# One after the other
		_ages.append(LIFE * (1.0 - float(i) / COUNT))
		add_child(piece)


static func _shape(is_heart: bool) -> ArrayMesh:
	var line := PackedVector2Array()
	if is_heart:
		var curve := Curve2D.new()
		curve.add_point(Vector2(0, -1), Vector2.ZERO, Vector2(-0.5, 0.45))
		curve.add_point(Vector2(-1, 0.35), Vector2(-0.05, -0.5), Vector2(0.05, 0.5))
		curve.add_point(Vector2(0, 0.42), Vector2(-0.25, 0.53), Vector2(0.25, 0.53))
		curve.add_point(Vector2(1, 0.35), Vector2(-0.05, 0.5), Vector2(0.05, -0.5))
		curve.add_point(Vector2(0, -1), Vector2(0.5, 0.45))
		line = curve.tessellate(4, 3.0)
		line.remove_at(line.size() - 1)
	else:
		line = PackedVector2Array([
			Vector2(-0.85, 0.85), Vector2(0.85, 0.85), Vector2(0.85, 0.43), Vector2(-0.22, -0.43), Vector2(0.85, -0.43),
			Vector2(0.85, -0.85), Vector2(-0.85, -0.85), Vector2(-0.85, -0.43), Vector2(0.22, 0.43), Vector2(-0.85, 0.43),
		])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var corners := PackedVector3Array()
	for at in line: corners.append(Vector3(at.x, at.y, 0.0) * SIZE)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(line)
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/characters/floating.gdshader")
	paint.set_shader_parameter(&"color", Paints.plain(Color("ff8fa3") if is_heart else Color("8ea2f0")))
	shape.surface_set_material(0, paint)
	return shape


## Whether any of them can be seen.
func is_on() -> bool: return true in _alive


## `yaw` is where the camera is, in the world. Those on their way finish it when `flows` ends.
func update(flows: bool, animal: Animal, yaw: float, seconds: float) -> void:
	if not flows and true not in _alive: return
	for i in COUNT:
		var piece := _pieces[i]
		_ages[i] += seconds * _pace
		if _ages[i] >= LIFE:
			_ages[i] = fmod(_ages[i], LIFE)
			_alive[i] = flows
			if flows: piece.position = animal.head_top() + Vector3(cos(yaw), 0.0, -sin(yaw)) * (randf() - 0.5) * 0.5
		piece.visible = _alive[i]
		if not _alive[i]: continue
		var part := _ages[i] / LIFE
		piece.position.y += _rise / LIFE * seconds * _pace
		piece.basis = Basis.from_euler(Vector3(0.0, yaw, sin(part * 7.0 + i * 2) * 0.25)) * Basis.from_scale(Vector3.ONE * maxf(0.01, minf(1.0, part * 5.0) * (1.0 - part * 0.3)))
		piece.set_instance_shader_parameter(&"covers", minf(1.0, (1.0 - part) * 2.5))
