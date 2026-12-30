class_name UiRound
extends UiButton
# Something round to pick: a color, or a character's face

const LINE := 2.0
const PICKED_LINE := 3.0
static var _paint: ShaderMaterial
# For all that's only colors, and what stands for a picture there
static var _colors: ShaderMaterial
static var _nothing: ImageTexture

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

# The line is around it, in the gap to the next one. With the focus there's the one for that instead, see UiTheme, and what's in it is
# smaller: a wider gap tells it from what's picked, which has its own line in there.
func reach_of_line() -> float: return minf(size.x, size.y) / 2 - (0.0 if not has_focus(true) else LINE + PICKED_LINE if is_picked else LINE)
func has_line() -> bool: return is_picked or not has_focus(true)

func _draw() -> void:
	var middle := size / 2
	var reach := reach_of_line()
	var line := PICKED_LINE if is_picked else LINE
	var around := Ui.color(&"primary") if is_picked else Ui.color(&"ring" if is_hovered() else &"input")
	var inner := reach - LINE
	if not look:
		material = _color_paint()
		if has_line(): _draw_color(middle, reach + line, around, 6 if is_picked else 4)
		if paint == Color.TRANSPARENT: _draw_empty(middle, inner)
		else: _draw_color(middle, inner, paint, 2)
		return
	if material == _colors: material = null
	if has_line(): draw_circle(middle, reach + line / 2, around, false, line, true)
	draw_circle(middle, inner, Ui.color(&"accent"), true, -1, true)
	var picture := Ui.game.picture_of(look, queue_redraw)
	if picture: draw_round(self, picture, middle, inner)

static func _color_paint() -> ShaderMaterial:
	if not _colors:
		_colors = ShaderMaterial.new()
		_colors.shader = preload("res://game/ui/base/round.gdshader")
		_nothing = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_L8))
	_colors.set_shader_parameter(&"lines", Vector2(LINE, PICKED_LINE) * Ui.density)
	return _colors

# A circle, or a ring that ends there: see `round.gdshader`
func _draw_color(middle: Vector2, reach: float, color: Color, kind: int) -> void:
	var side := Vector2.ONE * (reach + 1.0 / Ui.density)
	draw_texture_rect_region(_nothing, Rect2(middle - side, side * 2), Rect2(kind, 0, 1, 1), color, false, false)

# For one without either
func _draw_empty(_middle: Vector2, _reach: float) -> void: pass

# A picture, cut to a circle
static func draw_round(on: CanvasItem, picture: Texture2D, middle: Vector2, reach: float, edge := Color(Studio.WALL)) -> void:
	draw_within(on, picture, Rect2(middle - Vector2(reach, reach), Vector2(reach, reach) * 2), reach, edge)

# A picture with round corners, as something with that color is what is most at its edge. That's what makes the edge smooth.
static func draw_within(on: CanvasItem, picture: Texture2D, room: Rect2, radius: float, edge := Color(Studio.WALL)) -> void:
	# In each of its four corners
	const STEPS := 12
	const SMOOTH := 0.75
	# Before it has its place
	var least := minf(room.size.x, room.size.y)
	if least <= SMOOTH * 2: return
	# Rounder corners than that would cross each other
	radius = minf(radius, least / 2)
	if not on.material:
		if not _paint:
			_paint = ShaderMaterial.new()
			_paint.shader = preload("res://game/ui/base/picture.gdshader")
		on.material = _paint
	if radius * 2 >= maxf(room.size.x, room.size.y): on.draw_circle(room.get_center(), radius, edge, true, -1, true)
	else: on.draw_style_box(UiTheme.box(edge, roundi(radius)), room)
	# Those of a sheet are only a part of it
	var part := Rect2(0, 0, 1, 1)
	if picture is AtlasTexture:
		var sheet: Texture2D = picture.atlas
		part = Rect2(picture.region.position / sheet.get_size(), picture.region.size / sheet.get_size())
		picture = sheet
	var points := PackedVector2Array()
	var places := PackedVector2Array()
	var inner := room.grow(-radius)
	var bend := radius - SMOOTH
	var ends: Array[Vector2] = [inner.end, Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y)]
	for corner in 4:
		for i in STEPS + 1:
			var point := ends[corner] + Vector2.from_angle((corner + float(i) / STEPS) * PI / 2) * bend
			# Those of a circle meet, and the same spot twice is no shape
			if points and points[-1].is_equal_approx(point): continue
			points.append(point)
	if points[0].is_equal_approx(points[-1]): points.remove_at(points.size() - 1)
	for point in points: places.append(part.position + (point - room.position) / room.size * part.size)
	on.draw_colored_polygon(points, Color.WHITE, places, picture)
