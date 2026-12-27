class_name BoardMarks
extends MultiMeshInstance3D
# What cells of all tables are marked with, drawn at once

# The colors on the screen, and how much of what's below them is left
const TINTS: Dictionary[StringName, Color] = {
	# From where to where the last one went
	&"last": Color(Color("#f4c04a"), 0.38),
	&"marked": Color(Color("#e2674a"), 0.6),
	&"won": Color(Color("#ffd75e"), 0.7),
	&"cursor": Color(Color("#ffffff"), 0.35),
	&"picked": Color(Color("#7cc36a"), 0.65),
	&"target": Color(Color("#4f9e48"), 0.8),
}
# What the shader makes of them, as shares of a cell: on a board that lies there, and on one that stands
const FORMS: Dictionary[StringName, Color] = { &"square": Color(0, 0.485, 1), &"dot": Color(0, 0.17, 0), &"ring": Color(0.38, 0.47, 0) }
const STANDING_FORMS: Dictionary[StringName, Color] = { &"square": Color(0, 0.44, 0), &"dot": Color(0.3, 0.42, 0), &"ring": Color(0.36, 0.47, 0) }
const FIRST_ROOM := 32

# One of them, where it is in the world
class Mark:
	var tint: StringName
	var form: Color
	var at: Transform3D

func _init() -> void:
	var sheet := QuadMesh.new()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = sheet
	multimesh.instance_count = FIRST_ROOM
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/boards/mark.gdshader")
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

func show_all(marks: Array[Mark]) -> void:
	visible = marks.size() > 0
	if multimesh.instance_count < marks.size(): multimesh.instance_count = nearest_po2(marks.size())
	multimesh.visible_instance_count = marks.size()
	for i in marks.size():
		multimesh.set_instance_transform(i, marks[i].at)
		multimesh.set_instance_color(i, TINTS[marks[i].tint])
		multimesh.set_instance_custom_data(i, marks[i].form)
