class_name BehindMenu
extends MeshInstance3D
# A black wall in the world right behind the menu that is open, a bit smaller than it. The graphics card leaves out everything behind
# it then, which on a phone is nearly all of the picture, and nobody sees that it's there.

# How far its edges are within those of the menu, in pixels: more than its corners are round, and than what the picture is smoothed by
const WITHIN := 10.0

var _paint := ShaderMaterial.new()

func _init() -> void:
	var quad := QuadMesh.new()
	mesh = quad
	_paint.shader = preload("res://game/ui/menu/behind_menu.gdshader")
	# Before anything else
	_paint.render_priority = Material.RENDER_PRIORITY_MIN
	material_override = _paint
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	gi_mode = GI_MODE_DISABLED
	# It's in front of the camera, wherever that is
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	visible = false

# Where the menu is on the screen, or nothing for none
func cover(menu: Rect2) -> void:
	var inner := menu.grow(-WITHIN)
	visible = menu.has_area() and inner.has_area()
	if not visible: return
	var from := inner.position / Ui.size * 2.0 - Vector2.ONE
	var to := inner.end / Ui.size * 2.0 - Vector2.ONE
	_paint.set_shader_parameter(&"covered", Vector4(from.x, -to.y, to.x, -from.y))
