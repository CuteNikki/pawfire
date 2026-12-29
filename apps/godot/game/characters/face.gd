class_name Face
extends RefCounted
## Puts eyes, brows, a mouth and all else on a head, by telling its paint which cells of the picture with all of them go where.

const ARCS: Dictionary[StringName, float] = {&"closed": -9.0, &"cozy": -8.0, &"happy": -10.5}
const LIFTS: Dictionary[StringName, float] = {
	&"wide": 1.6, &"stars": 1.6, &"up": 2.0, &"squeezed": -3.0, &"closed": -2.0, &"cozy": -1.5, &"sleepy": -1.0, &"scared": -1.0,
}
## How high brows are, and how far they turn down on the outside, in radians.
const BROWS_UP := 7.4
const WORRIES: Dictionary[StringName, float] = {&"teary": 0.28, &"scared": 0.3}
const SIZES: Dictionary[StringName, float] = {&"wide": 1.13, &"stars": 1.13, &"scared": 1.1, &"teary": 1.1}
## How big eyes are for the lashes all around them, and while they're closed.
const GROWN: Dictionary[String, float] = {"button": 0.76, "tiny": 0.5, "shiny": 1.13, "cartoon": 1.1}
const GROWN_CLOSED: Dictionary[String, float] = {"tiny": 0.7}
## What an eye looks like in a moment that isn't for its usual shape: half closed, wide awake, or shining with joy.
const WHILE_SLEEPY: Array[String] = ["button", "slit", "cartoon", "tiny", "heart", "star", "swirl"]
const WHILE_WIDE: Dictionary[String, String] = {"dreamy": "round", "tired": "round"}
const WHILE_GLAD: Dictionary[String, String] = {"almond": "stars", "button": "button", "tiny": "tiny", "heart": "heart", "star": "star", "cartoon": "star"}
## How much higher brows are above some eyes.
const BROW_LIFTS: Dictionary[String, float] = {"cartoon": 1.4, "shiny": 1.6, "tiny": -3.0, "tilted": -0.8, "tired": -1.4, "fierce": 0.6}
## How far eyes move to look somewhere, in degrees.
const GLANCES: Dictionary[StringName, Vector2] = {&"left": Vector2(3.4, 0), &"right": Vector2(-3.4, 0), &"up": Vector2(0, 3.4)}
## How big noses are.
const NOSES: Dictionary[String, Vector2] = {
	"cat": Vector2(1, 1), "fox": Vector2(1.35, 1.25), "bunny": Vector2(0.9, 0.9), "bear": Vector2(1.6, 1.4), "redPanda": Vector2(1.35, 1.25),
	"raccoon": Vector2(1.4, 1.3), "monkey": Vector2(1.1, 0.8), "dog": Vector2(1.6, 1.45), "mouse": Vector2(0.95, 0.95),
	"otter": Vector2(1.75, 1.25), "deer": Vector2(1.45, 1.25), "sheep": Vector2(1.1, 0.95),
}
## The ones whose cheeks have the color of the coat.
const DARK_CHEEKS: Array[String] = ["bunny", "bear", "dog", "mouse", "deer", "axolotl"]
const LIGHT_BROWS: Array[String] = ["redPanda", "raccoon"]
## Those in one curve, which goes along further down than the line from the nose.
const LOW_MOUTHS: Array[String] = ["smile", "underbite"]
const SHOWS_TONGUE: Array[String] = ["tongue", "blep"]
const NOWHERE := Vector4(FaceCells.NONE, 0, 0, 0)
## The outer corner of every eye, from its middle, where lashes begin.
const CORNERS: Dictionary[String, Vector2] = {
	"round": Vector2(7.05, 5.82), "button": Vector2(5.22, 4.31), "almond": Vector2(10, 3.8), "stars": Vector2(10, 3.8), "dreamy": Vector2(9, 3),
	"shiny": Vector2(8, 6.6), "tilted": Vector2(11, 5.8), "droopy": Vector2(9, -1.5), "tired": Vector2(9, 1.5), "fierce": Vector2(9, 9), "cartoon": Vector2(7.8, 6.6),
	"tiny": Vector2(3, 2.6),
}
const SLEEPY_CORNER := Vector2(9, -3)
## The lashes that go around an eye, and how far down on the outside and how high the lid is that they are on.
const ALL_AROUND: Array[String] = ["full", "lower", "doll"]
const LIDS: Dictionary[String, Vector2] = {
	"almond": Vector2(0, 2.2), "stars": Vector2(0, 2.2), "dreamy": Vector2(0, 0), "tilted": Vector2(-0.42, -0.4),
	"droopy": Vector2(0.4, 0.2), "tired": Vector2(0.03, -2.8), "fierce": Vector2(-0.56, -1.7),
}
const SLEEPY_LID := Vector2(0.18, -3.4)
## How much higher than others the bottom of an eye is.
const BOTTOMS: Dictionary[String, float] = {"almond": 2.2, "stars": 2.2, "tilted": 2.6}

static var _furs: Texture2DArray
static var _ears: Texture2DArray

var _paint: ShaderMaterial
var _look: Dictionary
var _eyes := &""
var _mouth := &""


func _init(paint: ShaderMaterial) -> void:
	_paint = paint
	if not _furs:
		_furs = _layers(preload("res://made/characters/furs.res"), FaceCells.FURS.size(), true)
		_ears = _layers(preload("res://made/characters/ears.res"), Looks.SPECIES.size(), false)
	paint.set_shader_parameter(&"faces", preload("res://made/characters/faces.res"))
	paint.set_shader_parameter(&"furs", _furs)
	paint.set_shader_parameter(&"ears", _ears)


# So many pictures below each other, as one with layers
static func _layers(all: Image, count: int, smaller: bool) -> Texture2DArray:
	var layers: Array[Image] = []
	var size := Vector2i(all.get_width(), all.get_height() / count)
	for i in count:
		var layer := all.get_region(Rect2i(Vector2i(0, i * size.y), size))
		if smaller: layer.generate_mipmaps()
		layers.append(layer)
	var made := Texture2DArray.new()
	made.create_from_images(layers)
	return made


## Whose face it is. `colors` are those of `Paints.of_coat`.
func become(look: Dictionary, colors: Dictionary[String, Color]) -> void:
	_look = look
	_eyes = &""
	_mouth = &""
	var species: String = look.species
	var pointed: bool = look.pattern == "points" and species not in Paints.OWN_FACES
	var mark := Looks.color_of(Looks.COAT_COLORS, look.mark)
	var around_mouth := colors.eyes if pointed else (colors.coat if species == "axolotl" else colors.light)
	# The dark part of a pointed face ends where most whiskers begin
	var on_cheeks := (mark if look.whiskers == "dots" else colors.coat) if pointed else (colors.coat if species in DARK_CHEEKS else colors.light)
	# Above the dark parts around eyes, where some are light
	var on_brows := colors.light if species in LIGHT_BROWS else (colors.coat if look.pattern == "mask" and species not in Paints.OWN_FACES else colors.eyes)
	var iris := func(name: String) -> Color: return Looks.color_of(Looks.EYE_COLORS, name)
	for part: Array in [
		[&"iris_left", iris.call(look.otherEye)], [&"iris_right", iris.call(look.eyes)], [&"eye_line", Paints.line_on(colors.eyes)],
		[&"brow_line", Paints.line_on(on_brows)], [&"mouth_line", Paints.line_on(around_mouth)], [&"nose_color", Looks.color_of(Looks.NOSE_COLORS, look.nose)], [&"blush", Looks.color_of(Looks.BLUSH_COLORS, look.blush)],
		[&"whisker_line", Paints.line_on(around_mouth if look.whiskers in FaceCells.BELOW_NOSE else on_cheeks)], [&"whisker_edge", colors.light],
	]: _paint.set_shader_parameter(part[0], _screen(part[1]))
	_paint.set_shader_parameter(&"face_light", Paints.linear(colors.light))
	_paint.set_shader_parameter(&"face_dark", Paints.linear(colors.eyes))
	_paint.set_shader_parameter(&"pattern_color", Paints.linear(mark))
	_paint.set_shader_parameter(&"fur_layers", FaceCells.fur_of(look))
	_paint.set_shader_parameter(&"ear_layer", Looks.SPECIES.find(species))
	_paint.set_shader_parameter(&"pattern_under", look.pattern in ["points", "patches"])
	_paint.set_shader_parameter(&"pattern_fades", look.pattern == "points")
	_paint.set_shader_parameter(&"cheek_cell", FaceCells.cheek(look.cheeks))
	_paint.set_shader_parameter(&"whisker_cell", FaceCells.whiskers(look.whiskers))
	_paint.set_shader_parameter(&"whiskers_at", FaceCells.whiskers_at(look.whiskers))


static func _screen(color: Color) -> Vector3: return Vector3(color.r, color.g, color.b)


func wear(eyes: StringName, mouth: StringName) -> void:
	# Whoever shows a tongue anyway has to look different with it out
	if mouth == &"blep" and eyes == &"open" and _look.mouth in SHOWS_TONGUE: eyes = &"happy"
	if eyes != _eyes:
		_eyes = eyes
		_place_eye(eyes, true)
		_place_eye(eyes, false)
		_place_brows(eyes)
		_paint.set_shader_parameter(&"lash_size", _lashes_grow(eyes))
		_paint.set_shader_parameter(&"has_tears", eyes == &"teary")
	if mouth == _mouth: return
	_mouth = mouth
	_paint.set_shader_parameter(&"mouth_cell", FaceCells.mouth(mouth, _look.mouth, _look.species))
	var nose: Vector2 = NOSES.get(_look.species, Vector2.ONE)
	var has_nose: bool = _look.species in NOSES
	var kind := FaceCells.NOSE if has_nose else FaceCells.NONE
	_paint.set_shader_parameter(&"nose_line", has_nose and _look.mouth not in LOW_MOUTHS)
	_paint.set_shader_parameter(&"nose", Vector3(kind, nose.x, nose.y))


func _place_eye(eyes: StringName, is_left: bool) -> void:
	var shape: String = _look.eyeShape
	var size: float = SIZES.get(eyes, 1.0)
	var glance: Vector2 = GLANCES.get(eyes, Vector2.ZERO)
	var kind := shape
	if eyes == &"winkLeft" or eyes == &"wink": eyes = &"open" if is_left == (eyes == &"wink") else &"happy"
	if eyes in ARCS or eyes == &"squeezed":
		kind = eyes
		size = GROWN_CLOSED.get(shape, 1.0)
	elif eyes == &"sleepy": kind = "sleepy" + (shape if shape in WHILE_SLEEPY else "round").capitalize()
	elif eyes == &"stars": kind = WHILE_GLAD.get(shape, "sparkly")
	elif size > 1.0: kind = WHILE_WIDE.get(shape, shape)
	_paint.set_shader_parameter(&"left_eye" if is_left else &"right_eye", Vector4(FaceCells.eye(kind, is_left), size, glance.x, glance.y))
	var lash := _lash_on(kind, eyes, size)
	lash += Vector4(0, 0, glance.x * (1.0 if is_left else -1.0), glance.y)
	_paint.set_shader_parameter(&"left_lash" if is_left else &"right_lash", lash)


## Which lashes an eye like that has and where, as if it were the left one.
func _lash_on(kind: String, eyes: StringName, size: float) -> Vector4:
	var lashes: String = _look.lashes
	var around := lashes in ALL_AROUND
	var state := "open"
	var at := FaceCells.EYE_AT
	var down := 0.0
	if lashes == "none" or eyes == &"squeezed": return NOWHERE
	if eyes in ARCS:
		# Whoever laughs has them where the arc ends
		var laughs := eyes == &"happy"
		if lashes == "lower" and laughs: return NOWHERE
		state = "closed"
		if around and laughs: lashes = "long"
		if laughs or not around: at += Vector2(7.2, ARCS[eyes] - at.y) * size
	elif not around: at += (SLEEPY_CORNER if eyes == &"sleepy" else CORNERS.get(kind, CORNERS.round)) * size
	else:
		var lid: Vector2 = SLEEPY_LID if eyes == &"sleepy" else LIDS.get(kind, Vector2.ZERO)
		if lashes == "lower": lid = Vector2(0, BOTTOMS.get(kind, 0.0))
		elif eyes == &"sleepy" or kind in LIDS:
			state = "lid"
			down = lid.x
			if eyes == &"sleepy": lashes = "full"
		at += (FaceCells.lash_at(lashes, state) + Vector2(0, lid.y)) * _lashes_grow(eyes)
	return Vector4(FaceCells.lash(lashes, state), down, at.x, at.y)


## How big they are, which is smaller around small eyes.
func _lashes_grow(eyes: StringName) -> float:
	if eyes in ARCS: return GROWN_CLOSED.get(_look.eyeShape, 1.0)
	if eyes == &"sleepy": return 1.0
	return SIZES.get(eyes, 1.0) * (GROWN if _look.lashes in ALL_AROUND else GROWN_CLOSED).get(_look.eyeShape, 1.0)


## They go up and down with the eyes, and up in the middle for whoever is sad or scared.
func _place_brows(eyes: StringName) -> void:
	var kind: String = _look.brows
	var scared := eyes == &"scared"
	var up: float = BROWS_UP + LIFTS.get(eyes, 0.0) + BROW_LIFTS.get(_look.eyeShape, 0.0)
	var worry: float = WORRIES.get(eyes, 0.0)
	# Everyone has some while they're scared
	if kind == "none" and scared: kind = "lines"
	# Still cross, but less so
	if kind == "cross": worry *= 0.6
	for is_left: bool in [true, false]:
		var brow := Vector3(FaceCells.NONE, 0, 0)
		if kind == "raised": brow = Vector3(FaceCells.brow("lines"), up + (3.6 if is_left else -1.2), worry - (0.16 if is_left else 0.0))
		elif kind != "none": brow = Vector3(FaceCells.brow(kind), up, worry)
		_paint.set_shader_parameter(&"left_brow" if is_left else &"right_brow", brow)
