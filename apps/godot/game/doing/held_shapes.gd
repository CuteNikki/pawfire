class_name HeldShapes
extends Resource
# The shapes of what characters hold, made by tools/bakery/doing.ts and doing.gd: `HeldShapes.open("foods")`. There are
# `tools` (lantern, torch, rod, bobber, stick), `fish`, `boots`, `blahaj` and `foods`. Each has its line in the same mesh, for one
# thing to be one thing to draw, and numbers instead of colors, for all styles to share it. `paint` makes what it's drawn with.

# What corners have in CUSTOM0: the number of their color, which kind of these they are, and two more numbers. The same as in
# game/doing/held.gdshaderinc.
enum { PLAIN, INSIDE, LINE, SKIN, LACE, LACE_LINE }
const COLORS := 12
# How wide the line around things usually is, in metres, and around small ones, as a share of that
const USUAL_LINE := 0.011
const SMALL := 0.6

@export var meshes: Dictionary[String, ArrayMesh]
# Linear colors for each style of a shape
@export var palettes: Dictionary[String, Array]
# How long each food is, in metres
@export var lengths: Dictionary[String, float]
@export var picture: Texture2D

static var _open: Dictionary[String, HeldShapes] = {}


static func open(name: String) -> HeldShapes:
	if name not in _open: _open[name] = load("res://made/doing/%s.res" % name)
	return _open[name]


# A copy, for some of them to be changed
func colors_of(name: String, style := 0) -> PackedVector3Array: return palettes[name][style % palettes[name].size()].duplicate()


# `line` is how wide the line around it is, in the size that its mesh has
static func paint(colors: PackedVector3Array, line: float, shader: Shader = preload("res://game/doing/held.gdshader")) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader
	made.set_shader_parameter(&"palette", colors)
	made.set_shader_parameter(&"line", line)
	return made


static func node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = material
	return made
