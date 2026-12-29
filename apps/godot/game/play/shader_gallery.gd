class_name ShaderGallery
extends SubViewport
# A room of its own with lights like those of the game, where one small square after the other is drawn: in the sun alone, and with a fire
# and a lamp close by. The graphics driver compiles a program for each of that at the moment it's first drawn, so nothing has to wait
# for them afterwards. It has nothing to do with the island, which doesn't have to be there for it.

# How many pixels wide it is, which nobody sees
const SIDE := 16
# Where the squares are, both ahead of the camera: next to the lamps, and where their light doesn't get
const CLOSE := Vector3.ZERO
const FAR := Vector3(0, 0, -40)
const CAMERA := Vector3(0, 0, 1)
const SQUARE := 0.1
# Shadows of what the lamps themselves don't light are only drawn again once those move
const MOVES := Vector3.UP * 0.1
# Something bigger may be anywhere in the picture
const ROOM := AABB(Vector3.ONE * -0.5, Vector3.ONE)
# How much smaller the picture is drawn than it's shown, for the programs which that takes
const SCALED := 0.5
const SUN_FROM := Vector3(-1, -1, -1)

# What each kind has to be drawn as, one after the other, as a frame takes as long as everything new in it: only in the sun, with a shadow
# of its own, next to a fire, and with a lamp there too
enum { ALONE, WITH_SHADOW, BY_FIRE, BY_BOTH }
const STEPS := [ALONE, WITH_SHADOW, BY_FIRE, BY_BOTH]
# How much work each of them is, compared to each other
const WORK := [2.0, 0.7, 4.5, 2.0]

var has_shadows := true:
	set(value):
		has_shadows = value
		_sun.shadow_enabled = value
var is_scaled := false:
	set(value):
		is_scaled = value
		scaling_3d_scale = SCALED if value else 1.0
var _sun := DirectionalLight3D.new()
var _fire := Lamps.make_light(true)
var _lamp := Lamps.make_light(false)
var _square := QuadMesh.new()
var _shown: Node

func _init() -> void:
	size = Vector2i(SIDE, SIDE)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Lamps.make_room(self, SIDE)
	_square.size = Vector2.ONE * SQUARE
	var camera := Camera3D.new()
	camera.position = CAMERA
	camera.environment = ScreenColors.environment()
	add_child(camera)
	_sun.directional_shadow_mode = SunShadows.MODE
	_sun.directional_shadow_blend_splits = true
	_sun.look_at_from_position(Vector3.ZERO, SUN_FROM)
	add_child(_sun)
	for light in [_fire, _lamp]:
		light.position = CAMERA
		add_child(light)

# Whether there's anything new to draw for a kind in a step
func takes(kind: ShaderKinds.Kind, step: int) -> bool:
	match step:
		WITH_SHADOW: return has_shadows and kind.casts and kind.is_seen
		BY_FIRE: return has_shadows and (kind.casts or kind.is_lit_by_lamps())
		BY_BOTH: return has_shadows and kind.is_lit_by_lamps()
	return true

# Has it in the next picture, and nothing else
func show_kind(kind: ShaderKinds.Kind, step: int) -> void:
	var node: GeometryInstance3D = _many() if kind.is_many else _one()
	if kind.shader != ShaderKinds.NONE:
		var paint := ShaderMaterial.new()
		paint.shader = load(kind.shader)
		node.material_override = paint
	node.position = CLOSE if step >= BY_FIRE else FAR
	_fire.visible = step >= BY_FIRE
	_lamp.visible = step == BY_BOTH
	for light: OmniLight3D in [_fire, _lamp]:
		light.position = CAMERA if light.position != CAMERA else CAMERA + MOVES
		light.force_update_transform()
	node.layers = kind.layers
	if kind.is_lit_by_lamps(): node.layers |= Lamps.BY_FIRE | Lamps.BY_LAMP
	if kind.casts: node.layers |= Lamps.FIRE_CASTS | Lamps.LAMP_CASTS
	node.custom_aabb = ROOM
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not kind.is_seen: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif kind.casts and step != ALONE: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_show(node)

# The same for one that's painted on the screen, which is only in the picture of the next frame
func show_canvas(shader: String) -> void:
	var sheet := ColorRect.new()
	sheet.size = size
	var paint := ShaderMaterial.new()
	paint.shader = load(shader)
	sheet.material = paint
	_show(sheet)

func _show(node: Node) -> void:
	if _shown: _shown.free()
	_shown = node
	add_child(node)
	# The renderer would only hear of its place with the next frame
	if node is Node3D: node.force_update_transform()

func _one() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _square
	return node

func _many() -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = _square
	copies.instance_count = 1
	copies.set_instance_transform(0, Transform3D.IDENTITY)
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	return node
