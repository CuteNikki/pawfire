class_name IslandPicture
extends Control
# An island from above, in a square. The one from before stays until the next one is drawn. IslandPicture.of(size, seed, ...)

const FAR := Color("#3a89ab")

# Drawn in the same scale as those of other sizes, with more of the sea around the smaller ones
var compares := false:
	set(next):
		compares = next
		_inner.queue_redraw()
# { size, seed }
var island := {}:
	set(next):
		if next == island: return
		island = next
		_ask()
# Whether it's always as high as it is wide, for where there's room for that. On the page of the map it isn't, and what it's in has
# the round corners: Godot shows nothing of what's cut out of something that's cut out itself.
var is_square := true:
	set(next):
		is_square = next
		clip_children = CLIP_CHILDREN_ONLY if next else CLIP_CHILDREN_DISABLED

# How round its corners are, if it's a square
var radius := UiTheme.RADIUS_LARGE:
	set(next):
		radius = next
		queue_redraw()

var _picture: Texture2D
# Drawn within the round corners of this
var _inner := Control.new()
var _half := 0.0

static func of(size: Variant, seed: Variant, more := {}) -> Dictionary: return H.of(IslandPicture, { &"island": { size = str(size), seed = int(seed) } }.merged(more))

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL
	clip_children = CLIP_CHILDREN_ONLY
	_inner.mouse_filter = MOUSE_FILTER_IGNORE
	_inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_inner.draw.connect(_draw_inner)
	add_child(_inner)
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
	_inner.queue_redraw()

# What can be seen of it
func _draw() -> void: if is_square: draw_style_box(UiTheme.box(Color.WHITE, radius), Rect2(Vector2.ZERO, size))

func _draw_inner() -> void:
	var all := Rect2(Vector2.ZERO, size)
	if not _picture:
		_inner.draw_rect(all, Ui.color(&"muted"))
		return
	if not compares:
		_inner.draw_texture_rect(_picture, all, false)
		return
	_inner.draw_rect(all, FAR)
	var side := size * _half / Land.WIDEST
	_inner.draw_texture_rect(_picture, Rect2((size - side) / 2, side), false)
