class_name FocusRing
extends StyleBox
# The line around a button that has the focus, for one with a color much like that: there's a gap between them, at the edge of the
# button, so that the line is where it always is and never lies over anything else

var _ring: StyleBoxFlat
var _gap: StyleBoxFlat

static func of(ring: StyleBoxFlat, gap: StyleBoxFlat) -> FocusRing:
	var both := FocusRing.new()
	both._ring = ring
	both._gap = gap
	return both

func _draw(on: RID, room: Rect2) -> void:
	_ring.draw(on, room)
	_gap.draw(on, room)

# All of it is drawn, also around the button
func _get_draw_rect(room: Rect2) -> Rect2: return room.grow(UiTheme.RING)
