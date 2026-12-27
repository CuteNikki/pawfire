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
var paint: ShaderMaterial


static func length_of(of: Dictionary) -> float: return clampf(0.16 + of.size / 115.0, LEAST, MOST)


func _init(from: Dictionary) -> void:
	caught = from
	length = length_of(from)
	var kind: String = from.kind
	var style: int = from.style
	var shape := kind
	var file := "fish"
	if kind == "boot":
		file = "boots"
		shape = SHOES[style % SHOES.size()]
		@warning_ignore("integer_division")
		style = style / SHOES.size()
	elif kind == "blahaj": file = "blahaj"
	var shapes := HeldShapes.open(file)
	mesh = shapes.meshes[shape]
	var line := HeldShapes.USUAL_LINE * clampf(length / USUAL_LENGTH, THINNEST, 1.0) / length
	paint = HeldShapes.paint(shapes.colors_of(shape, style), line, preload("res://game/doing/catch.gdshader"))
	paint.set_shader_parameter(&"skin", SKINS.find(kind))
	if kind == "blahaj": paint.set_shader_parameter(&"picture", shapes.picture)
	if kind == "goldfish": paint.set_shader_parameter(&"gleams", GOLD)
	material_override = paint


# How far it swings to the side, in metres, for its laces
func swing(swung: Vector3) -> void:
	if caught.kind == "boot": paint.set_shader_parameter(&"laces_swing", swung * LACES_LAG)
