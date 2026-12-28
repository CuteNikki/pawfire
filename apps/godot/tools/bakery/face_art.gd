extends RefCounted
## Draws all eyes, mouths, cheeks and markings of all animals once, for `tools/bakery/faces.gd`: 0, 0 is the middle of the
## head's front, one unit is a degree, and y points up. `left` and `right` are always those of the animal.
##
## They're drawn in codes that the shader turns into the colors of whoever has them: red, green, blue and black.

const Sketch := preload("res://tools/bakery/sketch.gd")

const IRIS := Color(1, 0, 0)
const WHITE := Color(0, 1, 0)
const LINE := Color(0, 0, 1)
const INK := Color(0, 0, 0)
const MOUTH := Color(1, 0, 0)
const TONGUE := Color(0, 1, 0)
const TOOTH := Color(0, 0, 0)
const NOSE := Color(0, 0, 0)
const BLUSH := Color(1, 0, 0)
const FRECKLE := Color(0, 1, 0)
## For fur: what has the color of the pattern, or is light on a face, and what's dark there or the inner flame.
const MARK := Color(1, 0, 0)
const DARK := Color(0, 1, 0)

const EYE := Vector2(30, -8)
const EYE_WIDTH := 8.2
const EYE_HEIGHT := 10.4
## Whiskers on one side of the face, 1 being its left, by where they start, bend and end. The middle of the cheek is at 0, 0.
const WHISKER_LINES: Dictionary[String, Array] = {
	"none": [],
	"short": [[-1.0, 2.5, 6.0, 4.1, 13.0, 5.8], [-1.0, -2.5, 6.0, -4.1, 13.0, -5.8]],
	"long": [[0.0, 4.0, 14.0, 9.0, 27.0, 9.5], [1.0, 0.0, 15.0, 1.5, 29.0, -0.5], [0.0, -4.0, 13.0, -7.0, 26.0, -11.0]],
	"curly": [[0.0, 3.0, 18.0, 4.0, 18.0, 12.0], [0.0, -3.0, 18.0, -5.0, 21.0, 2.0]],
	"droopy": [[0.0, 3.0, 14.0, 6.0, 19.0, -5.0], [-1.0, -2.0, 10.0, -2.0, 14.0, -13.0]],
	"dots": [],
}
const SIDES: Array[float] = [-1.0, 1.0]


## A shine with four points.
static func _sparkle(art: Sketch, x: float, y: float, size: float) -> void:
	art.begin()
	art.move_to(x, y + size)
	for way: Vector2 in [Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0, 1)]: art.quad(x, y, x + way.x * size, y + way.y * size)
	art.fill(WHITE)


## A round eye with its shine, as most shapes have it.
static func _round_eye(art: Sketch, look: Dictionary, x: float, size: float, sparkling: bool) -> void:
	var width := EYE_WIDTH * size
	var height := EYE_HEIGHT * size
	if look.eyeShape == "button":
		art.oval(x, EYE.y, width * 0.74, height * 0.72, IRIS.darkened(0.6))
		art.oval(x - width * 0.2, EYE.y + height * 0.28, width * 0.28, height * 0.22, WHITE, 0.3)
		return
	art.oval(x, EYE.y, width, height, INK)
	# The color glows up from below, as it does where light falls through an eye
	var slit: bool = look.eyeShape == "slit"
	var glow := art.along(0.0, EYE.y - height, 0.0, EYE.y + height * 0.35, {
		0.0: IRIS.lerp(WHITE, 0.25), 0.45: IRIS, 1.0: IRIS.darkened(0.25) if slit else INK,
	})
	if slit:
		# All color, with a narrow pupil
		art.oval(x, EYE.y - 0.3, width - 1.4, height - 1.6, glow)
		art.oval(x, EYE.y, width * 0.24, height * 0.72, INK)
	else: art.oval(x, EYE.y - 0.8, width - 1.5, height - 2.0, glow)
	# A big shine, a small one across from it and a tiny one, the same way round in both eyes
	if sparkling:
		_sparkle(art, x - width * 0.12, EYE.y + height * 0.22, width * 0.78)
		_sparkle(art, x + width * 0.42, EYE.y - height * 0.46, width * 0.36)
		return
	# Below the lid, for those with one
	var top := 0.2 if look.eyeShape in ["almond", "dreamy"] else 0.42
	art.oval(x - width * 0.28, EYE.y + height * top, width * 0.42, height * 0.36, WHITE, 0.3)
	art.oval(x + width * 0.38, EYE.y - height * 0.42, width * 0.2, height * 0.17, WHITE)
	art.oval(x + width * 0.42, EYE.y + height * 0.2, width * 0.1, height * 0.08, WHITE)


## An eye that is cut off by its lid, which goes from the inside over the middle to the outside.
static func _under_lid(art: Sketch, look: Dictionary, x: float, size: float, sparkling: bool, lid: Vector3) -> void:
	var side := signf(x)
	var inner := x - side * (EYE_WIDTH + 0.4) * size
	var outer := x + side * (EYE_WIDTH + 0.8) * size
	art.save()
	art.begin()
	art.move_to(inner, EYE.y + lid.x)
	art.quad(x, EYE.y + lid.y, outer, EYE.y + lid.z)
	art.line_to(outer, EYE.y - 14.0)
	art.line_to(inner, EYE.y - 14.0)
	art.close()
	art.clip()
	_round_eye(art, look, x, size, sparkling)
	art.restore()
	art.begin()
	art.move_to(inner, EYE.y + lid.x)
	art.quad(x, EYE.y + lid.y, outer, EYE.y + lid.z)
	art.stroke(LINE, 2.7)


static func _open_eye(art: Sketch, look: Dictionary, x: float, size: float, sparkles := false) -> void:
	var sparkling: bool = sparkles or look.eyeShape == "sparkly"
	var side := signf(x)
	# Wide awake, there's no heavy lid
	if look.eyeShape == "dreamy" and size <= 1.0:
		_under_lid(art, look, x, size, sparkling, Vector3(4.0, 10.0, 3.0))
		return
	if look.eyeShape != "almond":
		_round_eye(art, look, x, size, sparkling)
		return
	# Pointed at both ends, and up on the outside
	var inner := x - side * 9.4 * size
	var outer := x + side * 10.0 * size
	var low := EYE.y - 3.2 * size
	var high := EYE.y + 3.8 * size
	art.save()
	art.begin()
	art.move_to(inner, low)
	art.curve(x - side * 5.0 * size, EYE.y + 10.5 * size, x + side * 5.0 * size, EYE.y + 12.5 * size, outer, high)
	art.curve(x + side * 7.5 * size, EYE.y - 9.5 * size, x - side * 4.0 * size, EYE.y - 12.5 * size, inner, low)
	art.close()
	art.fill(INK)
	art.clip()
	_round_eye(art, look, x, size * 1.02, sparkling)
	art.restore()
	art.begin()
	art.move_to(inner, low)
	art.curve(x - side * 5.0 * size, EYE.y + 10.5 * size, x + side * 5.0 * size, EYE.y + 12.5 * size, outer, high)
	art.stroke(LINE, 2.7)


static func _arc(art: Sketch, x: float, y: float, height: float, up: bool) -> void:
	art.begin()
	art.half(x, y, 7.6, height, up)
	art.stroke(LINE, 2.7)


## A little tooth in a smile, on its left if `side` is 1.
static func _fang(art: Sketch, size: float, side: float, is_big := false) -> void:
	art.begin()
	art.move_to(side * (2.1 if is_big else 2.6) * size, -20.4)
	art.line_to(side * 4.4 * size, -25.4 if is_big else -24.6)
	art.line_to(side * (7.0 if is_big else 6.6) * size, -20.0)
	art.close()
	art.fill(TOOTH)
	art.stroke(LINE, 1.2)


## From cheek to cheek, all teeth, which are this high in the middle.
static func _teeth(art: Sketch, size: float, height: float) -> void:
	var wide := 9.6 * size
	art.save()
	art.begin()
	art.move_to(-wide, -17.0)
	art.quad(0.0, -20.6, wide, -17.0)
	art.quad(wide * 0.62, -18.8 - height * 1.28, 0.0, -18.8 - height)
	art.quad(-wide * 0.62, -18.8 - height * 1.28, -wide, -17.0)
	art.close()
	art.fill(TOOTH)
	art.clip()
	art.begin()
	for x: float in [-0.56, -0.19, 0.19, 0.56]:
		art.move_to(x * wide, -16.0)
		art.line_to(x * wide, -30.0)
	art.stroke(LINE, 0.8)
	art.restore()
	art.begin()
	art.move_to(-wide, -17.0)
	art.quad(0.0, -20.6, wide, -17.0)
	art.quad(wide * 0.62, -18.8 - height * 1.28, 0.0, -18.8 - height)
	art.quad(-wide * 0.62, -18.8 - height * 1.28, -wide, -17.0)
	art.close()
	art.stroke(LINE, 1.8)


## A line that goes up and down, from one side of a mouth to the other.
static func _wave(art: Sketch, size: float) -> void:
	art.move_to(-8.5 * size, -20.0)
	for i in 5: art.quad((-6.8 + i * 3.4) * size, -20.0 + (-3.2 if i % 2 else 3.2), (-5.1 + i * 3.4) * size, -20.0)


## The cat's smile, `size` times as wide as usual.
static func _lips(art: Sketch, look: Dictionary, size: float) -> void:
	if look.mouth == "fang" and look.species in ["bunny", "mouse"]:
		# Two front teeth, side by side
		for side in SIDES:
			var x := 0.0 if side == 1.0 else -2.7 * size
			var to := x + 2.7 * size
			art.begin()
			art.move_to(x + 0.9, -24.6)
			art.line_to(to - 0.9, -24.6)
			art.quad(to, -24.6, to, -23.7)
			art.line_to(to, -19.9)
			art.quad(to, -19.0, to - 0.9, -19.0)
			art.line_to(x + 0.9, -19.0)
			art.quad(x, -19.0, x, -19.9)
			art.line_to(x, -23.7)
			art.quad(x, -24.6, x + 0.9, -24.6)
			art.close()
			art.fill(TOOTH)
			art.stroke(LINE, 1.2)
	elif look.mouth == "fang": _fang(art, size, 1.0)
	elif look.mouth == "fangs": for side in SIDES: _fang(art, size, side, true)
	elif look.mouth == "underbite":
		# Up from behind its lower lip
		for side in SIDES:
			art.begin()
			art.move_to(side * 2.5 * size, -20.6)
			art.line_to(side * 4.5 * size, -16.9)
			art.line_to(side * 6.3 * size, -19.4)
			art.close()
			art.fill(TOOTH)
			art.stroke(LINE, 1.2)
	elif look.mouth == "grin":
		_teeth(art, size, 6.4)
		return
	art.begin()
	match look.mouth:
		"smile":
			art.move_to(-7.4 * size, -18.8)
			art.quad(0.0, -25.4, 7.4 * size, -18.8)
		"underbite":
			art.move_to(-8.6 * size, -18.0)
			art.quad(0.0, -23.4, 8.6 * size, -18.0)
		"wobbly": _wave(art, size)
		"pout":
			art.move_to(-4.6 * size, -21.4)
			art.quad(0.0, -15.6, 4.6 * size, -21.4)
			# A lip that sticks out
			art.move_to(-1.9 * size, -24.0)
			art.quad(0.0, -25.4, 1.9 * size, -24.0)
		"smirk":
			# Up on one side
			art.move_to(-5.4 * size, -19.6)
			art.quad(-3.4 * size, -22.2, 0.0, -18.6)
			art.quad(6.0 * size, -23.4, 10.4 * size, -15.4)
		_:
			art.move_to(-8.4 * size, -17.6)
			art.quad(-4.8 * size, -23.0, 0.0, -18.4)
			art.quad(4.8 * size, -23.0, 8.4 * size, -17.6)
	art.stroke(LINE, 2.0)


## A tongue that sticks out, `size` times as far as usual, or out of the corner of a mouth.
static func _tongue(art: Sketch, size: float, aside := false) -> void:
	art.save()
	if aside:
		art.translate(3.6, -0.4)
		art.translate(2.6, -19.0)
		art.turn(0.32)
		art.translate(-2.6, 19.0)
	art.begin()
	art.move_to(2.6 - 3.0 * size, -19.0)
	art.line_to(2.6 + 3.0 * size, -20.4)
	art.curve(2.6 + 3.4 * size, -20.4 - 8.1 * size, 2.6 - 2.6 * size, -20.4 - 8.1 * size, 2.6 - 3.0 * size, -19.0)
	art.fill(TONGUE)
	art.stroke(LINE, 1.5)
	art.restore()


## Colors an open mouth, which is the path there is, with a tongue lying in the bottom of it.
static func _fill_mouth(art: Sketch, bottom: float, width: float, height: float) -> void:
	art.fill(MOUTH)
	art.save()
	art.clip()
	art.oval(0.0, bottom, width, height, TONGUE)
	art.restore()
	art.stroke(LINE, 1.6)


## The smile, with a mouth open under the middle of it, as deep as given.
static func _opened(art: Sketch, look: Dictionary, size: float, depth: float) -> void:
	if look.mouth == "grin":
		# The teeth stay together, only that there's more of them to see
		_teeth(art, 0.9 + (size - 0.9) * 0.6, 4.6 + depth * 0.55)
		return
	art.begin()
	if look.mouth == "wobbly":
		_wave(art, size * 0.8)
		art.curve(6.2 * size, -20.5 - depth * 1.33, -6.2 * size, -20.5 - depth * 1.33, -6.8 * size, -20.0)
		_fill_mouth(art, -20.5 - depth, 4.2 * size, depth * 0.5)
		return
	if look.mouth in ["smile", "underbite"]:
		# The same curve all the way across, open below
		var wide := 5.4 * size
		art.move_to(-wide, -19.4)
		art.quad(0.0, -21.0, wide, -19.4)
		art.curve(wide * 0.9, -19.4 - depth * 1.4, -wide * 0.9, -19.4 - depth * 1.4, -wide, -19.4)
		_fill_mouth(art, -19.4 - depth, wide * 0.8, depth * 0.5)
		if look.mouth == "smile": return
		# Two teeth stand on its lower lip
		for side in SIDES:
			var at := side * wide * 0.52
			var low := -19.1 - depth * 0.97
			art.begin()
			art.move_to(at - 1.9 * size, low)
			art.line_to(at, low + 2.2 + depth * 0.22)
			art.line_to(at + 1.9 * size, low)
			art.close()
			art.fill(TOOTH)
			art.stroke(LINE, 1.2)
		return
	var side := 4.5 * size
	art.move_to(-side, -20.5)
	art.quad(-2.4 * size, -20.7, 0.0, -18.4)
	art.quad(2.4 * size, -20.7, side, -20.5)
	art.curve(side, -20.5 - depth * 1.33, -side, -20.5 - depth * 1.33, -side, -20.5)
	_fill_mouth(art, -20.5 - depth, side * 0.8, depth * 0.5)
	_lips(art, look, size)


## `teeth` is whose there are to see in there.
static func _round_mouth(art: Sketch, width: float, height: float, teeth := "") -> void:
	art.begin()
	art.ellipse(0.0, -18.4 - height, width, height)
	_fill_mouth(art, -18.4 - height * 2.0, width * 0.8, height * 0.7)
	if not teeth: return
	art.save()
	art.begin()
	art.ellipse(0.0, -18.4 - height, width, height)
	art.clip()
	art.begin()
	match teeth:
		"fang", "fangs":
			for side in SIDES:
				if teeth == "fang" and side < 0.0: continue
				art.move_to(side * 0.35, -18.0)
				art.line_to(side * 2.3, -23.4)
				art.line_to(side * 4.6, -18.0)
		"underbite":
			for side in SIDES:
				art.move_to(side * 0.35, -29.6)
				art.line_to(side * 2.3, -25.0)
				art.line_to(side * 4.6, -29.6)
		"teeth":
			art.move_to(-2.1, -17.0)
			art.line_to(-2.1, -21.6)
			art.line_to(2.1, -21.6)
			art.line_to(2.1, -17.0)
		"grin":
			art.move_to(-5.0, -17.0)
			art.line_to(-5.0, -21.0)
			art.quad(0.0, -22.0, 5.0, -21.0)
			art.line_to(5.0, -17.0)
	art.fill(TOOTH)
	art.stroke(LINE, 1.0)
	art.restore()
	art.begin()
	art.ellipse(0.0, -18.4 - height, width, height)
	art.stroke(LINE, 1.6)


static func _stripe(art: Sketch, color: Color, x: float, y: float, width: float, length: float, angle: float) -> void:
	var end := length / 2.0
	art.save()
	art.translate(x, y)
	art.turn(angle)
	art.begin()
	art.move_to(-width, end)
	art.curve(-width, 0.0, -width * 0.7, -end, 0.0, -end)
	art.curve(width * 0.7, -end, width, 0.0, width, end)
	art.curve(width, end + width, -width, end + width, -width, end)
	art.fill(color)
	art.restore()


static func _flame(art: Sketch, size: float, y: float, color: Color) -> void:
	art.save()
	art.translate(0.0, y)
	art.scale(size, size)
	art.begin()
	art.move_to(2.0, 21.0)
	art.curve(4.0, 9.0, 15.0, 5.0, 13.0, -8.0)
	art.curve(11.0, -20.0, -11.0, -20.0, -13.0, -8.0)
	art.curve(-14.0, 0.0, -7.0, 2.0, -7.0, 9.0)
	art.curve(-3.0, 8.0, 1.0, 13.0, 2.0, 21.0)
	art.fill(color)
	art.restore()


static func _whiskers(art: Sketch, whiskers: String, side: float, color: Color) -> void:
	var x := side * 49.0
	var y := -23.0
	if whiskers == "dots":
		# Where they would grow, beside the mouth
		for spot: Vector2 in [Vector2(-24, 0), Vector2(-20, -3.6), Vector2(-19, 2.4)]: art.oval(x + side * spot.x, y + spot.y, 1.0, 1.0, color)
		return
	if whiskers == "none": return
	art.begin()
	for one: Array in WHISKER_LINES[whiskers]:
		art.move_to(x + side * one[0], y + one[1])
		art.quad(x + side * one[2], y + one[3], x + side * one[4], y + one[5])
	art.stroke(color, 1.7)


## Draws the light part of a face, and whatever markings an animal has there.
static func _face(art: Sketch, species: String, is_free: bool) -> void:
	var color := MARK
	match species:
		"redPanda":
			for side in SIDES:
				# A brow, and a cheek that goes on around the side
				art.oval(side * 25.0, 13.0, 10.0, 6.5, color, side * -0.3)
				art.oval(side * 63.0, -21.0, 27.0, 21.0, color, side * 0.25)
			art.oval(0.0, -25.0, 20.0, 15.0, color)
		"raccoon":
			for side in SIDES:
				# Light above and below the mask, which hangs down on the outside
				art.oval(side * 35.0, 4.0, 32.0, 13.0, color, side * -0.12)
				art.oval(side * 52.0, -33.0, 36.0, 18.0, color, side * 0.2)
			art.oval(0.0, -42.0, 55.0, 28.0, color)
			for side in SIDES: art.oval(side * 33.0, -8.5, 23.0, 13.0, DARK, side * -0.28)
			# Up from the nose between them
			art.begin()
			art.move_to(-4.0, -13.0)
			art.quad(-8.0, 8.0 if is_free else 2.0, 0.0, 34.0 if is_free else 15.0)
			art.quad(8.0, 8.0 if is_free else 2.0, 4.0, -13.0)
			art.fill(DARK)
		"dog":
			# A blaze from its nose up
			art.oval(0.0, -25.0, 24.0, 16.0, color)
			art.begin()
			art.move_to(-13.0, -18.0)
			if is_free:
				art.curve(-7.0, -4.0, -7.0, 10.0, -5.0, 30.0)
				art.quad(0.0, 40.0, 5.0, 30.0)
				art.curve(7.0, 10.0, 7.0, -4.0, 13.0, -18.0)
			else:
				art.quad(-4.0, -4.0, 0.0, 12.0)
				art.quad(4.0, -4.0, 13.0, -18.0)
			art.fill(color)
		"mouse": art.oval(0.0, -27.0, 24.0, 14.0, color)
		"otter":
			# All of the lower half, up to below its eyes
			art.oval(0.0, -48.0, 82.0, 32.0, color)
			art.oval(0.0, -24.0, 32.0, 15.0, color)
		"deer":
			art.oval(0.0, -27.0, 22.0, 14.0, color)
			# Three dots on its forehead, next to nothing else
			if is_free:
				art.oval(0.0, 30.0, 3.4, 4.0, color)
				for side in SIDES: art.oval(side * 11.0, 24.0, 2.8, 3.3, color)
			for side in SIDES: art.oval(side * 27.0, 9.0, 7.0, 3.6, color, side * -0.25)
		"sheep": art.oval(0.0, -20.0, 62.0, 40.0, color)
		"monkey":
			# As wide as its cheeks, with an arch over each eye
			for side in SIDES: art.oval(side * 25.0, -4.0, 28.0, 24.0, color)
			art.oval(0.0, -30.0, 58.0, 25.0, color)
		"bunny": art.oval(0.0, -24.0, 21.0, 13.0, color)
		"bear": art.oval(0.0, -20.0, 24.0, 16.0, color)
		"fox":
			# Two cheeks that reach up beside the eyes, with the coat coming down to the nose between them
			for side in SIDES:
				art.begin()
				art.move_to(0.0, -12.0)
				art.curve(side * 8.0, -9.0, side * 14.0, -17.0, side * 26.0, -19.5)
				art.curve(side * 40.0, -22.0, side * 50.0, -8.0, side * 66.0, 4.0)
				art.curve(side * 80.0, -4.0, side * 104.0, -10.0, side * 104.0, -28.0)
				art.curve(side * 102.0, -52.0, side * 84.0, -76.0, side * 60.0, -90.0)
				# A little over the middle, or there would be a line between the two
				art.line_to(side * -1.0, -90.0)
				art.line_to(side * -0.5, -12.6)
				art.fill(color)
		"cat":
			# The lower half of the face, rising to a soft point between the eyes
			art.begin()
			art.move_to(0.0, 6.0)
			art.curve(9.0, 2.0, 10.0, -10.0, 26.0, -15.0)
			art.curve(48.0, -21.0, 62.0, -26.0, 66.0, -44.0)
			art.curve(68.0, -70.0, 40.0, -90.0, 0.0, -90.0)
			art.curve(-40.0, -90.0, -68.0, -70.0, -66.0, -44.0)
			art.curve(-62.0, -26.0, -48.0, -21.0, -26.0, -15.0)
			art.curve(-10.0, -10.0, -9.0, 2.0, 0.0, 6.0)
			art.fill(color)


# One cell each

## One eye. `side` is 1 for the left one.
static func eye(art: Sketch, kind: String, side: float) -> void:
	var x := side * EYE.x
	match kind:
		"closed": _arc(art, x, EYE.y, 3.2, false)
		"cozy": _arc(art, x, EYE.y + 1.0, 5.0, false)
		"happy": _arc(art, x, EYE.y - 3.5, 8.0, true)
		"squeezed":
			art.begin()
			art.move_to(x + side * 6.0, EYE.y + 6.0)
			art.line_to(x - side * 5.5, EYE.y)
			art.line_to(x + side * 6.0, EYE.y - 6.0)
			art.stroke(LINE, 2.7)
		# Half open, under a heavy lid. It hangs down on the outside, as the other way around looks angry.
		"sleepyRound", "sleepySlit", "sleepyButton": _under_lid(art, {"eyeShape": kind.trim_prefix("sleepy").to_lower()}, x, 1.0, false, Vector3(1.0, 7.5, -3.0))
		"stars": _open_eye(art, {"eyeShape": "almond"}, x, 1.0, true)
		_: _open_eye(art, {"eyeShape": kind}, x, 1.0)


## Lashes around 0, 0, for the left eye, turned down by `angle` for closed ones, in radians.
static func lashes(art: Sketch, kind: String, angle: float) -> void:
	art.begin()
	var all := [[0.0, 0.0, 0.45, 4.6]] if kind == "short" else [[0.6, -2.6, 0.12, 4.4], [0.0, 0.0, 0.55, 5.4], [-2.2, 2.2, 1.0, 4.6]]
	for lash: Array in all:
		var y: float = lash[1] * (0.4 if angle else 1.0)
		var to_x: float = cos(lash[2] - angle) * lash[3]
		var to_y: float = sin(lash[2] - angle) * lash[3]
		art.move_to(lash[0], y)
		art.quad(lash[0] + to_x * 0.6, y + to_y * 0.3, lash[0] + to_x, y + to_y)
	art.stroke(LINE, 1.9)


## `kind` is one of the player's mouths, or `teeth` for the two front teeth of some.
static func mouth(art: Sketch, shape: String, kind: String) -> void:
	var look := {"mouth": "fang" if kind == "teeth" else kind, "species": "bunny" if kind == "teeth" else "cat"}
	var small := 0.62 if kind == "tiny" or (kind == "pout" and shape != "smile" and shape != "blep") else 1.0
	# Whoever pouts still smiles about something funny
	if kind == "pout" and shape in ["grin", "laugh", "talk"]: look.mouth = "cat"
	match shape:
		"ouch":
			# Lips pressed together, trembling
			art.begin()
			art.move_to(-7.5, -22.4)
			for i in 5:
				var x := -7.5 + i * 3.0
				art.quad(x + 1.5, -25.2 if i % 2 else -18.4, x + 3.0, -22.4 if i == 4 else -21.8)
			art.stroke(LINE, 2.0)
		"wail":
			# Wide open, with corners that hang down and a lip that trembles
			art.begin()
			art.move_to(-7.6, -26.4)
			art.curve(-6.4, -17.4, 6.4, -17.4, 7.6, -26.4)
			art.quad(5.4, -29.2, 3.6, -26.8)
			art.quad(1.8, -24.6, 0.0, -26.8)
			art.quad(-1.8, -29.2, -3.6, -26.8)
			art.quad(-5.4, -24.6, -7.6, -26.4)
			_fill_mouth(art, -28.4, 5.0, 3.4)
		"smile":
			if kind == "tongue": _tongue(art, 0.62)
			if kind == "blep": _tongue(art, 0.74, true)
			_lips(art, look, small)
		"grin": _opened(art, look, small, 6.0 * small)
		"laugh": _opened(art, look, 1.3 * small, 9.5 * small)
		"talk": _opened(art, look, 0.9 * small, 4.0 * small)
		"oh": _round_mouth(art, 2.3, 2.7)
		"yawn": _round_mouth(art, 4.4, 5.4, kind if kind in FaceCells.TOOTHY else "")
		"pout":
			art.begin()
			art.move_to(-4.2, -22.0)
			art.quad(0.0, -17.6, 4.2, -22.0)
			art.stroke(LINE, 2.0)
		"blep":
			if kind == "pout": look.mouth = "cat"
			_tongue(art, 0.8 if kind == "pout" else 1.0, kind == "blep")
			_lips(art, look, 0.75 if kind == "pout" else small)


## A cat's nose, with a line down to the lips, which a plain smile stays clear of.
static func nose(art: Sketch, has_line: bool) -> void:
	if has_line:
		art.begin()
		art.move_to(0.0, -15.0)
		art.line_to(0.0, -18.4)
		art.stroke(LINE, 2.0)
	art.begin()
	art.move_to(-3.7, -11.8)
	art.quad(0.0, -10.2, 3.7, -11.8)
	art.quad(2.4, -15.6, 0.0, -15.8)
	art.quad(-2.4, -15.6, -3.7, -11.8)
	art.fill(NOSE)


## The left cheek.
static func cheek(art: Sketch, kind: String) -> void:
	var x := 49.0
	var y := -23.0
	match kind:
		"blush", "freckles": art.oval(x, y, 9.0, 5.4, Color(BLUSH, 0.45))
		"rosy":
			# Big, and fading out all around
			art.save()
			art.translate(x, y)
			art.scale(1.0, 0.72)
			art.oval(0.0, 0.0, 15.0, 15.0, art.around(0.0, 0.0, 15.0, {0.0: Color(BLUSH, 0.62), 0.45: Color(BLUSH, 0.4), 1.0: Color(BLUSH, 0.0)}))
			art.restore()
		"hearts":
			art.begin()
			art.move_to(x, y - 5.6)
			art.curve(x - 9.5, y + 0.6, x - 5.6, y + 7.4, x, y + 2.6)
			art.curve(x + 5.6, y + 7.4, x + 9.5, y + 0.6, x, y - 5.6)
			art.fill(Color(BLUSH, 0.8))
		"lines":
			art.begin()
			for dx: float in [-5.0, 0.0, 5.0]:
				art.move_to(x + dx - 1.4, y - 3.2)
				art.line_to(x + dx + 1.4, y + 3.2)
			art.stroke(Color(BLUSH, 0.8), 1.8)
	if kind != "freckles": return
	for spot: Vector2 in [Vector2(-5, 1.5), Vector2(0, -2), Vector2(4.5, 2)]: art.oval(x + spot.x, y + spot.y, 1.15, 1.25, Color(FRECKLE, 0.75))


static func whiskers(art: Sketch, kind: String) -> void: _whiskers(art, kind, 1.0, LINE)


## What's on the fur of a head: the name of an animal, whose forehead has to stay free if it ends in 2, or of a pattern.
static func fur(art: Sketch, kind: String) -> void:
	match kind:
		"tabby":
			_stripe(art, MARK, 0.0, 43.0, 4.0, 34.0, 0.0)
			for side in SIDES:
				_stripe(art, MARK, side * 14.0, 44.0, 3.4, 25.0, side * -0.1)
				_stripe(art, MARK, side * 76.0, -4.0, 3.6, 28.0, side * -1.5)
				_stripe(art, MARK, side * 80.0, -19.0, 3.2, 24.0, side * -1.4)
				for spot: Vector3 in [Vector3(128, 34, 26), Vector3(134, 14, 21), Vector3(130, -6, 24)]: art.oval(side * spot.x, spot.y, spot.z, 4.5, MARK, side * -0.12)
		"flame":
			_flame(art, 1.0, 36.0, MARK)
			_flame(art, 0.5, 30.0, DARK)
		"patches", "patchesOwn":
			# Around an eye, or above the face of those who have one of their own
			if kind == "patches": art.oval(38.0, 14.0, 25.0, 34.0, MARK, 0.35)
			else: art.oval(46.0, 47.0, 34.0, 17.0, MARK, -0.25)
			art.oval(-120.0, 20.0, 40.0, 30.0, MARK, -0.3)
			art.oval(150.0, -25.0, 32.0, 26.0, MARK)
		# Around the eyes, hanging down on the outside
		"mask": for side in SIDES: art.oval(side * 32.0, -10.5, 13.5, 17.0, MARK, side * 0.45)
		# In the middle of where it fades out into the coat
		"points": art.oval(0.0, -14.0, 40.0, 31.0, MARK)
		"none": pass
		_: _face(art, kind.trim_suffix("2"), not kind.ends_with("2"))
