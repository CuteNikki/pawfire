extends "res://tests/checks.gd"
# When what happens with a fishing rod, food on a stick and snowballs, and that the paws, the animal and the numbers for sounds go
# along: the times of fishing.ts, skewer.ts and snowballs.ts

const STEP := 1.0 / 60.0

# Always the same one
var look := Looks.random_look(func() -> float: return 0.3)
var world := Node3D.new()
var heard: Array[String] = []
var now := 0.0

func run() -> void:
	Here.land = FlatLand.new(0.3, Vector2(0.0, 1.3), 20.0)
	root.add_child(world)
	_fish()
	_fry()
	_cook()
	_hand_over()
	_throw()

func _animal(at := Vector3(0, 0.3, 0)) -> Animal:
	var animal := Animal.new(look)
	animal.position = at
	world.add_child(animal)
	return animal

func _go(seconds: float, each: Callable) -> void:
	for i in roundi(seconds / STEP):
		now += STEP
		each.call()

func _fish() -> void:
	var animal := _animal()
	var state := Animal.State.new()
	var angler := Angler.new(animal)
	world.add_child(angler)
	angler.splashed.connect(func(_at: Vector3, size: float) -> void: heard.append("splash %.2f" % size))
	angler.rippled.connect(func(_at: Vector3, wide: float) -> void: heard.append("ring %.2f" % wide))
	angler.showed.connect(func(caught: Dictionary) -> void: heard.append("shows " + caught.kind))
	var step := func() -> void:
		animal.update(state, STEP)
		angler.update(STEP)
	angler.cast(Vector2(0, 5))
	_go(0.5, step)
	is_equal(angler.time, 0.0, "nobody casts before the rod is out")
	_go(0.1 + 0.8, step)
	is_equal(angler.phase, &"cast", "it's still in the air")
	_go(0.4, step)
	is_equal(angler.phase, &"wait", "the bobber floats")
	is_equal(heard, ["ring 0.65", "ring 0.35"], "it landed")
	is_true(angler.bobber_at.distance_to(Vector3(0, 0, 5)) < 0.2, "where it was thrown")
	is_true(animal.fishing != null and animal.fishing.has_left and animal.fishing.has_right, "both paws are on the rod")
	_go(4.1, step)
	is_true(angler.nibbles > 0, "something nibbles within 4 s")
	heard.clear()
	angler.bite()
	_go(1.3, step)
	is_equal(angler.phase, &"bite", "it bites for 1.4 s")
	_go(0.2, step)
	is_equal(angler.phase, &"wait", "and is gone then")
	heard.clear()
	angler.bite()
	angler.reel({ kind = "minnow", size = 8, style = 3 })
	_go(0.5, step)
	is_equal(angler.phase, &"pull", "it comes out of the water")
	is_equal(heard, ["splash 0.35", "splash 0.70"], "a bite and a pull are heard")
	_go(0.75, step)
	is_equal(angler.phase, &"carry", "and is held up")
	is_true(angler.carried != null and "shows minnow" in heard, "for everyone to see")
	angler.release(Vector2(0, 5))
	_go(0.4, step)
	is_equal(angler.phase, &"", "it was tossed back")
	_go(1.0, step)
	is_equal(heard[-1], "splash 0.55", "and fell into the water")
	is_true(animal.fishing == null, "the rod is away")
	animal.free()
	angler.free()

# What fries comes bit by bit, more and more of it until it's on fire, and never two in one frame
func _fry() -> void:
	const LONGEST := 9.0
	var quarters: Array[int] = []
	var before := 0
	for i in 5:
		var begins := before
		for frame in int(0.4 * LONGEST / STEP):
			var fried := Cooking.fried_at(i * 0.4 + frame * STEP / LONGEST)
			is_true(fried == before or fried == before + 1, "%d bits, and then %d" % [before, fried])
			before = fried
		quarters.append(before - begins)
	for i in range(1, 4): is_true(quarters[i] > quarters[i - 1], "more and more of it: %s" % [quarters])
	is_equal(Cooking.fried_at(9.0), Cooking.fried_at(Cooking.STAGE_STARTS.burning), "nothing fries that's on fire")

func _cook() -> void:
	var animal := _animal()
	var state := Animal.State.new()
	var skewer := Skewer.new(animal)
	world.add_child(skewer)
	var all: Array[Animal] = [animal]
	var step := func() -> void:
		animal.update(state, STEP)
		skewer.update(STEP, now * 1000.0, false, all)
	var began := now * 1000.0
	skewer.take({ food = "marshmallow", since = began, taken = null })
	is_true(skewer.food == null, "nothing to take off before the stick is out")
	_go(3.0, step)
	is_true(skewer.food != null, "it's over the fire")
	is_true(Vector2(skewer.at.x, skewer.at.z - 1.3).length() < 0.4, "close to its middle")
	is_equal(skewer.stage, &"raw", "3 s of 9")
	_go(6.0, step)
	is_equal(skewer.stage, &"golden", "9 s of 9")
	is_true(skewer.fried > 0, "it has fried by then")
	_go(8.0, step)
	is_true(skewer.stage == &"burning" and skewer.charred, "17 s of 9")
	skewer.take({ food = "marshmallow", since = began, taken = began + 9000.0 })
	_go(1.0, step)
	is_true(skewer.stage == &"golden" and skewer.offers and not skewer.charred, "taken off when it was golden")
	skewer.eat()
	_go(0.75, step)
	is_equal([skewer.bites, skewer.chews], [1, 0], "the first bite after 0.7 s")
	_go(2.0, step)
	is_equal([skewer.bites, skewer.chews], [2, 5], "two bites and five chews after 2.75 s")
	_go(1.8, step)
	is_true(not animal.snacking.has_right and skewer.sticks == 1, "the stick is dropped before 4.55 s, and lands")
	_go(1.0, step)
	is_equal(skewer.phase, &"", "all of it is over after 5.5 s")
	_go(14.0, step)
	is_true(DroppedStick.lying.all(func(one: DroppedStick) -> bool: return one.is_queued_for_deletion()), "sticks are gone after a while")
	animal.free()
	skewer.free()

func _hand_over() -> void:
	var from := _animal()
	var to := _animal(Vector3(0.9, 0.3, 0.3))
	to.rotation.y = -PI / 2
	var state := Animal.State.new()
	var gives := Skewer.new(from)
	var gets := Skewer.new(to)
	world.add_child(gives)
	world.add_child(gets)
	var step := func() -> void:
		for animal in [from, to]: animal.update(state, STEP)
		for one in [gives, gets]: one.update(STEP, now * 1000.0)
	var snack := { food = "bread", since = 0.0, taken = 15000.0 }
	gives.take(snack, true)
	_go(0.5, step)
	gives.give(gets)
	gets.get_from(snack, gives)
	_go(0.7, step)
	is_equal([gives.phase, gets.phase], [&"give", &"get"], "they reach for each other")
	is_true(gives.bond == gets and gives.bond_gave and gets.bond == gives and not gets.bond_gave, "and know with whom")
	var before := gives.at
	_go(0.2, step)
	is_equal([gives.phase, gets.phase], [&"", &"hold"], "it changes paws after 0.8 s")
	is_true(gets.at.distance_to(before) < 0.35, "right where it was")
	gets.eat()
	gives.take(snack, true)
	gives.give(gets)
	_go(1.4, step)
	is_equal(gives.phase, &"", "whoever doesn't get rid of it stops")
	for one: Node in [gives, gets, from, to]: one.free()

func _throw() -> void:
	var me := Avatar.new(look)
	var other := Avatar.new(look)
	var everyone := { me = me, other = other }
	for one: Avatar in everyone.values(): world.add_child(one)
	me.place(Pose.at(Vector3(0, 0.3, 0)))
	other.place(Pose.at(Vector3(0, 0.3, 6)))
	var snowballs := Snowballs.new()
	world.add_child(snowballs)
	heard.clear()
	snowballs.thrown.connect(func(_at: Vector3) -> void: heard.append("thrown"))
	snowballs.hit.connect(func(to: String) -> void: heard.append("hit " + to))
	snowballs.landed.connect(func(_at: Vector3, on: StringName, _way: Vector3) -> void: heard.append("landed " + on))
	var step := func() -> void:
		me.thrower.update(STEP)
		snowballs.update(STEP, "me", everyone)
	me.thrower.scoop()
	_go(0.55, step)
	is_true(not me.thrower.is_ready, "it takes 0.6 s to make one")
	_go(0.1, step)
	is_true(me.thrower.is_ready, "and then there is one")
	var from := Snowballs.paw_of(me.at(), 0.0)
	var aimed := Snowballs.aim(from, 0.1, 0.3, [other])
	is_true(aimed.target == other.pose, "it helps to aim at someone")
	is_true(Snowballs.aim(from, 1.5, 0.3, [other]).target == null, "but not at whoever is somewhere else")
	is_true(SnowballRules.can_throw(from, aimed.velocity, me.at()), "the server lets them throw it like that")
	snowballs.preview({ from = from }.merged(aimed))
	me.thrower.throw(0.0)
	snowballs.add("me", from, aimed.velocity)
	_go(0.1, step)
	is_equal(heard, [], "it's still in the paw")
	_go(1.2, step)
	is_equal(heard, ["thrown", "hit other"], "it hits them")
	is_equal(me.thrower.phase, &"", "the paw is free again")
	heard.clear()
	# Someone else's flies on until the server says whom it hit
	snowballs.add("other", from, aimed.velocity)
	_go(0.4, step)
	is_true(snowballs.end("other").z > 5, "the way it went")
	is_equal(snowballs.end("other"), Vector3.ZERO, "only once")
	snowballs.add("other", from, Vector3(6, 3, 0))
	_go(2.0, step)
	is_equal(heard, ["thrown", "thrown", "landed solid"], "on the ground")
	heard.clear()
	snowballs.add("other", Vector3(19, 1.2, 0), Vector3(6, 3, 0))
	_go(2.0, step)
	is_equal(heard, ["thrown", "landed water"], "in the sea")
	var skips: Array[float] = []
	snowballs.coming.connect(func(_closest: Vector3, _from: Vector3, skip: float) -> void: skips.append(skip))
	snowballs.add("other", Vector3(1, 1.2, -9), Vector3(0, 6, 9))
	_go(2.0, step)
	is_true(skips.size() == 1 and skips[0] < 0.05, "someone else's is heard once as it comes closer")
	snowballs.add("other", Vector3(1, 1.2, -4), Vector3(0, 2, 16))
	_go(2.0, step)
	is_true(skips.size() == 2 and skips[1] > 0.05, "from its middle on if it's there sooner")
	snowballs.add("other", Vector3(1, 1.2, 2), Vector3(0, 2, 10))
	snowballs.add("me", Vector3(1, 1.2, -9), Vector3(0, 6, 9))
	_go(2.0, step)
	is_equal(skips.size(), 2, "but not one that flies away, or their own")
	for one: Node in [snowballs, me, other]: one.free()
