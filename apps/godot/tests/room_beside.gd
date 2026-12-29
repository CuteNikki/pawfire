extends "res://tests/checks.gd"
# Food on a stick and a fish on a rod stay out of the face of whoever stands or sits beside their owner, wherever that is, and get out of it
# without a jump when somebody walks up

const FRAME := 1.0 / 60
const SIDES := 12
const FROM := 2.4
const WALKS := 1.6
# How long they stand there until nothing moves anymore, in seconds
const SETTLES := 1.5
# How many frames it may take to get it into the paw
const STARTS := 30
# How close to a head the middle of it may be, in metres: in the ones of real people it was 0.3 deep in there
const TOUCHES := 0.03
# How far it gets in a frame at most, in metres: less than 5 m/s
const JUMPS := 0.08
# At how many of all places there may be no room, or somebody just moves their head: without this it was a tenth of them
const FEW := 0.015

var world := Node3D.new()
var owner_: Animal
var friend: Animal
var state := Animal.State.new()
var sits := Animal.State.new()
var now := 0.0
var all_tried: Dictionary[String, int] = {}
var all_touched: Dictionary[String, int] = {}

func run() -> void:
	Here.land = FlatLand.new(0.3, Vector2(0.0, 30.0), 60.0)
	root.add_child(world)
	for hat: String in ["none", "witch"]:
		var species := "fox" if hat == "none" else "bunny"
		owner_ = _animal({ species = "deer", hat = hat })
		friend = _animal({ species = species, hat = hat })
		for how: Array in [[&"", &""], [&"sit", &"sit"], [&"", &"sit"], [&"sit", &""]]:
			_with_food(how, "%s with %s, %s" % [species, hat, how])
			_with_fish(how, "%s with %s, %s" % [species, hat, how])
		owner_.free()
		friend.free()
	print("  tried: %s, in someone: %s" % [all_tried, all_touched])
	for thing in all_tried: is_true(all_touched[thing] <= all_tried[thing] * FEW, "%s is in someone at %d of %d places" % [thing, all_touched[thing], all_tried[thing]])
	_costs_nothing()

func _animal(look: Dictionary) -> Animal:
	var one := Animal.new(Looks.random_look(PawRandom.new(4).next).merged(look, true))
	one.position.y = 0.3
	world.add_child(one)
	return one

func _with_food(how: Array, what: String) -> void:
	var skewer := Skewer.new(owner_)
	world.add_child(skewer)
	skewer.take({ food = "marshmallow", since = -20000.0, taken = 0.0 }, true)
	_from_all_sides(how, what + ", food", func(all: Array[Animal]) -> void: skewer.update(FRAME, now, false, all), func() -> Array[Vector3]: return [skewer.at])
	skewer.free()

func _with_fish(how: Array, what: String) -> void:
	var angler := Angler.new(owner_)
	world.add_child(angler)
	angler.carry({ kind = "perch", size = 28, style = 1 })
	_from_all_sides(how, what + ", fish", func(all: Array[Animal]) -> void: angler.update(FRAME, false, all), func() -> Array[Vector3]: return [angler._prize.global_position, angler._tip()])
	angler.free()

func _from_all_sides(how: Array, what: String, hold: Callable, spots: Callable) -> void:
	var tried := 0
	var touched := 0
	var before: Array[Vector3] = []
	var jump := 0.0
	if how[0]: owner_.play(how[0], null, "", 0)
	else: owner_.stop_looping()
	if how[1]: friend.play(how[1], null, "", 0)
	else: friend.stop_looping()
	for far: float in [0.6, 0.8, 1.1]: for side in SIDES:
		var way := Vector3(sin(side * TAU / SIDES), 0.0, cos(side * TAU / SIDES))
		friend.position = Vector3(0, 0.3, 0) + way * FROM
		friend.rotation.y = atan2(-way.x, -way.z)
		for i in int((FROM / WALKS + SETTLES) / FRAME):
			now += FRAME * 1000.0
			friend.position = Vector3(0, 0.3, 0) + way * maxf(far, FROM - i * FRAME * WALKS)
			owner_.update(state, FRAME)
			friend.update(state, FRAME)
			hold.call([owner_, friend] as Array[Animal])
			var at: Array[Vector3] = spots.call()
			# Until then it gets into the paw
			if i > STARTS: for k in at.size(): jump = maxf(jump, before[k].distance_to(at[k]))
			before = at
		tried += 1
		var room := INF
		for spot in before: room = minf(room, minf(friend.distance_to_spot(spot), owner_.distance_to_spot(spot)))
		if room < TOUCHES: touched += 1
		before = []
	var thing := what.get_slice(", ", what.get_slice_count(", ") - 1)
	all_tried[thing] = all_tried.get(thing, 0) + tried
	all_touched[thing] = all_touched.get(thing, 0) + touched
	is_true(jump < JUMPS, "%s: it gets %.3f m in a frame" % [what, jump])

# With nobody beside them it's held as ever
func _costs_nothing() -> void:
	owner_ = _animal({ hat = "none" })
	friend = _animal({ hat = "none" })
	friend.position.x = 3.0
	var room := RoomBeside.new()
	var asked := [0]
	for i in 60: room.look(FRAME, owner_, [owner_, friend] as Array[Animal], 3, func(_way: int) -> PackedVector3Array:
		asked[0] += 1
		return PackedVector3Array())
	is_equal([room.way, asked[0]], [0, 0], "nothing is worked out with nobody near")
