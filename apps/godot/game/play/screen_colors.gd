class_name ScreenColors
# Has Vulkan mix colors as OpenGL does here. There, everything is drawn in the colors of the screen: whatever is see-through or glows is
# mixed in those, as in Pawfire. Vulkan takes what's drawn for linear light, and only makes colors of the screen of it at the very
# end. So shaders give it colors of the screen all the same (`unlit` and `shown`), and this undoes what it does at the end.

# How finely the way back is known. What's between two of them is in a straight line.
const STEPS := 2048

static var _environment: Environment

static func are_needed() -> bool: return RenderingServer.get_current_rendering_method() != "gl_compatibility"

# For a camera or a world, or null with OpenGL
static func environment() -> Environment:
	if not are_needed(): return null
	if _environment: return _environment
	var way_back := Image.create_empty(STEPS, 1, false, Image.FORMAT_RGBAF)
	for i in STEPS:
		# In the middle of each pixel, as it's looked up
		var value := (i + 0.5) / STEPS
		var linear := Color(value, value, value).srgb_to_linear()
		way_back.set_pixel(i, 0, linear)
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_CLEAR_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.adjustment_enabled = true
	_environment.adjustment_color_correction = ImageTexture.create_from_image(way_back)
	return _environment
