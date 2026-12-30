extends "res://tests/checks.gd"
# Whether someone who types thinks about what to say: in many ways, but the same one on every screen, only with the paws that are free,
# without a start, with no paw in their head, and without an eye for what happens around them

const FRAME := 1.0 / 60
# In seconds: how long it takes until all of it is there or gone, and how long a paw is watched
const SETTLES := 1.2
const LASTS := 5.0
# How many ways there are at least for those with both paws free, who are seen the most
const STANDING := 6
const SITTING := 4
# How far the middle of a paw stays out of the head, and that of the other out of the chest, in metres
const OUTSIDE := Trunk.PAW_OUT - 0.002
# On a swim ring there's less room below the head, so a paw presses into its cheek a little
const OUTSIDE_ON_RING := 0.035
const BELLY := 0.035
const ARM_OUTSIDE := 0.025
# In metres, from the shoulder to the middle of the paw
const LONGEST := 0.52
# How long two screens are compared, and how short and how long a break is, in seconds
const MINUTES := 4.0
const SHORT := 3.0
const LONG := 30.0
# How many of them do as expected, as a share
const MOSTLY := 0.8
# The furthest a paw and the head get in a frame, in metres
const JUMP := 0.07
const HEAD_JUMP := 0.02
const THERE := 0.98
const BEGINS := 1790000000.0
# How many moments it's begun at, and how far apart they are, in seconds
const STARTS := 80
const APART := 1.9
const NEAR := 0.001

func run() -> void:
	_begins_and_ends()
	_has_ways()
	_changes_ways()
	_goes_on_with_the_same()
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
			most = maxf(most, animal._thinking.whole)
			for which in 2:
				var now := animal.paw_spot(which == 0)
				worst = maxf(worst, now.distance_to(before[which]))
				before[which] = now
			head = maxf(head, animal.head_place().origin.distance_to(head_before))
			head_before = animal.head_place().origin
		is_true(worst < JUMP, "typing for %.1f s: with %s a paw jumps %.1f cm" % [types_for, _method(animal), worst * 100.0])
		is_true(head < HEAD_JUMP, "typing for %.1f s: the head jumps %.1f cm" % [types_for, head * 100.0])
		is_true(most > THERE if types_for >= 1.0 else most < 0.5, "typing for %.1f s: they think %.2f of the way" % [types_for, most])
		_go(animal, state, 0.5)
		is_true(not animal._thinking.is_on(), "and it's over after that")
		animal.free()

# Enough of them, and each where it belongs
func _has_ways() -> void:
	is_true(Thinking.WAYS[&"idle"].size() >= STANDING, "there are %d ways to think while standing" % Thinking.WAYS[&"idle"].size())
	is_true(Thinking.WAYS[&"sit"].size() >= SITTING, "there are %d ways to think while sitting" % Thinking.WAYS[&"sit"].size())
	for kind: StringName in Thinking.WAYS:
		var its: Array = Thinking.WAYS[kind]
		is_true(its.size() > 2, "%s: there are enough for another order every time" % kind)
		is_equal(its.map(func(one: Callable) -> StringName: return one.get_method()).size(), its.size(), "%s: none is in there twice" % kind)
	for named: StringName in Thinking.FACES:
		is_true(Thinking.WAYS.values().any(func(its: Array) -> bool: return its.any(func(one: Callable) -> bool: return one.get_method() == named)), "the face for %s belongs to a way" % named)

func _method(animal: Animal) -> StringName: return animal._thinking._now.does.get_method()

# Two screens that began to watch at different times, over minutes
func _changes_ways() -> void:
	for what: String in PLACES:
		var animal := _make("none", "none")
		var other := _make("none", "none")
		var state := _state()
		state.is_typing = true
		_place(animal, state, what)
		_place(other, state, what)
		_clock = BEGINS * 1000.0
		_go(animal, state, SETTLES)
		_go(other, state, SETTLES)
		var seen := {}
		var worst := 0.0
		var before := [animal.paw_spot(true), animal.paw_spot(false)]
		var last := &""
		var began := -INF
		var twice := false
		var apart := false
		for i in ceili(MINUTES * 60.0 / FRAME):
			_go(animal, state, FRAME)
			other.update(state, FRAME)
			if _method(animal) != _method(other) or animal._thinking._now.side != other._thinking._now.side: apart = true
			if animal._thinking._now.began != began:
				if _method(animal) == last: twice = true
				last = _method(animal)
				began = animal._thinking._now.began
			seen[last] = true
			for which in 2:
				var now := animal.paw_spot(which == 0)
				worst = maxf(worst, now.distance_to(before[which]))
				before[which] = now
		is_true(not apart, "%s: both screens show the same" % what)
		is_true(not twice, "%s: it's never the same twice in a row" % what)
		is_equal(seen.size(), Thinking.WAYS[animal._thinking._kind].size(), "%s: all ways come up" % what)
		is_true(worst < JUMP, "%s: from one way to the next a paw jumps %.1f cm" % [what, worst * 100.0])
		animal.free()
		other.free()

# Someone who stops and starts again within seconds, whenever that is
func _goes_on_with_the_same() -> void:
	var same := 0
	var others := 0
	for when in STARTS:
		var animal := _make("none", "none")
		var state := _state()
		_clock = (BEGINS + when * APART) * 1000.0
		for pause: float in [SHORT, LONG]:
			state.is_typing = true
			_go(animal, state, SETTLES)
			var before := _method(animal)
			state.is_typing = false
			_go(animal, state, pause)
			state.is_typing = true
			_go(animal, state, SETTLES)
			if pause == SHORT and _method(animal) == before: same += 1
			if pause == LONG and _method(animal) != before: others += 1
		animal.free()
	# The way can still be over just then
	is_true(same >= STARTS * MOSTLY, "%d of %d go on with the same way after a short break" % [same, STARTS])
	is_true(others >= STARTS * MOSTLY, "%d of %d do something else after a long one" % [others, STARTS])

# Everything one can think in: with which paws, and where
const PLACES := {
	"stands": [], "holds a lantern": ["lamp"], "holds a rod": ["right"], "holds something with both paws": ["left", "right"],
	"sits": ["sit"], "sits with a lantern": ["sit", "lamp"], "sits with a stick": ["sit", "right"], "sits with both paws taken": ["sit", "left", "right"],
	"sits on an edge": ["sit", "dangling"], "is in a swim ring": ["swim"], "sits in a swim ring": ["sit", "swim"], "swims with a rod": ["swim", "right"],
	"lies on its belly": ["lie"], "lies on its left side": ["lieLeft"], "lies on its right side": ["lieRight"], "lies on its back": ["lieBack"],
}

func _place(animal: Animal, state: Animal.State, what: String) -> void:
	var has: Array = PLACES[what]
	for emote: String in ["sit", "lie", "lieLeft", "lieRight", "lieBack"]: if emote in has: animal.play(StringName(emote))
	animal.has_lamp = "lamp" in has
	animal.lamp = Lamp.IN_FRONT
	if "left" in has or "right" in has:
		var doing := Doing.new()
		doing.has_left = "left" in has
		doing.has_right = "right" in has
		doing.left = Vector3(0.12, 0.05, 0.3)
		doing.right = Vector3(-0.12, 0.05, 0.3)
		animal.fishing = doing
	state.dangling = "dangling" in has
	if "swim" in has:
		animal.has_floatie = true
		state.floating = true
		state.depth = 0.6

# Every way in every place, and with everything to wear while standing and sitting
func _stays_out() -> void:
	for what: String in PLACES: _look_at_ways(what, "none", "none")
	for what: String in ["stands", "sits"]: for clothes: String in Looks.CLOTHES: for hat: String in (Looks.HATS if clothes == "none" else ["none"]):
		if clothes != "none" or hat != "none": _look_at_ways(what, hat, clothes)

func _look_at_ways(what: String, hat: String, clothes: String) -> void:
	var animal := _make(hat, clothes)
	var state := _state()
	state.is_typing = true
	_place(animal, state, what)
	_go(animal, state, SETTLES)
	var thinking := animal._thinking
	var forced := Forced.new()
	forced.whole = thinking.whole
	animal._thinking = forced
	for way: Callable in Thinking.WAYS[thinking._kind]:
		forced.way = way
		var head := INF
		var arm := INF
		var chest := INF
		var long := 0.0
		_go(animal, state, SETTLES)
		for i in ceili(LASTS / FRAME / 4.0):
			_go(animal, state, FRAME * 4.0)
			for is_left: bool in [true, false]:
				# Where that is, is up to what's in it
				if (animal.left_arm.holds if is_left else animal.right_arm.holds) > 0.5: continue
				var paw := ArmSpots.paw(animal, is_left)
				head = minf(head, ArmSpots.out_of_head(animal, paw, animal.trunk.hat))
				chest = minf(chest, ArmSpots.out_of_chest(paw))
				if (animal.pose.left_head if is_left else animal.pose.right_head) == 0.0: arm = minf(arm, ArmSpots.arm_out_of_head(animal, is_left))
				long = maxf(long, ArmSpots.length(animal, is_left))
		var named := "%s, %s, %s: %s" % [what, hat, clothes, way.get_method()]
		is_true(head >= (OUTSIDE_ON_RING if animal._floatie and animal._floatie.visible else OUTSIDE), "%s: a paw is %.1f cm out of the head" % [named, head * 100.0])
		is_true(arm >= ARM_OUTSIDE, "%s: an arm is %.1f cm out of the head" % [named, arm * 100.0])
		is_true(chest >= BELLY, "%s: a paw is %.1f cm out of the chest" % [named, chest * 100.0])
		is_true(long <= LONGEST, "%s: an arm is %.1f cm long" % [named, long * 100.0])
	animal.free()

# Always the same way
class Forced extends Thinking:
	var way := Callable()
	func update(seconds: float, kind: StringName, seed_: int, time: float) -> void:
		super(seconds, kind, seed_, time)
		_now.does = way
		_changed = 1.0

# What it doesn't do that in
func _is_quiet() -> void:
	var ways := {
		"walks": func(_animal: Animal, state: Animal.State) -> void: state.speed = 1.5,
		"flies": func(_animal: Animal, state: Animal.State) -> void:
			state.grounded = false
			state.flies = true
			state.above = 2.0,
		"burns": func(animal: Animal, _state: Animal.State) -> void: animal.burn(),
	}
	for emote: StringName in [&"sleep", &"dance", &"wave", &"openArms", &"hug", &"pat"]:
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
		is_equal(most, 0.0, "whoever %s does nothing else" % what)
		animal.free()
	# Neither do paws go where something else is
	for what: String in ["storm", "butterfly"]:
		var animal := _make("none", "none")
		var state := _state()
		state.is_typing = true
		if what == "storm": state.place = &"storm"
		else: animal.has_guest = true
		_go(animal, state, SETTLES)
		is_equal(animal._thinking._kind, &"idle still", "nobody has a paw on their head in a " + what if what == "storm" else "nor with a butterfly on it")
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
			# They only think of anything when they move
			for one: Avatar in people.values(): one.changes += 1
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
