class_name Signs
extends RefCounted
# Posts at the beginning of a way, with a board for each place it leads to, and an arrow on the side it points to (sign.ts)

# Its boards, in metres, and how many pixels a metre of writing has
const HEIGHT := 0.44
const THICK := 0.09
const APART := 0.5
const HIGHEST := 1.2
const PIXELS := 400.0
# Around the writing, between it and the arrow, and how wide the arrow is, in pixels
const EDGE := 32.0
const GAP := 30.0
const ARROW := 88.0
# How high the writing's part of the picture is, how much there is around the letters, and how far it's in front of the board
const HIGH := 152.0
const AROUND := 8.0
const AHEAD := 0.003
# How much of the arrow's part of the picture is used: all of the arrow, but not so much that it lies over the name's. Fires and lamps
# would shine twice where two of them are in one spot.
const ARROW_SHARE := 0.74
# How far an arrow is turned, in radians
const TURNED := { left = -PI / 2, ahead = 0.0, right = PI / 2 }

static var shelf: ThingShelf


static func names() -> ThingShelf:
	if not shelf: shelf = ThingShelf.open("signs")
	return shelf


# It stands on the origin
static func shape_of(prop: Prop) -> ThingShape:
	var made := ThingBuilder.new()
	var top := HIGHEST + (prop.boards.size() - 1) * APART
	var height := top + HEIGHT / 2 + 0.6
	var middle := Vector3(0, top + HEIGHT / 2 + 0.06 - height / 2, 0)
	made.post(0.07, 0.08, height, 8, Transform3D(Basis.IDENTITY, middle), Decks.paint(Decks.DARK))
	for i in prop.boards.size():
		# Nailed on by hand
		var at := Transform3D(Basis(Vector3.BACK, -0.05 if i % 2 else 0.03), Vector3(0, top - i * APART, -THICK))
		_board(made, prop.boards[i], at)
	return made.shape()


static func _board(made: ThingBuilder, board: Prop.Board, at: Transform3D) -> void:
	var name := names().entries[board.name]
	var arrow := names().entries["arrow"]
	var letters: float = name.letters
	var width := EDGE * 2 + letters + GAP + ARROW
	var light := Decks.paint(Decks.LIGHT)
	made.box(Vector3(width / PIXELS + 0.08, HEIGHT, THICK), at, light)
	var is_left := board.way == &"left"
	# Read from the camp, on the side facing it. `x` is where the middle of something is, in pixels from the left.
	var on_front := func(x: float) -> Transform3D:
		return at * Transform3D(Basis(Vector3.UP, PI), Vector3(-(x - width / 2) / PIXELS, 0, -THICK / 2 - AHEAD))
	var name_at := EDGE + (ARROW + GAP if is_left else 0.0) + letters / 2
	var arrow_at := EDGE + ARROW / 2 + (0.0 if is_left else letters + GAP)
	made.sheet(Vector2(letters + AROUND * 2, HIGH) / PIXELS, on_front.call(name_at), light, cell(name))
	var whole := cell(arrow)
	made.sheet(Vector2(HIGH, HIGH) * ARROW_SHARE / PIXELS, on_front.call(arrow_at), light, Rect2(whole.get_center() - whole.size * ARROW_SHARE / 2, whole.size * ARROW_SHARE), TURNED[board.way])


static func cell(entry: Dictionary) -> Rect2: return Rect2(entry.x, entry.y, entry.wide, entry.high)
