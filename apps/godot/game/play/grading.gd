class_name Grading
extends CanvasLayer
# Makes the world, and nothing that lies over it, brighter or more colorful, as in the settings (`setSettings` in game.ts)

# Under everything else
const LAYER := -1
const BRIGHTNESS := { &"dim": 0.8, &"usual": 1.0, &"bright": 1.15 }
const COLORS := { &"soft": 0.75, &"usual": 1.0, &"vivid": 1.25 }

var _paint := ShaderMaterial.new()

func _init() -> void:
	layer = LAYER
	_paint.shader = load("res://game/play/grading.gdshader")
	var sheet := ColorRect.new()
	sheet.material = _paint
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	follow()

func follow() -> void:
	var brightness: float = BRIGHTNESS[Settings.of(&"brightness")]
	var colors: float = COLORS[Settings.of(&"colors")]
	# Only when there's something to change, as it's one more thing to do for every frame
	visible = brightness != 1.0 or colors != 1.0
	_paint.set_shader_parameter(&"brightness", brightness)
	_paint.set_shader_parameter(&"colors", colors)
