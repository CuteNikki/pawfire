class_name OwnColor
extends UiRound
# Opens what a player mixes a color with. It shows that color, or all of them while there's a usual one.

const WIDTH := 264.0

# Which color it is now, and what to do with another one: see ColorMixer
var mixer := {}

func _ready() -> void:
	super()
	pressed.connect(func() -> void: UiPopover.open(self, func() -> Variant: return H.view(ColorMixer, mixer, { &"size_flags_horizontal": H.FILL }), WIDTH))

# Every color around a white middle
func _draw_empty(middle: Vector2, reach: float) -> void:
	const PARTS := 24
	const EDGE := 1.5
	var points := PackedVector2Array([middle])
	var colors := PackedColorArray([Color.WHITE])
	var corners := PackedInt32Array()
	for i in PARTS:
		points.append(middle + Vector2.from_angle(TAU * i / PARTS) * (reach - EDGE / 2))
		colors.append(Color.from_hsv(float(i) / PARTS, 0.75, 1.0))
		corners.append_array([0, i + 1, (i + 1) % PARTS + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), corners, points, colors)
	points.append(points[1])
	colors.append(colors[1])
	draw_polyline_colors(points.slice(1), colors.slice(1), EDGE, true)
