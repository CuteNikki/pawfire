class_name Decks
extends RefCounted
# Docks out into the sea, and bridges across the river (decks.ts), as shapes made for how long each one is

const LIGHT := "#b98352"
const DARK := "#96653f"
# As trunks are
const BARK := "#7a5238"


# `index` is which one of the island's it is. Its beginning is at the origin, and it goes along +z.
static func shape_of(deck: Deck, index: int) -> ThingShape:
	var made := ThingBuilder.new()
	made.kind = ThingBuilder.SNOWY_FLOOR
	made.line_kind = ThingBuilder.FLOOR_LINES
	var random := LandRandom.new(8 + index)
	if deck.kind == &"dock": _dock(made, deck, random)
	else: _bridge(made, deck, random)
	return made.shape()


static func paint(color: String) -> Color: return Color(color).srgb_to_linear()


static func _at(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


# One after the other, none of them quite like the next one
static func _planks(made: ThingBuilder, deck: Deck, random: LandRandom, size: float) -> void:
	var count := roundi(deck.length / size)
	var step := deck.length / count
	var light := paint(LIGHT)
	for i in count:
		var along := (i + 0.5) * step
		var slope := (deck.arch_at(along + 0.05) - deck.arch_at(along - 0.05)) / 0.1
		var wide := deck.half * 2 + random.between(0, 0.16)
		var turn := random.between(-0.012, 0.012)
		var aside := random.between(-0.04, 0.04)
		var basis := Basis(Vector3.RIGHT, -atan(slope)) * Basis(Vector3.UP, turn)
		var at := Transform3D(basis, Vector3(aside, deck.top - Deck.PLANK / 2 + deck.arch_at(along), along))
		made.box(Vector3(wide, Deck.PLANK, step - 0.05), at, light * random.between(0.88, 1.1))


# Its top is at `y`
static func _post(made: ThingBuilder, x: float, y: float, z: float, height: float, thin: float, thick: float) -> void:
	made.post(thin, thick, height, 9, _at(x, y - height / 2, z), paint(BARK))


static func _dock(made: ThingBuilder, deck: Deck, random: LandRandom) -> void:
	_planks(made, deck, random, 0.5)
	var high := Deck.BEAMS - Deck.PLANK
	for part: float in [-0.6, 0.6]:
		made.box(Vector3(0.16, high, deck.length), _at(part * deck.half, deck.top - Deck.PLANK - high / 2, deck.length / 2), paint(DARK))
	var radius: float = Deck.POSTS.radius
	for along in deck.posts():
		for side: float in [-1.0, 1.0]:
			_post(made, side * (deck.half + Deck.POSTS.aside), deck.top + 0.4, along, 5, radius - 0.02, radius)


# An arch of planks from one bank to the other, with rails
static func _bridge(made: ThingBuilder, deck: Deck, random: LandRandom) -> void:
	_planks(made, deck, random, 0.36)
	var length := deck.length
	var rail: float = Deck.BRIDGE.rail
	var thick: float = Deck.BRIDGE.thick
	# Follows the arch
	var bend := func(spot: Vector3) -> Vector3: return spot + Vector3(0, deck.arch_at(spot.z + length / 2), 0)
	for side: float in [-1.0, 1.0]:
		var x := side * (deck.half - thick)
		var lies := side * (deck.half - 0.2)
		made.box(Vector3(thick * 2, 0.1, length + 0.1), _at(x, deck.top + rail - 0.05, length / 2), paint(LIGHT), 20, bend)
		made.box(Vector3(0.05, 0.07, length), _at(x, deck.top + rail * 0.48, length / 2), paint(DARK), 20, bend)
		made.box(Vector3(0.17, 0.2, length), _at(lies, deck.top + 0.08 - Deck.BEAMS, length / 2), paint(DARK), 20, bend)
		for i in 6:
			var along := 0.25 + i / 5.0 * (length - 0.5)
			var is_end := i == 0 or i == 5
			var y := deck.top + deck.arch_at(along) + rail - 0.02 + (0.1 if is_end else 0.0)
			var size := 0.085 if is_end else 0.055
			_post(made, x, y, along, rail + 0.1 + (0.5 if is_end else 0.0), size, size * 1.15)
			if is_end: made.ball(0.115, 10, 7, _at(x, y + 0.05, along), paint(LIGHT))
		# What holds it up at the banks
		for along: float in [1.7, length - 1.7]: _post(made, lies, deck.top + deck.arch_at(along) - 0.2, along, 2.4, 0.12, 0.14)
