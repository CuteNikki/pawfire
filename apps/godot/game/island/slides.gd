class_name Slides
extends RefCounted
# Snow that slides off a pine now and then, when enough of it lies there. Which one, when and where goes by the server's clock, for
# everyone to see and hear the same.
#
#   slides.settle(land.props)          # once for each island
#   slides.slid.connect(...)           # it goes over the edge of some branches, once for each below one another, and then
#   slides.landed.connect(...)         # it falls into the snow below, for what's seen and heard of both
#   slides.update(eyes, snow_cover)    # every frame

signal slid(at: Vector3)
signal landed(at: Vector3, take: int, higher: float)

# One in so many seconds, at some moment in the first part of them, in one of the nine squares around the player: whichever it is has its
# turn for everyone who is close to it. How wide those are, in metres, and how likely there is one.
const EVERY := 12.0
const LATEST := 0.8
const SQUARE := 12.0
const LIKELY := 0.65
# It has to be this white, from 0 to 1
const SNOWED_IN := 0.6
# The edges of a pine's branches from the top down, as how far out and how high, in metres: from one of the first two it goes over all below
const EDGES: Array[Vector2] = [Vector2(1.1, 3.2), Vector2(1.55, 2.0), Vector2(2.0, 1.1)]
# How quickly it falls, in metres per second squared: a bit slower than a stone
const FALLS := 7.0
# Whoever comes later than this, in seconds, has missed it
const LATE := 0.4
const TAKES := 1000
# It has to fall this far below the last edge, in metres: not right onto a log
const LEAST := 0.5

# None on the home screen, where it's quiet
var are_out := true
var _pines: Dictionary[Vector2i, Array] = {}
var _round := -1
# What's still to come, as the moment and what happens then
var _coming: Array[Array] = []

func settle(props: Array[Prop]) -> void:
	_pines.clear()
	_coming.clear()
	for prop in props:
		if prop.kind == &"pine": _pines.get_or_add(Vector2i(floori(prop.x / SQUARE), floori(prop.z / SQUARE)), []).append(prop)

func update(eyes: Vector3, snow_cover: float) -> void:
	var now := SharedTime.exact
	var turn := floori(now / EVERY)
	if turn != _round:
		_round = turn
		if are_out and snow_cover > SNOWED_IN: _plan(turn, eyes)
	if not _coming or now < _coming[0][0]: return
	var due: Array = _coming.pop_front()
	if now < due[0] + LATE: due[1].call()

func _plan(turn: int, eyes: Vector3) -> void:
	var chance := Rounds.Chance.new(Rounds.seed_of(["slides", turn]))
	if chance.next() >= LIKELY: return
	var square := Vector2i(Ambience.square_near(eyes.x / SQUARE, int(chance.next() * 3)), Ambience.square_near(eyes.z / SQUARE, int(chance.next() * 3)))
	if not _pines.has(square): return
	chance = Rounds.Chance.new(Rounds.seed_of(["slides", turn, square.x, square.y]))
	var pine: Prop = _pines[square][int(chance.next() * _pines[square].size())]
	var first := int(chance.next() * (EDGES.size() - 1))
	var way := chance.next() * TAU
	var over: Array[Vector3] = []
	for edge in EDGES.slice(first):
		over.append(Vector3(pine.x + sin(way) * edge.x * pine.scale, pine.y + edge.y * pine.scale, pine.z + cos(way) * edge.x * pine.scale))
	var last := over[-1]
	var ground := Vector3(last.x, Here.land.floor_height(last.x, last.z, last.y), last.z)
	if last.y - ground.y < LEAST: return
	var starts := (turn + chance.next() * LATEST) * EVERY
	var take := int(chance.next() * TAKES)
	var higher := chance.next() * 2.0 - 1.0
	var falls := func(to: Vector3) -> float: return starts + sqrt(2.0 * (over[0].y - to.y) / FALLS)
	_coming = []
	for at in over: _coming.append([falls.call(at), func() -> void: slid.emit(at)])
	_coming.append([falls.call(ground), func() -> void: landed.emit(ground, take, higher)])
