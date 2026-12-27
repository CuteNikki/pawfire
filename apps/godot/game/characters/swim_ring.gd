class_name SwimRing
extends RefCounted
## A swim ring in a color, to wear or to hang up.

## The ring's middle line and thickness, and how high around the belly it sits, in metres.
const RADIUS := 0.262
const THICKNESS := 0.078
const HEIGHT := 0.3

static var _shape: TorusMesh
static var _paints: Dictionary[Color, ShaderMaterial] = {}


static func shape() -> TorusMesh:
	if _shape: return _shape
	_shape = TorusMesh.new()
	_shape.inner_radius = RADIUS - THICKNESS
	_shape.outer_radius = RADIUS + THICKNESS
	_shape.rings = 48
	_shape.ring_segments = 16
	return _shape


static func paint(color: Color) -> ShaderMaterial:
	if color in _paints: return _paints[color]
	var made := ShaderMaterial.new()
	made.shader = preload("res://game/characters/swim_ring.gdshader")
	made.set_shader_parameter(&"color", Paints.linear(color))
	made.next_pass = Animal.line()
	_paints[color] = made
	return made
