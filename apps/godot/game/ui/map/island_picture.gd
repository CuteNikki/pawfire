class_name IslandPicture
extends Control
# An island from above, in a square. The one from before stays until the next one is drawn. IslandPicture.of(size, seed, ...)

const FAR := Color("#3a89ab")

# Drawn in the same scale as those of other sizes, with more of the sea around the smaller ones
var compares := false:
	set(next):
		compares = next
		queue_redraw()
# { size, seed }
var island := {}:
	set(next):
		if next == island: return
		island = next
		_ask()
# Whether it's always as high as it is wide, for where there's room for that
var is_square := true

var _picture: Texture2D
var _half := 0.0

static func of(size: Variant, seed: Variant, more := {}) -> Dictionary: return H.of(IslandPicture, { &"island": { size = str(size), seed = int(seed) } }.merged(more))

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL
	clip_contents = true
	accessibility_name = "The island from above"
	resized.connect(func() -> void: if is_square: custom_minimum_size.y = size.x)

func _ask() -> void:
	modulate.a = 0.6
	# It may be there before this comes back
	var picture := Ui.game.picture_of_island(island.size, island.seed, _ask)
	if picture:
		modulate.a = 1
		_picture = picture
		_half = Land.PLANS[StringName(island.size)].half
	queue_redraw()

func _draw() -> void:
	var all := Rect2(Vector2.ZERO, size)
	if not _picture:
		draw_style_box(UiTheme.box(Ui.color(&"muted"), UiTheme.RADIUS_LARGE), all)
		return
	if not compares:
		draw_texture_rect(_picture, all, false)
		return
	draw_rect(all, FAR)
	var side := size * _half / Land.WIDEST
	draw_texture_rect(_picture, Rect2((size - side) / 2, side), false)
