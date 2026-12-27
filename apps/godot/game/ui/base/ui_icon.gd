class_name UiIcon
extends UiBox
# One of the icons, in the color of the text around it

var icon: StringName:
	set(next):
		if next == icon: return
		icon = next
		queue_redraw()
# What it's filled with, by the name of a color, if it is
var fill := &"":
	set(next):
		fill = next
		queue_redraw()

static var _made: Dictionary[String, DPITexture] = {}

static func texture(name: StringName, side: float, stroke := 2.0, filled := false) -> DPITexture:
	var key := "%s %s %s %s" % [name, side, stroke, filled]
	if key in _made: return _made[key]
	var svg := (
		"<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='%s' stroke='%s' stroke-width='%s' stroke-linecap='round' stroke-linejoin='round'>%s</svg>"
		% ["white" if filled else "none", "white" if stroke > 0 else "none", stroke, Icons.ALL[name]]
	)
	_made[key] = DPITexture.create_from_string(svg, side / 24)
	return _made[key]

func wide(_which: int) -> float: return UiLength.of(style.width, 0) if style.width.x != INF and style.width.y == 0.0 else ink.icon
func tall(_width: float) -> float: return UiLength.of(style.height, 0) if style.height.x != INF and style.height.y == 0.0 else ink.icon

func _draw_inside() -> void:
	var side := minf(size.x, size.y)
	if side <= 0: return
	var rect := Rect2((size - Vector2.ONE * side) / 2, Vector2.ONE * side)
	var stroke := style.stroke if style.stroke else 2.0
	if fill: draw_texture_rect(texture(icon, side, 0, true), rect, false, Ui.color(fill))
	draw_texture_rect(texture(icon, side, stroke), rect, false, ink.color)
