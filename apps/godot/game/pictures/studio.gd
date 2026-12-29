class_name Studio
extends SubViewport
# Somewhere to take pictures for the interface, in front of a plain wall. All of them are on one sheet, each in its own cell, so
# nothing is ever read back from the graphics card, and the interface draws many of them at once.
# What a picture is taken of stands on the `stage`, which is as big as one cell. So whatever doesn't fit is cut off there, and never
# ends up on the picture next to it. What's within another one is drawn first, so the sheet gets it in the same frame.

# How `game/light.gdshaderinc` lights what's in here, whatever time it is outside
const IN_STUDIO := 1
const AS_SHAPE := 2
const WALL := "#f3cfa6"
const DISTANCE := 4.0
const BEHIND := 3.0

var cell: Vector2i
var cells: Vector2i
# How high a cell is where the subject stands, in metres
var high := 1.0:
	set(next):
		high = next
		_aim()
var middle := Vector2.ZERO:
	set(next):
		middle = next
		_aim()
var camera := Camera3D.new()
var stage := SubViewport.new()
var _onto := Sprite2D.new()
var _wall := MeshInstance3D.new()
var _at := Vector2i.ZERO
# What's in each cell, the one that was used longest ago first
var _kept := {}
var _free: Array[Vector2i] = []
# Which picture each control shows, by its instance id
var _shown_by := {}

func _init(its_cell: Vector2i, its_cells: Vector2i, is_flat: bool) -> void:
	cell = its_cell
	cells = its_cells
	size = cell * cells
	disable_3d = true
	# What was drawn before stays, and the wall covers what was in its cell
	render_target_clear_mode = CLEAR_MODE_NEVER
	render_target_update_mode = UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	stage.size = cell
	stage.own_world_3d = true
	stage.render_target_update_mode = UPDATE_DISABLED
	stage.positional_shadow_atlas_size = 0
	add_child(stage)
	_onto.texture = stage.get_texture()
	_onto.centered = false
	var copied := ShaderMaterial.new()
	copied.shader = preload("res://game/pictures/copied.gdshader")
	_onto.material = copied
	add_child(_onto)
	var environment := ScreenColors.environment().duplicate() if ScreenColors.are_needed() else Environment.new()
	environment.background_mode = Environment.BG_KEEP
	camera.environment = environment
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if is_flat else Camera3D.PROJECTION_FRUSTUM
	stage.add_child(camera)
	# Nothing is lit in Godot's renderer without one
	stage.add_child(DirectionalLight3D.new())
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/pictures/wall.gdshader")
	paint.set_shader_parameter(&"color", Paints.plain(Color(WALL)))
	_wall.mesh = QuadMesh.new()
	_wall.material_override = paint
	stage.add_child(_wall)
	for y in cells.y: for x in cells.x: _free.append(Vector2i(x, y))

func _aim() -> void:
	var is_flat := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	if is_flat: camera.set_orthogonal(high, 0.1, DISTANCE + BEHIND + 1)
	# The frustum is measured at its near end
	else: camera.set_frustum(high / DISTANCE, Vector2.ZERO, 1.0, DISTANCE + BEHIND + 1)
	camera.position = Vector3(middle.x, middle.y, DISTANCE)
	var further := 1.0 if is_flat else (DISTANCE + BEHIND) / DISTANCE
	(_wall.mesh as QuadMesh).size = Vector2(high * cell.x / cell.y, high) * further
	_wall.position = Vector3(middle.x, middle.y, -BEHIND)

# Nothing is drawn while the window is minimized, so whatever was taken then would stay empty
static func can_take() -> bool: return DisplayServer.window_can_draw()

func has(name: String) -> bool: return _kept.has(name)

func of(name: String) -> Texture2D:
	var picture: AtlasTexture = _kept[name]
	_kept.erase(name)
	_kept[name] = picture
	return picture

# Notes what a control shows from now on, so nothing else takes that cell while it can be seen
func _show_on(control_id: int, name: String) -> void: _shown_by[control_id] = name

# The one that was used longest ago of those that nobody sees now, or of all if there's no such one
func _oldest() -> String:
	var seen := {}
	for id: int in _shown_by.keys():
		var control := instance_from_id(id) as CanvasItem
		if not control: _shown_by.erase(id)
		elif control.is_visible_in_tree(): seen[_shown_by[id]] = true
	for name: String in _kept: if not seen.has(name): return name
	return _kept.keys()[0]

# Finds a cell for a picture, and draws what stands there now into it
func take(name: String) -> AtlasTexture:
	if _free: _at = _free.pop_front()
	else:
		var oldest := _oldest()
		_at = Vector2i((_kept[oldest] as AtlasTexture).region.position) / cell
		_kept.erase(oldest)
	_onto.position = _at * cell
	var picture := AtlasTexture.new()
	picture.atlas = get_texture()
	picture.region = Rect2(_at * cell, cell)
	_kept[name] = picture
	stage.render_target_update_mode = UPDATE_ONCE
	render_target_update_mode = UPDATE_ONCE
	return picture
