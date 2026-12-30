extends "res://tests/checks.gd"
# Nobody is pressed flat or stretched by what they do: bodies give a little, and the rest is up to legs, backs and arms. Heads give
# less than half of that.

# How much of its height anybody can lose or gain
const GIVES := 0.08
const HEAD_GIVES := 0.04
# And in and after jumps
const GIVES_JUMPING := 0.125
const HEAD_GIVES_JUMPING := 0.058
const JUMPS: Array[float] = [0.3, 0.45, 0.7, 1.0, 1.5]
const PEOPLE := 16
const BATH := 0.6
const DRIES := 9.0
# How far the head of somebody new may be from where it goes when they stand, in metres
const NEAR := 0.03

func run() -> void:
	# Little pictures are taken before anybody moves
	var new := Animal.new(Looks.random_look())
	is_true(absf(new.bone_place(Bones.HEAD).origin.y - Animal.head_height()) < NEAR, "somebody new has their head on their shoulders")
	var arm := new.bone_place(Bones.LEFT_ARM)
	new.set_look(new.look.merged({ species = "fox" if new.look.species != "fox" else "bear" }, true))
	is_true(new.bone_place(Bones.LEFT_ARM).is_equal_approx(arm), "and their arms beside them as another animal")
	new.free()
	for named: StringName in EveryWay.sets(): for style in EveryWay.styles(named):
		var one := EveryWay.new({}).does(named, style)
		_watch(one.title, one.animal, one.state, one.lasts)
	for action: StringName in [&"idle", &"sit", &"walk"]: for manner in EveryWay.MANNERS + [&""]:
		var one := EveryWay.new({}).does(action, 0).reacts(manner, EveryWay.spots()[0])
		_watch(one.title, one.animal, one.state, one.lasts)
	for air in JUMPS: for i in PEOPLE: _lands(air, i)
	for i in PEOPLE: _shakes(i)
	for way: float in [-1.0, 0.0, 1.0]: _throws(way)
	var floats := EveryWay.new({}).does(&"idle", 0)
	floats.animal.has_floatie = true
	_watch("puts on a swim ring", floats.animal, floats.state, 2.0)

func _watch(named: String, animal: Animal, state: Animal.State, seconds: float, change := Callable(), gives := GIVES, head_gives := HEAD_GIVES) -> void:
	var least := 1.0
	var most := 1.0
	var head := 0.0
	for i in ceili(seconds / EveryWay.FRAME):
		if change: change.call(i * EveryWay.FRAME)
		if animal.notice: animal.notice.time = i * EveryWay.FRAME
		animal.update(state, EveryWay.FRAME)
		least = minf(least, animal.trunk.hips_size.y)
		most = maxf(most, animal.trunk.hips_size.y)
		head = maxf(head, _bent(animal.figure.skeleton.get_bone_global_pose(Bones.HEAD).basis))
	is_true(least >= 1.0 - gives and most <= 1.0 + gives, "%s: %.0f%% to %.0f%% of its height" % [named, least * 100.0, most * 100.0])
	is_true(head <= head_gives, "%s: its head is %.1f%% out of shape" % [named, head * 100.0])
	animal.free()

# How far from its real shape something is: its sides longer or shorter, or no longer square to each other
func _bent(basis: Basis) -> float:
	var sides := [basis.x, basis.y, basis.z]
	var bent := 0.0
	for i in 3:
		var side: Vector3 = sides[i]
		var next: Vector3 = sides[(i + 1) % 3]
		bent = maxf(bent, maxf(absf(side.length() - 1.0), absf(side.normalized().dot(next.normalized()))))
	return bent

func _lands(air: float, who: int) -> void:
	var one := EveryWay.new({}).does(&"idle", 0)
	one.animal.set_who("jumps %d" % who)
	_watch("%d lands after %.2f s" % [who, air], one.animal, one.state, air + 1.5, func(time: float) -> void:
		one.state.grounded = time >= air
		one.state.above = 0.0 if one.state.grounded else 1.0, GIVES_JUMPING, HEAD_GIVES_JUMPING)

func _shakes(who: int) -> void:
	var one := EveryWay.new({}).does(&"idle", 0)
	one.animal.set_who("bathes %d" % who)
	_watch("%d shakes off water" % who, one.animal, one.state, DRIES, func(time: float) -> void: one.state.depth = BATH if time < 1.0 else 0.0)

func _throws(way: float) -> void:
	var one := EveryWay.new({}).does(&"idle", 0)
	var snowing := Snowing.new()
	snowing.way = way
	one.animal.snowing = snowing
	_watch("throws a snowball", one.animal, one.state, SnowballRules.SCOOP + 1.5, func(time: float) -> void:
		snowing.phase = &"scoop" if time < SnowballRules.SCOOP else &"throw"
		snowing.time = time if snowing.phase == &"scoop" else time - SnowballRules.SCOOP)
