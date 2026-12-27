class_name FindPicture
extends Control
# A picture of something to catch, or of its shape only, and how often it was caught

const WIDE := 7.0 / 4.0

# { find, is_known, total }
var props := {}:
	set(next):
		props = next
		queue_redraw()

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(func() -> void: custom_minimum_size.y = roundf(size.x / WIDE))

func _draw() -> void:
	const EDGE := 6.0
	draw_style_box(UiTheme.box(Ui.color(&"accent"), UiTheme.RADIUS_LARGE), Rect2(Vector2.ZERO, size))
	var picture := Ui.game.picture_of_find(props.find, props.is_known, queue_redraw)
	if picture:
		var fits := minf(size.x / picture.get_width(), size.y / picture.get_height())
		var room := picture.get_size() * fits
		draw_texture_rect(picture, Rect2((size - room) / 2, room), false, Color(Color.WHITE if props.is_known or not Ui.is_dark else Color(0.5, 0.5, 0.5)))
	else:
		var side := size.y * 0.4
		draw_texture_rect(UiIcon.of(&"fish"), Rect2((size - Vector2(side, side)) / 2, Vector2(side, side)), false, Ui.color(&"muted-foreground", 0.4))
	if not props.total: return
	var words := "%dx" % props.total
	var font := get_theme_font(&"font", &"SmallInk")
	var text_size := get_theme_font_size(&"font_size", &"SmallInk")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 16
	var badge := Rect2(size.x - EDGE - wide, EDGE, wide, 20)
	draw_style_box(UiTheme.box(Ui.color(&"card"), UiTheme.ROUND), badge)
	draw_string(font, badge.position + Vector2(8, 14), words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Ui.color(&"foreground"))
