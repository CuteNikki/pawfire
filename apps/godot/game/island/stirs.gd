class_name Stirs
extends RefCounted
# Bushes that rustle by themselves now and then, as if something small was in them. Which one, when and how goes by the server's clock
# and by where they stand, for everyone to see and hear the same. The shaking goes along with the recording that's heard.
#
#   stirs.settle(growing.shared_bushes())       # those that are there on every screen
#   stirs.shook.connect(...)                    # for the sound, leaves that come off, and whoever looks there
#   stirs.update()                              # every frame, and then `going` has those that move right now

# It shakes once more. The first time is `stir.shakes[0]`.
signal shook(stir: Stir, shake: Shake)

# In each square this wide, in metres, one of them rustles at most in so many seconds, at some moment in the first part of them, and
# how likely it does
const SQUARE := 20.0
const EVERY := 30.0
const LATEST := 0.75
const LIKELY := 0.6
# How often a bird flies out of it in the end
const WITH_BIRD := 0.12
# How many times it shakes, how long after one the next one begins, in seconds, and how strong the weakest is
const SHAKES := Vector2i(2, 4)
const APART := Vector2(0.8, 1.7)
const LEAST := 0.5
# Whoever comes later than this, in seconds, has missed it
const LATE := 0.4
# How loud each of the recordings of `rustle` is in every `STEP` seconds of it, from 0 to 1: tests/stirs.gd compares them
const STEP := 0.05
const LOUD: Array[Array] = [
	[0.63, 0.98, 0.55, 0.42, 0.28, 0.66, 0.39, 0.34, 0.37, 0.75, 0.99, 0.44, 0.13, 0.05],
	[0.63, 0.76, 0.86, 0.65, 0.5, 0.99, 0.3, 0.32, 0.33, 0.87, 0.42, 0.19, 0.22, 0.12],
	[0.17, 0.27, 0.15, 0.36, 0.37, 0.38, 0.29, 0.71, 0.99, 0.44, 0.21, 0.2, 0.14, 0.07],
	[0.26, 0.89, 0.99, 0.89, 0.78, 0.6, 0.42, 0.17, 0.06, 0.06],
	[0.23, 0.37, 0.89, 0.99, 0.96, 0.89, 0.79, 0.64, 0.52, 0.51, 0.68, 0.73, 0.51, 0.27, 0.14],
	[0.71, 0.73, 0.99, 0.72, 0.73, 0.52, 0.24, 0.26, 0.68, 0.41, 0.18, 0.07],
]

# One time that it shakes: from when on, in seconds on the clock of `SharedTime.exact`, how strong, with which recording, and how much
# higher that is than usual, from -1 to 1
class Shake:
	extends RefCounted
	var from := 0.0
	var strength := 0.0
	var take := 0
	var higher := 0.0
	var is_told := false

	# How much it moves, from 0 to 1
	func at(time: float) -> float:
		var loud: Array = LOUD[take]
		var step := (time - from) * 2.0 ** (higher * SoundRecipes.ALL[&"rustle"].varies) / STEP
		if step < 0.0 or step >= loud.size(): return 0.0
		var i := floori(step)
		return lerpf(loud[i], loud[i + 1] if i + 1 < loud.size() else 0.0, step - i) * strength

class Stir:
	extends RefCounted
	var bush: Prop
	# The middle of its leaves
	var middle := Vector3.ZERO
	# The same on every screen
	var key := ""
	var shakes: Array[Shake] = []
	var until := 0.0
	# Whether a bird flies off with the last of them, and which way it would like to go
	var has_bird := false
	var way := 0.0

	func at(time: float) -> float: return shakes.reduce(func(most: float, one: Shake) -> float: return maxf(most, one.at(time)), 0.0)
	# For whatever else is up to chance about it
	func chances(what: Variant) -> Rounds.Chance: return Rounds.Chance.new(Rounds.seed_of([key, what]))

# None on the home screen, where it's quiet
var are_out := true
# Those that rustle right now
var going: Array[Stir] = []
var _squares: Dictionary[Vector2i, Array] = {}
var _round := -1
var _planned: Array[Stir] = []

func settle(bushes: Array[Prop]) -> void:
	_squares.clear()
	_round = -1
	for bush in bushes:
		var square := Vector2i(floori(bush.x / SQUARE), floori(bush.z / SQUARE))
		_squares.get_or_add(square, []).append(bush)

func update() -> void:
	going.clear()
	if not are_out: return
	var now := SharedTime.exact
	var turn := floori(now / EVERY)
	if turn != _round:
		_round = turn
		_planned = planned(turn)
	for stir in _planned:
		if now < stir.shakes[0].from or now >= stir.until: continue
		going.append(stir)
		for shake in stir.shakes:
			if shake.is_told or now < shake.from: continue
			shake.is_told = true
			if now - shake.from < LATE: shook.emit(stir, shake)

# All that rustle in a round, which are over before the next one
func planned(turn: int) -> Array[Stir]:
	var found: Array[Stir] = []
	for square in _squares:
		var key := "stir %d %d %d" % [square.x, square.y, turn]
		var chance := Rounds.Chance.new(Rounds.seed_of([key]))
		if chance.next() >= LIKELY: continue
		var stir := Stir.new()
		stir.key = key
		stir.bush = _squares[square][int(chance.next() * _squares[square].size())]
		stir.middle = Vector3(stir.bush.x, stir.bush.y + Plants.BUSH.y * stir.bush.scale, stir.bush.z)
		stir.has_bird = chance.next() < WITH_BIRD
		stir.way = chance.next() * TAU
		var from := (turn + chance.next() * LATEST) * EVERY
		# One recording after the other, for the same one never to come twice in a row
		var take := int(chance.next() * LOUD.size())
		for i in SHAKES.x + int(chance.next() * (SHAKES.y - SHAKES.x + 1)):
			var shake := Shake.new()
			shake.from = from
			shake.strength = lerpf(LEAST, 1.0, chance.next())
			shake.take = (take + i) % LOUD.size()
			shake.higher = chance.next() * 2.0 - 1.0
			stir.shakes.append(shake)
			from += lerpf(APART.x, APART.y, chance.next())
		if stir.has_bird: stir.shakes[-1].strength = 1.0
		stir.until = stir.shakes[-1].from + APART.x
		found.append(stir)
	return found
