extends RefCounted
## Draws all eyes, mouths, cheeks and markings of all animals once, for `tools/bakery/faces.gd`: 0, 0 is the middle of the
## head's front, one unit is a degree, and y points up. `left` and `right` are always those of the animal.
##
## They're drawn in codes that the shader turns into the colors of whoever has them: red, green, blue and black.

const Sketch := preload("res://tools/bakery/sketch.gd")

const IRIS := Color(1, 0, 0)
const WHITE := Color(0, 1, 0)
const LINE := Color(0, 0, 1)
const EDGE := Color(0, 1, 0)
const INK := Color(0, 0, 0)
const MOUTH := Color(1, 0, 0)
const TONGUE := Color(0, 1, 0)
const TOOTH := Color(0, 0, 0)
const MOUTH_COLORS: Dictionary[String, Color] = { mouth = MOUTH, tongue = TONGUE, tooth = TOOTH }
const NOSE := Color(0, 0, 0)
const BLUSH := Color(1, 0, 0)
const FRECKLE := Color(0, 1, 0)
## For fur: what has the color of the pattern, or is light on a face, and what's dark there or the inner flame.
const MARK := Color(1, 0, 0)
const DARK := Color(0, 1, 0)

const EYE := Vector2(30, -8)
const EYE_WIDTH := 8.2
const EYE_HEIGHT := 10.4
## Whiskers of the left cheek, by where they start, bend and end, and bend and end again. The middle of the cheek is at 0, 0.
const WHISKER_LINES: Dictionary[String, Array] = {
	"short": [[-1.0, 2.5, 6.0, 4.1, 13.0, 5.8], [-1.0, -2.5, 6.0, -4.1, 13.0, -5.8]],
	"long": [[0.0, 4.0, 14.0, 9.0, 27.0, 9.5], [1.0, 0.0, 15.0, 1.5, 29.0, -0.5], [0.0, -4.0, 13.0, -7.0, 26.0, -11.0]],
	"curly": [[0.0, 3.0, 18.0, 4.0, 18.0, 12.0], [0.0, -3.0, 18.0, -5.0, 21.0, 2.0]],
	"droopy": [[0.0, 3.0, 14.0, 6.0, 19.0, -5.0], [-1.0, -2.0, 10.0, -2.0, 14.0, -13.0]],
	"wide": [[-2.0, 2.4, 13.0, 4.2, 29.0, 4.4], [-2.0, -2.4, 13.0, -3.4, 29.0, -3.6]],
	"wavy": [[-1.0, 3.0, 5.0, 9.0, 11.0, 5.4, 17.0, 1.6, 24.0, 7.6], [-1.0, -4.0, 5.0, 2.0, 11.0, -1.6, 17.0, -5.4, 24.0, 0.6]],
	"bent": [[-1.0, 3.0, 5.0, 5.5, 11.0, 8.0, 15.0, 5.5, 19.0, 3.0], [-1.0, -2.0, 6.0, -2.0, 13.0, -2.0, 16.0, -5.5, 19.0, -9.0]],
	"single": [[-2.0, 0.0, 12.0, 1.6, 26.0, 7.0]],
	"bushy": [[-1.0, 6.0, 9.0, 12.6, 20.0, 15.0], [0.0, 3.4, 13.0, 7.8, 26.0, 8.6], [1.0, 0.4, 14.0, 2.0, 28.0, 1.0], [0.0, -2.6, 13.0, -4.4, 26.0, -7.0], [-1.0, -5.4, 9.0, -9.0, 20.0, -13.4]],
}
## Wide where it starts, and pointed at its outer end.
const THICK_BROW := "M-6.8 -2.6C-10 -1.4 -9.4 3.4 -6 4.2C0 5.6 6.4 4 9.8 -1.6C4.6 0 0 -0.6 -6.8 -2.6Z"
const SIDES: Array[float] = [-1.0, 1.0]


## A shine with four points.
static func _sparkle(art: Sketch, x: float, y: float, size: float) -> void:
	art.begin()
	art.move_to(x, y + size)
	for way: Vector2 in [Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0, 1)]: art.quad(x, y, x + way.x * size, y + way.y * size)
	art.fill(WHITE)


## In the light color of an eye, on a dark one.
static func _heart(art: Sketch, x: float, y: float, size: float) -> void:
	art.begin()
	art.move_to(x, y - size * 0.95)
	art.curve(x - size * 1.7, y + size * 0.1, x - size * 0.95, y + size * 1.3, x, y + size * 0.45)
	art.curve(x + size * 0.95, y + size * 1.3, x + size * 1.7, y + size * 0.1, x, y - size * 0.95)
	art.fill(IRIS.lerp(WHITE, 0.2))


static func _star(art: Sketch, x: float, y: float, size: float) -> void:
	art.begin()
	for i in 10:
		var to := Vector2.from_angle(PI / 2.0 + i * PI / 5.0) * size * (0.5 if i % 2 else 1.0)
		if i: art.line_to(x + to.x, y + to.y)
		else: art.move_to(x + to.x, y + to.y)
	art.close()
	art.fill(IRIS.lerp(WHITE, 0.2))
	art.stroke(IRIS.lerp(WHITE, 0.2), 1.0)


## Those with something else in them than a round pupil. Returns whether it was one of them.
static func _special_eye(art: Sketch, kind: String, x: float, width: float, height: float) -> bool:
	match kind:
		"tiny": art.oval(x, EYE.y, width * 0.42, height * 0.43, LINE)
		"cartoon":
			# Mostly white, with both of them looking a little inwards
			art.oval(x, EYE.y, width * 1.1, height * 1.1, INK)
			art.oval(x, EYE.y, width * 1.1 - 1.5, height * 1.1 - 1.5, WHITE)
			var pupil := x - signf(x) * width * 0.18
			art.oval(pupil, EYE.y - height * 0.08, width * 0.72, height * 0.72, IRIS)
			art.oval(pupil, EYE.y - height * 0.08, width * 0.5, height * 0.52, INK)
			art.oval(pupil - width * 0.24, EYE.y + height * 0.2, width * 0.24, height * 0.2, WHITE)
		"heart", "star":
			art.oval(x, EYE.y, width, height, INK)
			if kind == "heart": _heart(art, x, EYE.y - 0.4, width * 0.66)
			else: _star(art, x, EYE.y - 0.3, width * 0.76)
			art.oval(x - width * 0.42, EYE.y + height * 0.56, width * 0.2, height * 0.14, WHITE, 0.3)
		"swirl":
			art.oval(x, EYE.y, width, height, INK)
			art.oval(x, EYE.y, width - 1.5, height - 1.6, IRIS.lerp(WHITE, 0.35))
			art.begin()
			art.move_to(x, EYE.y)
			const STEPS := 40
			for i in range(1, STEPS + 1):
				var far := i / float(STEPS)
				var way := Vector2.from_angle(far * TAU * 2.2) * far * 0.84
				art.line_to(x + way.x * width, EYE.y + way.y * height)
			art.stroke(INK, 1.5)
		_: return false
	return true


## A round eye with its shine, as most shapes have it.
static func _round_eye(art: Sketch, look: Dictionary, x: float, size: float, sparkling: bool) -> void:
	var width := EYE_WIDTH * size
	var height := EYE_HEIGHT * size
	if _special_eye(art, look.eyeShape, x, width, height): return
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
	if look.eyeShape == "shiny":
		# Wet all over, with light along the bottom
		art.oval(x - width * 0.24, EYE.y + height * 0.36, width * 0.5, height * 0.42, WHITE, 0.3)
		art.oval(x + width * 0.4, EYE.y - height * 0.3, width * 0.3, height * 0.24, WHITE)
		art.oval(x + width * 0.5, EYE.y + height * 0.3, width * 0.14, height * 0.11, WHITE)
		art.oval(x - width * 0.34, EYE.y - height * 0.5, width * 0.15, height * 0.12, WHITE)
		return
	# Below the lid, for those with one
	var top: float = { "almond": 0.2, "dreamy": 0.2, "droopy": 0.24, "tired": 0.0, "fierce": 0.0 }.get(look.eyeShape, 0.42)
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
	match look.eyeShape:
		"droopy": _under_lid(art, look, x, size, sparkling, Vector3(7.5, 11.0, -1.5))
		"fierce": _under_lid(art, look, x, size, sparkling, Vector3(-1.0, 6.0, 9.0))
		"tired":
			_under_lid(art, look, x, size, sparkling, Vector3(3.0, 5.5, 1.5))
			# A shade below it
			art.begin()
			art.move_to(x - side * 5.4, EYE.y - 13.2)
			art.quad(x + side * 0.6, EYE.y - 15.8, x + side * 6.6, EYE.y - 12.4)
			art.stroke(LINE, 1.5)
		"shiny": _round_eye(art, look, x, size * 1.14, sparkling)
		"tilted":
			# Lying on its side, and up on the outside
			art.save()
			art.translate(x, EYE.y)
			art.turn(side * 0.34)
			art.oval(0.0, 0.0, 10.2, 7.6, INK)
			art.oval(0.0, -0.6, 8.8, 5.9, art.along(0.0, -7.6, 0.0, 3.4, { 0.0: IRIS.lerp(WHITE, 0.25), 0.45: IRIS, 1.0: INK }))
			art.restore()
			art.oval(x - 2.6, EYE.y + 2.2, 3.2, 3.0, WHITE, 0.3)
			art.oval(x + 3.4, EYE.y - 2.8, 1.6, 1.6, WHITE)
			art.begin()
			art.move_to(x - side * 9.8, EYE.y - 2.6)
			art.quad(x - side * 2.6, EYE.y + 9.6, x + side * 11.0, EYE.y + 5.8)
			art.stroke(LINE, 2.7)
		"almond": _almond(art, look, x, size, sparkling)
		_: _round_eye(art, look, x, size, sparkling)


## Pointed at both ends, and up on the outside.
static func _almond(art: Sketch, look: Dictionary, x: float, size: float, sparkling: bool) -> void:
	var side := signf(x)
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


## The whiskers of the left cheek.
static func whiskers(art: Sketch, kind: String) -> void:
	const X := 49.0
	const Y := -23.0
	match kind:
		# Where they would grow, beside the mouth
		"dots":
			for spot: Vector2 in [Vector2(-24, 0), Vector2(-20, -3.6), Vector2(-19, 2.4)]: art.oval(X + spot.x, Y + spot.y, 1.0, 1.0, LINE)
		# Half of one, from below the nose up into a curl
		"moustache":
			art.begin()
			art.move_to(0.6, -16.9)
			art.curve(5.0, -14.2, 9.0, -16.6, 13.0, -17.6)
			art.curve(18.0, -18.8, 21.6, -16.4, 20.6, -12.0)
			art.curve(26.4, -16.4, 23.4, -23.0, 16.4, -23.0)
			art.curve(9.6, -23.0, 6.0, -18.6, 0.6, -17.8)
		# Hanging down over the corners of the mouth
		"walrus":
			art.begin()
			art.move_to(0.4, -16.2)
			art.curve(6.0, -13.6, 16.0, -15.0, 18.6, -23.0)
			art.quad(20.2, -28.0, 18.4, -33.0)
			for tuft: Array in [[15.8, -29.6, 13.6, -32.0], [12.2, -28.0, 10.0, -29.2], [8.4, -24.0, 6.4, -24.4], [4.6, -20.4, 0.4, -18.8]]: art.quad(tuft[0], tuft[1], tuft[2], tuft[3])
	if kind in FaceCells.BELOW_NOSE:
		# With a light edge, to be seen on dark fur as well
		art.close()
		art.stroke(EDGE, 1.6)
		art.fill(LINE)
	if kind not in WHISKER_LINES: return
	art.begin()
	for one: Array in WHISKER_LINES[kind]:
		art.move_to(X + one[0], Y + one[1])
		# Two numbers for each bend and each end
		for at in range(2, one.size(), 4): art.quad(X + one[at], Y + one[at + 1], X + one[at + 2], Y + one[at + 3])
	art.stroke(LINE, 2.6 if kind == "single" else 1.7)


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
		"sleepyRound", "sleepySlit", "sleepyButton", "sleepyCartoon", "sleepyTiny", "sleepyHeart", "sleepyStar", "sleepySwirl": _under_lid(art, {"eyeShape": kind.trim_prefix("sleepy").to_lower()}, x, 1.0, false, Vector3(1.0, 7.5, -3.0))
		"stars": _open_eye(art, {"eyeShape": "almond"}, x, 1.0, true)
		_: _open_eye(art, {"eyeShape": kind}, x, 1.0)


## One of the lashes, from there on this far, this way in radians, bent up at its end.
static func _lash(art: Sketch, from: Vector2, angle: float, length: float) -> void:
	var to := Vector2.from_angle(angle) * length
	art.move_to(from.x, from.y)
	art.quad(from.x + to.x * 0.6, from.y + to.y * 0.3, from.x + to.x, from.y + to.y)


## Lashes of the left eye. Most are around its outer corner, which is at 0, 0, and those all along it are around its middle.
static func lashes(art: Sketch, kind: String, state: String) -> void:
	# They hang down when it's closed
	var closed := state == "closed"
	var down := 0.9 if closed else 0.0
	art.begin()
	match kind:
		"short": _lash(art, Vector2.ZERO, 0.45 - down, 4.6)
		"long": for lash: Array in [[0.6, -2.6, 0.12, 4.4], [0.0, 0.0, 0.55, 5.4], [-2.2, 2.2, 1.0, 4.6]]: _lash(art, Vector2(lash[0], lash[1] * (0.4 if closed else 1.0)), lash[2] - down, lash[3])
		"winged":
			# A drawn line that ends in a point
			if closed:
				art.move_to(-1.0, 1.3)
				art.quad(3.4, 1.4, 8.4, 2.6)
				art.quad(4.0, -1.8, -0.4, -1.3)
			else:
				art.move_to(-4.6, 3.4)
				art.quad(0.6, 2.2, 7.8, 5.4)
				art.quad(4.2, 0.2, 0.2, -2.6)
				art.quad(-0.6, 1.2, -4.6, 3.4)
			art.close()
			art.fill(LINE)
			return
		"curled":
			# Two big ones that curl up at the end
			for lash: Array in [[0.4, -1.6, -0.25, 7.4], [-1.4, 1.6, 0.35, 7.8]]:
				var from := Vector2(lash[0], lash[1] * (0.5 if closed else 1.0))
				var out: Vector2 = Vector2.from_angle(lash[2] - down * 0.7) * lash[3]
				var up := Vector2(-out.y, out.x) * 0.55
				art.move_to(from.x, from.y)
				art.curve(from.x + out.x * 0.5, from.y + out.y * 0.5, from.x + out.x * 1.05, from.y + out.y * 1.05, from.x + out.x * 0.86 + up.x, from.y + out.y * 0.86 + up.y)
		"full", "lower", "doll": _lashes_around(art, kind, state)
	art.stroke(LINE, 1.9)


## All along an eye: how far around, 0 being at its top or bottom and 1 at its outer end, and how long.
static func _lashes_around(art: Sketch, kind: String, state: String) -> void:
	var above: Array = { "full": [[-0.42, 3.4], [-0.12, 3.8], [0.18, 4.2], [0.47, 4.6], [0.75, 4.8]], "doll": [[0.55, 4.0], [0.76, 4.8], [0.97, 4.4]] }.get(kind, [])
	var below: Array = { "lower": [[0.08, 3.0], [0.36, 3.4], [0.62, 3.6]], "doll": [[0.42, 2.8], [0.68, 3.2]] }.get(kind, [])
	match state:
		"closed":
			for lash: Array in above + (below if kind == "lower" else []):
				var angle: float = lash[0] * PI / 2.0
				_lash(art, Vector2(sin(angle) * 7.6, -cos(angle) * 4.0), angle - PI / 2.0, lash[1] * 0.85)
			return
		"lid":
			for lash: Array in above:
				# On the edge of a lid from its inner end over the middle to the outer one
				var t: float = lash[0] * 0.5 + 0.5
				var at := Vector2(-8.6, 4.0).lerp(Vector2(0.0, 10.0), t).lerp(Vector2(0.0, 10.0).lerp(Vector2(9.0, 3.0), t), t)
				_lash(art, at, PI / 2.0 - lash[0] * 1.1, lash[1])
		_:
			for lash: Array in above:
				var angle: float = lash[0] * PI / 2.0
				_lash(art, Vector2(sin(angle) * EYE_WIDTH, cos(angle) * EYE_HEIGHT) * 0.97, PI / 2.0 - angle, lash[1])
	for lash: Array in below:
		var angle: float = lash[0] * PI / 2.0
		_lash(art, Vector2(sin(angle) * EYE_WIDTH, -cos(angle) * EYE_HEIGHT) * 0.97, angle - PI / 2.0, lash[1])


## The left brow around where the ends of a thin one are, with its outer end at the right.
static func brow(art: Sketch, kind: String) -> void:
	match kind:
		"dots":
			art.oval(-3.5, 0.0, 3.3, 2.2, LINE, -0.25)
			return
		"thick", "notched":
			# The second one only beside a gap in it
			for part: String in ["M-12 -9H12V9H-12Z"] if kind == "thick" else ["M-12 -9H-0.6L1.4 9H-12Z", "M2.4 -9H12V9H4.4Z"]:
				art.save()
				art.take(part)
				art.clip()
				art.take(THICK_BROW)
				art.fill(LINE)
				art.restore()
			return
		# Tufts that lean outwards
		"bushy":
			art.begin()
			art.move_to(-7.6, -2.4)
			for tuft: Array in [[-9.8, 0.6, -8.6, 3.4], [-6.4, 2.4, -5.0, 6.2], [-3.0, 3.6, -0.4, 6.8], [1.2, 3.6, 4.6, 5.8], [4.6, 2.4, 9.6, 1.8], [6.4, 0.2, 9.2, -2.6]]:
				art.line_to(tuft[0], tuft[1])
				art.line_to(tuft[2], tuft[3])
			art.quad(1.0, 0.4, -7.6, -2.4)
			art.close()
			art.fill(LINE)
			art.stroke(LINE, 1.1)
			return
	art.begin()
	match kind:
		"lines":
			art.move_to(-7.0, -0.6)
			art.quad(0.0, 2.6, 7.0, -1.4)
		"arched":
			art.move_to(-6.8, 0.0)
			art.quad(2.0, 9.4, 8.4, -0.6)
		"worried":
			art.move_to(-6.6, 3.4)
			art.quad(0.5, 3.0, 7.6, -3.0)
		"cross":
			art.move_to(-7.4, -3.0)
			art.quad(1.0, 0.2, 7.8, 3.8)
		"wavy":
			art.move_to(-8.0, -0.8)
			art.quad(-5.0, 4.6, -2.4, 1.0)
			art.quad(0.0, -2.4, 2.6, 1.0)
			art.quad(5.2, 4.6, 8.0, -0.4)
	art.stroke(LINE, { "arched": 1.9, "cross": 3.4 }.get(kind, 2.7))


## All mouths in all shapes, each from the inside out, as Pawfire draws them: see `tools/bakery/mouths.ts`.
static func mouth(art: Sketch, layers: Array) -> void:
	for layer: Dictionary in layers:
		art.save()
		if "within" in layer:
			art.take(layer.within)
			art.clip()
		art.take(layer.path)
		if "fill" in layer: art.fill(MOUTH_COLORS[layer.fill])
		if "line" in layer: art.stroke(LINE, layer.line)
		art.restore()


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
