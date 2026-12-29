extends "res://tests/checks.gd"
# What goes for the player to be seen, in real pictures: a post right in front of their face, and a tree that the camera is in.
# Pictures need a screen, also one that nobody sees: godot --path . --script tests/see_through.gd. With --headless it only reads the shaders.

const SIZE := 160
const EYES := 0.9
const AWAY := 5.2
# How close behind a post they stand, in metres, and how much around the middle of their face counts, in pixels
const BEHIND := 0.45
const FACE := 2
const PAINT := Color.MAGENTA

var _view := SubViewport.new()
var _camera := Camera3D.new()

func run() -> void:
	for kind: String in ["pine", "leafy", "bush", "rock"]: _reads(kind + "_clear", "gone > dots_at")
	for kind: String in ["pine", "leafy", "bush", "rock", "thing", "tent", "sign", "festive"]: _reads(kind + "_clear", "SEE_THROUGH_AT(")
	if DisplayServer.get_name() == "headless":
		print("no screen, so there are no pictures to look at")
		return
	_view.size = Vector2i(SIZE, SIZE)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.fov = 50.0
	_view.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation.x = -1.0
	_view.add_child(sun)
	root.add_child(_view)
	await _posts()
	await _trees()
	_view.queue_free()

func _reads(shader: String, what: String) -> void:
	var texts := PackedStringArray()
	ShaderTour._read("res://game/island/%s.gdshader" % shader, texts, {})
	is_true("".join(texts).contains(what), "%s has %s" % [shader, what])

func _look(from: Vector3, eyes: Vector3) -> void:
	_camera.look_at_from_position(from, eyes)
	RenderingServer.global_shader_parameter_set("sight", -(_camera.global_transform.affine_inverse() * eyes))

# How much of the picture something is in, from 0 to 1, or how many of so many pixels around its middle show the face
func _share(around := SIZE / 2, of_face := false) -> float:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	var there := 0
	var from := SIZE / 2 - around
	for x in range(from, from + around * 2): for y in range(from, from + around * 2): 
		var pixel := picture.get_pixel(x, y)
		there += int(pixel.a > 0.5 and (not of_face or pixel.is_equal_approx(PAINT)))
	return there / float(around * around * 4)

func _posts() -> void:
	var paints := ThingPaints.new()
	var mesh := ThingShelf.open("island").shape("shelter 0").mesh()
	# Where one of its posts is
	var corner := Vector2.ZERO
	var count := 0
	for at: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: corner = corner.max(Vector2(at.x, at.z)) if at.y > 0.6 and at.y < 1.4 else corner
	for at: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: if at.y > 0.6 and at.y < 1.4 and Vector2(at.x, at.z).distance_to(corner) < 0.35: count += 1
	is_true(count > 0, "there's a post at %s" % corner)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	_view.add_child(node)
	var face := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	face.mesh = ball
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = PAINT
	face.material_override = paint
	_view.add_child(face)
	var post := Vector3(corner.x - 0.07, EYES, corner.y - 0.07)
	# From outside
	for way: Vector3 in [Vector3(1, 0.3, 0.2), Vector3(0.2, 0.3, 1)]:
		way = way.normalized()
		var eyes := post - way * BEHIND
		face.position = eyes
		_look(eyes + way * AWAY, eyes)
		node.material_override = paints.things.whole
		var before := await _share(FACE, true)
		node.material_override = paints.things.clear
		var after := await _share(FACE, true)
		is_true(before < 0.3, "a post is in front of their face: %.2f of it to be seen" % before)
		is_true(after > 0.9, "and makes way for it: %.2f" % after)
	face.free()
	node.free()

func _trees() -> void:
	var shapes: NatureShapes = load(Nature.SHAPES)
	for kind: StringName in [&"pine", &"oak"]:
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_colors = true
		copies.mesh = shapes.meshes[kind]
		copies.instance_count = 1
		copies.set_instance_transform(0, Transform3D.IDENTITY)
		var node := MultiMeshInstance3D.new()
		node.multimesh = copies
		var material := ShaderMaterial.new()
		material.shader = load("res://game/island/%s_clear.gdshader" % Nature.TREES[kind].shader)
		node.material_override = material
		_view.add_child(node)
		# With the player in front of it, so there's no hole for them
		_look(Vector3(0, 3, 14), Vector3(0, 3, 8))
		var seen: Array[float] = []
		for left: float in [1.0, 0.5, 0.0]:
			copies.set_instance_color(0, Color(1, 1, 1, left))
			seen.append(await _share())
		is_true(seen[0] > 0.03, "%s: all there: %.3f" % [kind, seen[0]])
		is_true(absf(seen[1] / maxf(seen[0], 0.001) - 0.5) < 0.12, "%s: half of it on the way, %.2f" % [kind, seen[1] / maxf(seen[0], 0.001)])
		is_equal(seen[2], 0.0, "%s: nothing in the end" % kind)
		node.free()
