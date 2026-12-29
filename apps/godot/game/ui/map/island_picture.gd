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
# Whether it's always as high as it is wide, for where there's room for that. On the page of the map it isn't.
var is_square := true
# How round its corners are
var radius := UiTheme.RADIUS_LARGE:
	set(next):
		radius = next
		queue_redraw()
# What can be seen of it, if that's not all: a part of its place, with corners as round
var window := Rect2():
	set(next):
		if window == next: return
		window = next
		look_through(_paint, _window(), radius)

var _picture: Texture2D
var _paint := rounded()
var _half := 0.0

static func of(size: Variant, seed: Variant, more := {}) -> Dictionary: return H.of(IslandPicture, { &"island": { size = str(size), seed = int(seed) } }.merged(more))

# Draws only what's within a window with round corners: see `look_through`
static func rounded() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/ui/map/rounded.gdshader")
	return paint

static func look_through(paint: ShaderMaterial, at: Rect2, its_radius: float) -> void:
	paint.set_shader_parameter(&"window", Vector4(at.position.x, at.position.y, at.size.x, at.size.y))
	paint.set_shader_parameter(&"radius", its_radius)
	paint.set_shader_parameter(&"pixel", 1.0 / Ui.density)

func _window() -> Rect2: return window if window else Rect2(Vector2.ZERO, size)

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL
	material = _paint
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
	look_through(_paint, _window(), radius)
	var all := Rect2(Vector2.ZERO, size)
	if not _picture:
		draw_rect(all, Ui.color(&"muted"))
		return
	if not compares:
		draw_texture_rect(_picture, all, false)
		return
	draw_rect(all, FAR)
	var side := size * _half / Land.WIDEST
	draw_texture_rect(_picture, Rect2((size - side) / 2, side), false)
