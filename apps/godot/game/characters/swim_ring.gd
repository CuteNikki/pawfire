class_name SwimRing
extends RefCounted
## A swim ring in a color, to wear or to hang up.

## The ring's middle line and thickness, and how high around the belly it sits, in metres.
const RADIUS := 0.262
const THICKNESS := 0.078
const HEIGHT := 0.3
## Where its outside gets steeper than this, whatever lies on it goes on straight down instead, in radians: nothing slides off at once.
const STEEPEST := PI / 3.0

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


## How high above the ring's middle something has to be that's so far from the axis and so thick, to lie on it. Outside of the ring that's
## below its middle.
static func lies_at(far: float, thick: float) -> float:
	var clear := THICKNESS + thick
	var beyond := maxf(0.0, far - RADIUS)
	var steep := beyond - clear * sin(STEEPEST)
	return clear * cos(STEEPEST) - steep * tan(STEEPEST) if steep > 0.0 else sqrt(clear * clear - beyond * beyond)


## The same for what comes from above the hole in the ring.
static func passes_at(far: float, thick: float) -> float:
	var clear := THICKNESS + thick
	return lies_at(far, thick) if far > RADIUS else sqrt(maxf(0.0, clear * clear - (RADIUS - far) * (RADIUS - far)))


static func paint(color: Color) -> ShaderMaterial:
	if color in _paints: return _paints[color]
	var made := ShaderMaterial.new()
	made.shader = preload("res://game/characters/swim_ring.gdshader")
	made.set_shader_parameter(&"color", Paints.linear(color))
	made.next_pass = Figure.line()
	_paints[color] = made
	return made
