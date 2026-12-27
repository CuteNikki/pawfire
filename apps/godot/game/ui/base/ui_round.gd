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
	# The line is around it, in the gap to the next one
	var reach := minf(size.x, size.y) / 2
	var line := PICKED_LINE if is_picked else LINE
	draw_circle(middle, reach + line / 2, Ui.color(&"primary") if is_picked else Ui.color(&"ring" if is_hovered() else &"input"), false, line, true)
	var inner := reach - LINE
	draw_circle(middle, inner, Ui.color(&"accent") if look else paint, true, -1, true)
	if not look: return
	var picture := Ui.game.picture_of(look, queue_redraw)
	if picture: draw_round(self, picture, middle, inner)

# A picture, cut to a circle
static func draw_round(on: CanvasItem, picture: Texture2D, middle: Vector2, reach: float) -> void:
	const CORNERS := 48
	# Those of a sheet are only a part of it
	var part := Rect2(0, 0, 1, 1)
	if picture is AtlasTexture:
		var sheet: Texture2D = picture.atlas
		part = Rect2(picture.region.position / sheet.get_size(), picture.region.size / sheet.get_size())
		picture = sheet
	var points := PackedVector2Array()
	var places := PackedVector2Array()
	for i in CORNERS:
		var way := Vector2.from_angle(TAU * i / CORNERS)
		points.append(middle + way * reach)
		places.append(part.position + (Vector2(0.5, 0.5) + way / 2) * part.size)
	on.draw_colored_polygon(points, Color.WHITE, places, picture)
