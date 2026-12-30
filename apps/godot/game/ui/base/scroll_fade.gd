class_name ScrollFade
extends Control
# Lets what scrolls fade out at the top and the bottom, wherever there's more of it. It lies on top of a UiScroll, the first in the
# same container, in the color of the panel around both of them, which costs next to nothing to draw.

# How high it is, and at most how much of what can be seen it may take
const HIGH := 28.0
const MOST := 0.2
# So much of it hides all there is, at the very edge, or what's cut off there would still be seen
const SOLID := 0.2
# It's as strong as it gets once so many pixels are hidden
const SOON := 6.0
# How high each of its lines is, in pixels of the screen
const STEP := 1.0

var _panel: PanelContainer

func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE

func _ready() -> void:
	var bar := _scroll().get_v_scroll_bar()
	bar.changed.connect(queue_redraw)
	bar.value_changed.connect(queue_redraw.unbind(1))
	resized.connect(queue_redraw)

func _notification(what: int) -> void: if what == NOTIFICATION_THEME_CHANGED: queue_redraw()

func _scroll() -> UiScroll: return get_parent().get_child(0)

# What's behind the words: the first panel around them that has a color
func _behind() -> StyleBoxFlat:
	var node := get_parent()
	while node is Control:
		_panel = node as PanelContainer
		var box: StyleBoxFlat = _panel.get_theme_stylebox(&"panel") as StyleBoxFlat if _panel else null
		if box and box.draw_center and box.bg_color.a > 0.0: return box
		node = node.get_parent()
	return null

static func height_in(high: float) -> float: return minf(HIGH, high * MOST)

# How much it hides at the top and at the bottom. It comes and goes along with what's hidden, so that nothing appears at once.
func strengths() -> Vector2:
	var bar := _scroll().get_v_scroll_bar()
	var below := bar.max_value - bar.page - bar.value
	return Vector2(clampf(bar.value / SOON, 0, 1), clampf(below / SOON, 0, 1))

func _draw() -> void:
	var strong := strengths()
	if strong == Vector2.ZERO: return
	var box := _behind()
	if not box: return
	var room := Rect2(_panel.global_position - global_position, _panel.size)
	if strong.x > 0: _fade(box, room, height_in(size.y), strong.x, false)
	if strong.y > 0: _fade(box, room, height_in(size.y), strong.y, true)

func _fade(box: StyleBoxFlat, room: Rect2, high: float, strength: float, is_low: bool) -> void:
	var step := STEP / Ui.density
	# Up to the bar
	var wide := size.x - UiScroll.WIDTH + UiScroll.INTO_BAR
	for i in ceili(high / step):
		var from_edge := i * step
		var y := size.y - from_edge - step if is_low else from_edge
		var left := maxf(0, room.position.x + _corner(box, y + step / 2 - room.position.y, room.size.y, false))
		var right := minf(wide, room.end.x - _corner(box, y + step / 2 - room.position.y, room.size.y, true))
		var color := box.bg_color
		color.a *= strength * smoothstep(0.0, 1 - SOLID, 1 - from_edge / high)
		draw_rect(Rect2(left, y, right - left, step), color)

# How far in from its side a round corner of the panel is, so far from its top
static func _corner(box: StyleBoxFlat, from_top: float, high: float, is_right: bool) -> float:
	var is_top := from_top < high / 2
	var radius := float(box.get_corner_radius((CORNER_TOP_RIGHT if is_right else CORNER_TOP_LEFT) if is_top else (CORNER_BOTTOM_RIGHT if is_right else CORNER_BOTTOM_LEFT)))
	var into := radius - (from_top if is_top else high - from_top)
	return radius - sqrt(maxf(0, radius * radius - into * into)) if into > 0 else 0.0
