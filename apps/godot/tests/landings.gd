extends "res://tests/checks.gd"
# How everyone catches a fall: mostly with knees that give and an upright back, seldom bent over, deeper from higher up, with nothing in the ground,
# feet that stay where they come down, and ready to jump again at any moment. Heads stay out of what's right ahead.

const FRAME := 1.0 / 60
const SHOULDER_HIGH := 1.36
const LOG := 0.35
const ROOF := 3.0
# How much lower a head gets after a step off a log at most, and after a jump and a fall from a roof at least, in metres
const LITTLE := 0.08
const KNEES := 0.09
const MUCH := 0.22
const MOST := 0.28
# The same in time for knees, how far back and hips may lean then, in radians, and one of how many may bend over at most and at least
const GIVES := 0.1
const UPRIGHT := 0.35
const SELDOM := Vector2(0.06, 0.2)
# From where on ways are bent ones, and hard ones, for `_way`
const BENT := 10
const HARD := 20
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
	var knees: float = usual - _lands("cat", SHOULDER_HIGH, 0, 0.0).low
	var jump: float = usual - _lands("cat", SHOULDER_HIGH, BENT, 0.0).low
	var roof: float = usual - _lands("cat", ROOF + 1.0, HARD, 0.0).low
	is_true(knees > KNEES and knees < jump, "with its knees a head gets %.1f cm down" % (knees * 100.0))
	is_true(log_ < LITTLE, "off a log a head gets %.1f cm down" % (log_ * 100.0))
	is_true(jump > MUCH and roof > MOST and roof > jump, "after a jump a head gets %.1f cm down, and %.1f cm off a roof" % [jump * 100.0, roof * 100.0])
	for species in SPECIES:
		for speed: float in [0.0, 3.6, 6.4]:
			for way in Landing.KNEES.size(): _check(species, SHOULDER_HIGH, way, speed)
			for way in Landing.BENT.size(): _check(species, SHOULDER_HIGH, BENT + way, speed)
		for way in Landing.HARD_WAYS.size(): _check(species, ROOF + 1.0, HARD + way, 0.0)
	_jumps_again()
	_is_the_same()
	_stays_out()
	_gets_wet()

func _head_high(species: String) -> float:
	var animal := _make(species)
	for i in 30: animal.update(Animal.State.new(), FRAME)
	var high := animal.trunk.head.origin.y
	animal.free()
	return high

func _make(species: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ species = species, clothes = "none", back = "none", hat = "none" }, true))
	root.add_child(animal)
	animal.set_who("someone")
	# Only stands there: some ways to do that take the hips along
	animal._takes = EveryWay.Fixed.new()
	return animal

func _way(way: int) -> Callable:
	if way >= HARD: return Landing.HARD_WAYS[way - HARD]
	return Landing.BENT[way - BENT] if way >= BENT else Landing.KNEES[way]

# Falls from that high up, and lands in that way, or in its own below 0. What happened from there on
func _lands(species: String, high: float, way: int, speed: float, room := INF) -> Dictionary:
	var animal := _make(species)
	var state := Animal.State.new()
	state.ahead = room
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
	var found := { low = INF, paws = INF, head = INF, slides = 0.0, felt = 0.0, hard = 0.0, up = INF, leans = 0.0, ahead = 0.0 }
	var before: Array[Vector3] = []
	var usual := _head_high(species)
	for i in int(UP_AGAIN / FRAME):
		animal.update(state, FRAME)
		if not i and way >= 0: animal._landing.take(_way(way), way >= BENT)
		found.hard = maxf(found.hard, animal._landing.hard)
		found.low = minf(found.low, animal.trunk.head.origin.y)
		found.head = minf(found.head, CharacterShapes.lowest("head", animal.trunk.head))
		found.paws = minf(found.paws, minf(animal.paw_spot(true).y, animal.paw_spot(false).y))
		if usual - animal.trunk.head.origin.y > (MUCH if way >= BENT else KNEES) / 2.0: found.felt += FRAME
		if i < SETTLED / FRAME: found.leans = maxf(found.leans, animal.pose.lean + animal.pose.chest_lean)
		found.ahead = maxf(found.ahead, animal.trunk.head.origin.z)
		# Some fidget soon after
		if i > SETTLED / FRAME: found.up = minf(found.up, usual - animal.trunk.head.origin.y)
		var now: Array[Vector3] = [animal.trunk.hips * (animal.left_leg.place * (animal.left_leg.foot * LegJoints.SOLE)), animal.trunk.hips * (animal.right_leg.place * (animal.right_leg.foot * LegJoints.SOLE))]
		if before and i > 4: for k in 2: if maxf(now[k].y, before[k].y) < Trunk.GAP + STANDS: found.slides = maxf(found.slides, Vector2(now[k].x - before[k].x, now[k].z - before[k].z).length())
		before = now
	animal.free()
	return found

func _check(species: String, high: float, way: int, speed: float) -> void:
	var named := "%s, %s%s at %.1f m/s" % [species, _way(way).get_method(), " bent" if way >= BENT else "", speed]
	var found := _lands(species, high, way, speed)
	is_true(found.head > -IN / 3.0, "%s: the head is %.1f cm in the ground" % [named, found.head * -100.0])
	is_true(found.paws > -PAW_IN, "%s: a paw is %.1f cm in the ground" % [named, found.paws * -100.0])
	if way >= HARD: is_true(found.paws < PAW_IN, "%s: no paw gets to the ground, but %.1f cm above it" % [named, found.paws * 100.0])
	is_true(found.felt > (FELT if way >= BENT else GIVES) * (1.0 if not speed else 0.6), "%s: it's down for %.2f s" % [named, found.felt])
	if way < BENT and not speed: is_true(found.leans < UPRIGHT, "%s: it leans by %.2f" % [named, found.leans])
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
	is_true(ways.size() >= Landing.KNEES.size(), "all ways to land are used, not only %d" % ways.size())
	var bent := 0
	for number in 1000:
		var landing := Landing.new()
		landing.begin(6.8, Rounds.seed_of([number, 5, "lands"]), false, true)
		if landing._folds == 1.0: bent += 1
	is_true(bent > SELDOM.x * 1000 and bent < SELDOM.y * 1000, "%d of 1000 bend over" % bent)

# With a log right ahead even those who'd bend over keep their head where it is
func _stays_out() -> void:
	for way: int in [0, BENT, BENT + 3]:
		var free: float = _lands("cat", SHOULDER_HIGH, way, 0.0).ahead
		var stays: float = _lands("cat", SHOULDER_HIGH, way, 0.0, 0.0).ahead
		is_true(stays < 0.1 and stays <= free, "with something ahead a head gets %.1f cm there, and %.1f without" % [stays * 100.0, free * 100.0])

# Into the water: all of it is slowed down instead of standing on the ground at once, sinks further and comes back, and a tail hardly swings
func _gets_wet() -> void:
	for has_ring: bool in [false, true]:
		var animal := _make("cat")
		animal.has_floatie = has_ring
		var state := Animal.State.new()
		for i in 60: animal.update(state, FRAME)
		var usual := animal.trunk.hips.origin.y
		var deep := 0.28 if has_ring else 0.55
		var falls := 0.0
		animal.position.y = SHOULDER_HIGH
		state.grounded = false
		var before := INF
		var stops := 0.0
		var speed := INF
		var low := INF
		var high := -INF
		for i in 180:
			if not state.grounded:
				falls += Movement.GRAVITY * FRAME
				animal.position.y -= falls * FRAME
				if animal.position.y <= -deep:
					animal.position.y = -deep
					state.grounded = true
			state.depth = maxf(0.0, -animal.position.y)
			state.floating = has_ring and state.grounded
			if state.floating: state.depth = INF
			animal.update(state, FRAME)
			var hips := animal.position.y + animal.trunk.hips.origin.y
			if before < INF:
				var goes := (hips - before) / FRAME
				if speed < INF and animal.position.y < 0.0 and i > 24: stops = maxf(stops, absf(goes - speed))
				speed = goes
			before = hips
			if state.grounded:
				low = minf(low, hips + deep - usual)
				high = maxf(high, hips + deep - usual) if low < -0.05 else high
		is_true(low < -0.05, "water takes them down to %.1f cm" % (low * 100.0))
		is_true(high > low + 0.05, "and up again to %.1f cm" % (high * 100.0))
		is_true(stops < 4.5, "nobody stops in the water at once, but by %.1f m/s in a frame" % stops)
		animal.free()
