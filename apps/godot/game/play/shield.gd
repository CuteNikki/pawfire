class_name Shield
extends MeshInstance3D
# Keeps the graphics chip from working out what's behind a menu, where nobody sees it: a sheet right before the camera, as large as the
# menu that lies over it anyway. On a phone that's nearly all of the picture.

# How much further away than the closest that's drawn it is
const BEYOND := 1.2
# Below this share of the picture it isn't worth it
const LEAST := 0.1
# Before anything else
const FIRST := -128
# How often to look for a menu while there's none, in seconds
const LOOKS := 0.1

var _camera: Camera3D
var _sheet := QuadMesh.new()
var _paint := ShaderMaterial.new()
var _owed := 0.0

func _init(camera: Camera3D) -> void:
	_camera = camera
	_paint.shader = preload("res://game/pictures/wall.gdshader")
	_paint.render_priority = FIRST
	mesh = _sheet
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

# After the camera is where it belongs
func update(seconds: float) -> void:
	# It may come a little later than a menu, but has to be gone together with it
	_owed += seconds
	if not visible and _owed < LOOKS: return
	_owed = 0.0
	var rect := _covered()
	var size := get_viewport().get_visible_rect().size
	visible = rect.get_area() > size.x * size.y * LEAST
	if not visible: return
	var far := _camera.near * BEYOND
	var from := _camera.to_local(_camera.project_position(rect.position, far))
	var to := _camera.to_local(_camera.project_position(rect.end, far))
	position = (from + to) / 2.0
	_sheet.size = Vector2(absf(to.x - from.x), absf(to.y - from.y))

# Where a menu has nothing to see through it. Its corners are round, and it's only there once it has appeared.
func _covered() -> Rect2:
	var most := Rect2()
	for sheet: UiSheet in get_tree().get_nodes_in_group(UiSheet.ALL):
		if sheet.modulate.a < 1.0 or not sheet.is_visible_in_tree(): continue
		for child in sheet.get_children():
			var panel := child as PanelContainer
			if not panel or not panel.visible or panel.modulate.a < 1.0: continue
			var look := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
			if not look or look.bg_color.a < 1.0: continue
			var rect := panel.get_global_rect().grow(-look.corner_radius_top_left)
			if rect.size.x > 0.0 and rect.size.y > 0.0 and rect.get_area() > most.get_area():
				most = rect
				_paint.set_shader_parameter(&"color", look.bg_color)
	return most
