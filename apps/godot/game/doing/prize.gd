class_name Prize
extends MeshInstance3D
# Something that was caught, looking along x: Prize in catches.ts of Pawfire. It is one thing to draw,
# with their skin and their loose laces.

# The skins in game/doing/held.gdshaderinc, by number. Blåhaj has a picture instead.
const SKINS: Array[String] = ["minnow", "perch", "mackerel", "clownfish", "pufferfish", "tuna", "goldfish"]
const SHOES: Array[String] = ["old-boot", "rain-boot", "sneaker"]
# How long something is to hold, in metres. The small ones are shown bigger than life, or nobody could tell them apart.
const LEAST := 0.24
const MOST := 0.85
# How long something is that gets the usual line around it. Shorter ones get a thinner one, down to a share of it.
const USUAL_LENGTH := 0.5
const THINNEST := 0.45
# What a golden fish shines by itself, linear
const GOLD := Vector3(0.25, 0.11474, 0.0)
# How far shoelaces swing for every metre that the shoe swings to the side
const LACES_LAG := 0.8

var caught: Dictionary
var length: float
# Both it and its shape are only there once the browser has them
var paint: ShaderMaterial


static func length_of(of: Dictionary) -> float: return clampf(0.16 + of.size / 115.0, LEAST, MOST)


func _init(from: Dictionary) -> void:
	caught = from
	length = length_of(from)
	Later.when_there(Later.THINGS, _take_shape)


func _take_shape() -> void:
	var kind: String = caught.kind
	var shape := kind
	var file := "fish"
	if kind == "boot":
		file = "boots"
		shape = SHOES[int(caught.style) % SHOES.size()]
	elif kind == "blahaj": file = "blahaj"
	mesh = HeldShapes.open(file).meshes[shape]
	paint = paint_for(caught, HeldShapes.open(file), shape)
	material_override = paint


# What `shape` is drawn with, one of `shapes` that's one long
static func paint_for(from: Dictionary, shapes: HeldShapes, shape: String) -> ShaderMaterial:
	var kind: String = from.kind
	var long := length_of(from)
	@warning_ignore("integer_division")
	var style := int(from.style) / SHOES.size() if kind == "boot" else int(from.style)
	var line := HeldShapes.USUAL_LINE * clampf(long / USUAL_LENGTH, THINNEST, 1.0) / long
	var made := HeldShapes.paint(shapes.colors_of(shape, style), line, preload("res://game/doing/catch.gdshader"))
	made.set_shader_parameter(&"skin", SKINS.find(kind))
	if kind == "blahaj": made.set_shader_parameter(&"picture", shapes.picture)
	if kind == "goldfish": made.set_shader_parameter(&"gleams", GOLD)
	return made


# How far it swings to the side, in metres, for its laces
func swing(swung: Vector3) -> void:
	if paint and caught.kind == "boot": paint.set_shader_parameter(&"laces_swing", swung * LACES_LAG)
