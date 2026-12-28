class_name LookPicture
extends Control
# Someone's face in a circle. Props: look, side, ring: on top of the world, the color of the ring around it, which stands out from any ground.

# How wide that is. It's outside of the picture, which is as large with one as without.
const RING := 2.0

var props := {}:
	set(next):
		props = next
		custom_minimum_size = Vector2(props.side, props.side)
		queue_redraw()

func _init() -> void:
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

static func of(look: Variant, side: float, ring := &"") -> Dictionary: return H.of(LookPicture, { &"props": { &"look": look if look else {}, &"side": side, &"ring": ring } })

func _draw() -> void:
	var middle := size / 2
	var reach: float = props.side / 2.0
	if props.ring: draw_style_box(UiTheme.shaded(UiTheme.box(Ui.color(props.ring), ceili(reach + RING)), 4, 2), Rect2(Vector2.ZERO, size).grow(RING))
	draw_circle(middle, reach, UiButton.behind(self, queue_redraw), true, -1, true)
	if not props.look: return
	var picture := Ui.game.picture_of(props.look, queue_redraw)
	if picture: UiRound.draw_round(self, picture, middle, reach)
	else:
		var side := reach
		draw_texture_rect(UiIcon.of(&"cat"), Rect2(middle - Vector2(side, side) / 2, Vector2(side, side)), false, Ui.color(&"muted-foreground", 0.4))
