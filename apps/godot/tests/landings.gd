extends "res://tests/checks.gd"
# How everyone catches a fall: deeper from higher up, in every way, with nothing in the ground, feet that stay where they come down, and ready to
# jump again at any moment

const FRAME := 1.0 / 60
const SHOULDER_HIGH := 1.36
const LOG := 0.35
const ROOF := 3.0
# How much lower a head gets after a step off a log at most, and after a jump and a fall from a roof at least, in metres
const LITTLE := 0.08
const MUCH := 0.22
const MOST := 0.28
# How long the head stays below half of that after a jump, in seconds, and when everyone is up again
const FELT := 0.16
const SETTLED := 1.1
const UP_AGAIN := 1.6
# How far something may be in the ground, how far a paw that holds somebody is off it, and how far a foot that stands slides in a frame, in metres
const IN := 0.03
const PAW_IN := 0.045
const SLIDES := 0.0075
const STANDS := 0.004
const SPECIES: Array[String] = ["cat", "bunny", "mouse", "deer", "sheep", "axolotl"]

func run() -> void:
	var usual := _head_high("cat")
	var log_: float = usual - _lands("cat", LOG, -1, 0.0).low
	var jump: float = usual - _lands("cat", SHOULDER_HIGH, 0, 0.0).low
	var roof: float = usual - _lands("cat", ROOF, 10, 0.0).low
	is_true(log_ < LITTLE, "off a log a head gets %.1f cm down" % (log_ * 100.0))
	is_true(jump > MUCH and roof > MOST and roof > jump, "after a jump a head gets %.1f cm down, and %.1f cm off a roof" % [jump * 100.0, roof * 100.0])
	for species in SPECIES:
		for way in Landing.WAYS.size():
			for speed: float in [0.0, 3.6, 6.4]: _check(species, SHOULDER_HIGH, way, speed)
		for way in Landing.HARD_WAYS.size(): _check(species, ROOF + 1.0, 10 + way, 0.0)
	_jumps_again()
	_is_the_same()

func _head_high(species: String) -> float:
	var animal := _make(species)
	for i in 30: animal.update(Animal.State.new(), FRAME)
	var high := animal._head.origin.y
	animal.free()
	return high

func _make(species: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ species = species, clothes = "none", back = "none", hat = "none" }, true))
	root.add_child(animal)
	animal.set_who("someone")
	return animal

# Falls from that high up, and lands in that way, or in its own below 0. What happened from there on
func _lands(species: String, high: float, way: int, speed: float) -> Dictionary:
	var animal := _make(species)
	var state := Animal.State.new()
	var falls := 0.0
	state.grounded = false
	state.speed = speed
	animal.position.y = high
	while animal.position.y > 0.0:
		falls += Movement.GRAVITY * FRAME
		animal.position.y = maxf(0.0, animal.position.y - falls * FRAME)
		state.above = animal.position.y
		if animal.position.y: animal.update(state, FRAME)
	state.grounded = true
	var found := { low = INF, paws = INF, head = INF, slides = 0.0, felt = 0.0, hard = 0.0, up = INF }
	var before: Array[Vector3] = []
	var usual := _head_high(species)
	for i in int(UP_AGAIN / FRAME):
		animal.update(state, FRAME)
		if not i and way >= 0: animal._landing._way = Landing.HARD_WAYS[way - 10] if way >= 10 else Landing.WAYS[way]
		found.hard = maxf(found.hard, animal._landing.hard)
		found.low = minf(found.low, animal._head.origin.y)
		found.head = minf(found.head, CharacterShapes.lowest("head", animal._head))
		found.paws = minf(found.paws, minf(animal.paw_spot(true).y, animal.paw_spot(false).y))
		if usual - animal._head.origin.y > MUCH / 2.0: found.felt += FRAME
		# Some fidget soon after
		if i > SETTLED / FRAME: found.up = minf(found.up, usual - animal._head.origin.y)
		var now: Array[Vector3] = [animal._hips * (animal._left_leg * (animal._left_foot * LegJoints.SOLE)), animal._hips * (animal._right_leg * (animal._right_foot * LegJoints.SOLE))]
		if before and i > 4: for k in 2: if maxf(now[k].y, before[k].y) < Animal.GAP + STANDS: found.slides = maxf(found.slides, Vector2(now[k].x - before[k].x, now[k].z - before[k].z).length())
		before = now
	animal.free()
	return found

func _check(species: String, high: float, way: int, speed: float) -> void:
	var its: Callable = Landing.HARD_WAYS[way - 10] if way >= 10 else Landing.WAYS[way]
	var named := "%s, %s at %.1f m/s" % [species, its.get_method(), speed]
	var found := _lands(species, high, way, speed)
	is_true(found.head > -IN / 3.0, "%s: the head is %.1f cm in the ground" % [named, found.head * -100.0])
	is_true(found.paws > -PAW_IN, "%s: a paw is %.1f cm in the ground" % [named, found.paws * -100.0])
	if way >= 10: is_true(found.paws < PAW_IN, "%s: no paw gets to the ground, but %.1f cm above it" % [named, found.paws * 100.0])
	is_true(found.felt > FELT * (1.0 if not speed else 0.6), "%s: it's down for %.2f s" % [named, found.felt])
	if not speed:
		is_true(found.slides < SLIDES, "%s: a foot slides by %.1f mm" % [named, found.slides * 1000.0])
		is_true(found.up < MUCH / 2.0, "%s: %.1f cm lower after it" % [named, found.up * 100.0])

# At any moment of a landing, a jump is one right away
func _jumps_again() -> void:
	for after: int in [1, 4, 8, 14, 20]:
		var animal := _make("cat")
		var state := Animal.State.new()
		for i in 30: animal.update(state, FRAME)
		var rises := 0.0
		for k in 2:
			rises = Movement.JUMP_SPEED
			state.grounded = false
			for i in 60:
				rises -= Movement.GRAVITY * FRAME
				animal.position.y = maxf(0.0, animal.position.y + rises * FRAME)
				state.grounded = animal.position.y <= 0.0
				state.above = animal.position.y
				animal.update(state, FRAME)
				if k and i == 0: is_true(not animal._landing.is_on() and animal._action == &"jump", "a jump %d frames after a landing is one at once" % after)
				if state.grounded: break
			for i in after: animal.update(state, FRAME)
		animal.free()

# Whoever sees the same one land sees the same landing
func _is_the_same() -> void:
	var ways := {}
	for number in 40:
		var is_like: Array[Callable] = []
		for k in 2:
			var landing := Landing.new()
			landing.begin(6.8, Rounds.seed_of([number, 5, "lands"]), false, true)
			is_like.append(landing._way)
			ways[landing._way.get_method()] = true
		is_true(is_like[0] == is_like[1], "the same landing for everyone")
	is_true(ways.size() == Landing.WAYS.size(), "all ways to land are used, not only %d" % ways.size())
