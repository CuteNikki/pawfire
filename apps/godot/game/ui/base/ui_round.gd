class_name UiRound
extends UiButton
# Something round to pick: a color, or a character's face

const LINE := 2.0
const PICKED_LINE := 3.0

var paint := Color.TRANSPARENT:
	set(next):
		paint = next
		queue_redraw()
var is_picked := false:
	set(next):
		is_picked = next
		queue_redraw()
# Whose face it is, if it's one
var look := {}:
	set(next):
		look = next
		queue_redraw()

func _init() -> void:
	holds = false
	theme_type_variation = &"RoundPick"
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS

# As high as it's wide
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and custom_minimum_size.y != size.x: set_deferred(&"custom_minimum_size", Vector2(0, size.x))

func _draw() -> void:
	var middle := size / 2
	var reach := minf(size.x, size.y) / 2
	var line := PICKED_LINE if is_picked else LINE
	draw_circle(middle, reach - line / 2, Ui.color(&"primary") if is_picked else Ui.color(&"ring" if is_hovered() else &"input"), false, line, true)
	var inner := reach - PICKED_LINE - LINE
	draw_circle(middle, inner, Ui.color(&"accent") if look else paint, true, -1, true)
	if not look: return
	var picture := Ui.game.picture_of(look, queue_redraw)
	if picture: draw_round(self, picture, middle, inner)

# A picture, cut to a circle, whose edge fades out over a pixel, or it would have steps
static func draw_round(on: CanvasItem, picture: Texture2D, middle: Vector2, reach: float) -> void:
	const CORNERS := 48
	const EDGE := 0.5
	# Those of a sheet are only a part of it
	var part := Rect2(0, 0, 1, 1)
	if picture is AtlasTexture:
		var sheet: Texture2D = picture.atlas
		part = Rect2(picture.region.position / sheet.get_size(), picture.region.size / sheet.get_size())
		picture = sheet
	var points: PackedVector2Array = [middle]
	var places: PackedVector2Array = [part.get_center()]
	var colors: PackedColorArray = [Color.WHITE]
	var triangles := PackedInt32Array()
	for i in CORNERS:
		var way := Vector2.from_angle(TAU * i / CORNERS)
		points.append_array([middle + way * (reach - EDGE), middle + way * (reach + EDGE)])
		var place := part.get_center() + way / 2 * part.size
		places.append_array([place, place])
		colors.append_array([Color.WHITE, Color(1, 1, 1, 0)])
		var inside := 1 + i * 2
		var next := 1 + (i + 1) % CORNERS * 2
		triangles.append_array([0, inside, next, inside, inside + 1, next, next, inside + 1, next + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), triangles, points, colors, places, PackedInt32Array(), PackedFloat32Array(), picture.get_rid())
