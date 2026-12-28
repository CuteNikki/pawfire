extends "res://tests/checks.gd"
# Whether someone who types thinks about what to say: only where nothing else needs their paws, without a start, with no paw in their head,
# and without an eye for what happens around them

const FRAME := 1.0 / 60
# In seconds: how long it takes until all of it is there or gone, and how long a paw is watched
const SETTLES := 1.2
const LASTS := 5.0
# How far the middle of a paw stays out of the head, and that of the other out of the chest, in metres
const OUTSIDE := Animal.PAW_OUT - 0.002
const BELLY := 0.045
# The furthest a paw and the head get in a frame, in metres
const JUMP := 0.065
const HEAD_JUMP := 0.02
const THERE := 0.98
const BEGINS := 1790000000.0
# How many moments it's begun at, and how far apart they are, in seconds
const STARTS := 80
const APART := 1.9
const NEAR := 0.001

func run() -> void:
	_begins_and_ends()
	_stays_out()
	_is_quiet()
	_nobody_reacts()

# Of the server, in ms
var _clock := BEGINS * 1000.0

func _go(animal: Animal, state: Animal.State, seconds: float) -> void:
	for i in ceili(seconds / FRAME - NEAR):
		_clock += FRAME * 1000.0
		state.moment = _clock
		animal.update(state, FRAME)

func _paws(animal: Animal) -> float: return maxf(animal.pose.left_head, animal.pose.right_head)

# In the middle of whatever they do by themselves
func _begins_and_ends() -> void:
	for types_for: float in [0.1, 1.0, 3.0]: for when in STARTS:
		var animal := _make("none", "none")
		var state := _state()
		_clock = (BEGINS + when * APART) * 1000.0
		_go(animal, state, 0.5)
		var ended := INF
		var worst := 0.0
		var head := 0.0
		var most := 0.0
		var before := [animal.paw_spot(true), animal.paw_spot(false)]
		var head_before := animal.head_place().origin
		for i in ceili((types_for + SETTLES) / FRAME):
			state.is_typing = i * FRAME < types_for
			_go(animal, state, FRAME)
			if not state.is_typing and ended == INF: ended = animal._takes.since
			# What comes next is something new, and not up to this
			if not state.is_typing and animal._takes.since < ended: break
			most = maxf(most, _paws(animal) if types_for >= 1.0 else animal._thinking.whole)
			for which in 2:
				var now := animal.paw_spot(which == 0)
				worst = maxf(worst, now.distance_to(before[which]))
				before[which] = now
			head = maxf(head, animal.head_place().origin.distance_to(head_before))
			head_before = animal.head_place().origin
		is_true(worst < JUMP, "typing for %.1f s: a paw jumps %.1f cm" % [types_for, worst * 100.0])
		is_true(head < HEAD_JUMP, "typing for %.1f s: the head jumps %.1f cm" % [types_for, head * 100.0])
		is_true(most > THERE if types_for >= 1.0 else most < 0.5, "typing for %.1f s: a paw gets to %.2f of the way to the chin" % [types_for, most])
		_go(animal, state, 0.5)
		is_true(not animal._thinking.is_on(), "and it's over after that")
		animal.free()

func _stays_out() -> void:
	for clothes: String in Looks.CLOTHES: for hat: String in (Looks.HATS if clothes == "none" else ["none"]):
		for seed_ in 2:
			var animal := _make(hat, clothes)
			animal._seed += seed_
			var state := _state()
			state.is_typing = true
			_go(animal, state, SETTLES)
			var head := INF
			var chest := INF
			for i in ceili(LASTS / FRAME / 4.0):
				animal.update(state, FRAME * 4.0)
				for is_left: bool in [true, false]:
					var paw := ArmSpots.paw(animal, is_left)
					head = minf(head, ArmSpots.out_of_head(animal, paw, hat))
					chest = minf(chest, ArmSpots.out_of_chest(paw))
			is_true(head >= OUTSIDE, "%s, %s: a paw is %.1f cm out of the head" % [hat, clothes, head * 100.0])
			is_true(chest >= BELLY, "%s, %s: a paw is %.1f cm out of the chest" % [hat, clothes, chest * 100.0])
			animal.free()

# What it doesn't do that in
func _is_quiet() -> void:
	var ways := {
		"walks": func(_animal: Animal, state: Animal.State) -> void: state.speed = 1.5,
		"flies": func(_animal: Animal, state: Animal.State) -> void:
			state.grounded = false
			state.flies = true
			state.above = 2.0,
		"swims": func(animal: Animal, state: Animal.State) -> void:
			animal.has_floatie = true
			state.floating = true
			state.depth = INF,
		"is in a storm": func(_animal: Animal, state: Animal.State) -> void: state.place = &"storm",
		"has a lamp": func(animal: Animal, _state: Animal.State) -> void: animal.has_lamp = true,
		"has a butterfly on it": func(animal: Animal, _state: Animal.State) -> void: animal.has_guest = true,
		"burns": func(animal: Animal, _state: Animal.State) -> void: animal.burn(),
	}
	for emote: StringName in [&"sit", &"lie", &"sleep", &"dance", &"wave", &"openArms", &"hug", &"pat"]:
		ways["does " + emote] = func(animal: Animal, _state: Animal.State) -> void: if animal.emote != emote: animal.play(emote, Choreography.new(3, 0) if emote == &"dance" else null)
	for what: String in ways:
		var animal := _make("none", "none")
		var state := _state()
		state.is_typing = true
		(ways[what] as Callable).call(animal, state)
		var most := 0.0
		for i in ceili(SETTLES / FRAME):
			animal.update(state, FRAME)
			most = maxf(most, animal._thinking.whole)
		is_equal(most, 0.0, "whoever %s has no paw at the chin" % what)
		is_equal(animal._thinking.head > 0.0, what in ["does sit", "is in a storm", "has a lamp", "has a butterfly on it"], "whether whoever %s tilts their head" % what)
		animal.free()
	# Someone who begins to walk doesn't take the paw along
	var walker := _make("none", "none")
	var state := _state()
	state.is_typing = true
	_go(walker, state, SETTLES)
	state.speed = 1.5
	_go(walker, state, Thinking.ENDS + 0.05)
	is_equal(walker._thinking.whole, 0.0, "it's over as soon as they walk")
	walker.free()

func _nobody_reacts() -> void:
	for types: bool in [false, true]:
		var awareness := Awareness.new()
		var people := {}
		for i in 12:
			var one := Avatar.new(Looks.random_look(PawRandom.new(i).next), "someone")
			root.add_child(one)
			one.animal.set_who("person %d" % i)
			one.pose.x = sin(i) * 2.0
			one.pose.z = cos(i) * 2.0
			one.pose.grounded = true
			one.animal.is_typing = types
			people["person %d" % i] = one
		var count := 0
		for i in 300:
			var now := BEGINS + i / 30.0
			if i == 5: awareness.happenings.happen(&"lightning", "lightning 1", now, func(_one: Avatar) -> Variant: return Vector3(20, 5, 0), people)
			awareness.update(1.0 / 30, now * 1000.0, people, func(_id: String) -> Variant: return null)
			for one: Avatar in people.values(): if one.animal.notice: count += 1
		is_equal(count > 0, not types, "%s react to lightning" % ("those who type" if types else "the others"))
		for one: Avatar in people.values(): one.free()

func _make(hat: String, clothes: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ hat = hat, clothes = clothes }, true))
	root.add_child(animal)
	animal.set_who("someone")
	return animal

func _state() -> Animal.State:
	var state := Animal.State.new()
	state.grounded = true
	state.rain = &"none"
	return state
