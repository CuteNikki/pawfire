extends "res://tests/checks.gd"
# Arms keep their length: with everything there is to do, one thing right after the other, for all animals, with and without hats and clothes.
# And so does a short sleeve, however an arm is bent.

# Seen from the shoulder over the elbow to the middle of the paw, in metres, where an arm at rest has 0.2
const LONGEST := 0.26
# Moments are this far apart, in seconds, and this is how long each thing takes until the next
const STEP := 1.0 / 20
const LASTS := 2.6
const JOINTS := 4
# How long a short sleeve is, how much longer or shorter it gets, and how high on an arm it's measured, in metres
const SLEEVE_ENDS := 0.1
const SLEEVE_CHANGES := 0.014
const SLEEVE_STEP := 0.02
# In the skin of an animal
const LEFT_ARM: Array[int] = [2, 14, 15, 16, 20]
const HATS: Array[String] = ["none", "straw", "none", "witch", "beanie", "none", "mushroom"]
const CLOTHES: Array[String] = ["none", "shirt", "sweater", "none", "raincoat", "overalls"]

# What's wrong already, or there'd be one for each animal
var _named := {}

func run() -> void:
	var sets := EveryWay.sets()
	var count := 0
	for species: String in Looks.SPECIES:
		var before: EveryWay = null
		for named: StringName in sets: for style in Poses.ways_of(named).size():
			count += 1
			# The same animal goes on with the next, if that's possible from there
			if count % 4 == 0 or not before:
				if before: before.animal.free()
				before = EveryWay.new({ species = species, hat = HATS[count % HATS.size()], clothes = CLOTHES[count % CLOTHES.size()], neck = "none" })
			else: before.again()
			_look_at(before.does(named, style), species)
		before.animal.free()
		for manner in EveryWay.MANNERS: for at in EveryWay.spots():
			var one := EveryWay.new({ species = species })
			_look_at(one.does(&"idle", 0).reacts(manner, at), species)
			one.animal.free()
		for kind: StringName in [&"idle", &"sit", &"lie", &"lieBack"]: for way: Callable in Thinking.WAYS[kind]:
			var one := EveryWay.new({ species = species })
			_look_at(one.does(kind, 0).thinks(way), species)
			one.animal.free()
	_sleeves()

func _look_at(one: EveryWay, species: String) -> void:
	var longest := 0.0
	for i in int(LASTS / STEP):
		one.step(i, STEP)
		for is_left: bool in [true, false]: longest = maxf(longest, ArmSpots.length(one.animal, is_left))
	if longest > LONGEST and one.title in _named: return
	if longest > LONGEST: _named[one.title] = true
	is_true(longest <= LONGEST, "%s: an arm of a %s is %.1f cm long" % [one.title, species, longest * 100.0])

# Down the middle of what's drawn
func _sleeves() -> void:
	var part: CharacterPart = load("res://made/characters/clothes-shirt-0.res")
	for named: StringName in EveryWay.sets(): for style in EveryWay.styles(named):
		var one := EveryWay.new({ species = "cat", clothes = "shirt" }).does(named, style)
		var shortest := INF
		var longest := 0.0
		for i in int(one.lasts / STEP):
			one.step(i, STEP)
			if i % 6: continue
			var long := _sleeve(one.animal, part)
			shortest = minf(shortest, long)
			longest = maxf(longest, long)
		var rests := _sleeve_at_rest(part)
		is_true(longest - rests < SLEEVE_CHANGES and rests - shortest < SLEEVE_CHANGES, "%s: a sleeve is %.1f to %.1f cm long instead of %.1f" % [one.title, shortest * 100.0, longest * 100.0, rests * 100.0])
		one.animal.free()

var _rings: Array[Array] = []

# The corners of the sleeve in rings, from the shoulder down
func _rings_of(part: CharacterPart) -> Array[Array]:
	if _rings: return _rings
	for i in roundi(SLEEVE_ENDS / SLEEVE_STEP): _rings.append([])
	for i in part.positions.size():
		if part.joints[i * JOINTS] not in LEFT_ARM: continue
		var at := roundi(-part.positions[i].y / SLEEVE_STEP)
		if at >= 0 and at < _rings.size(): _rings[at].append(i)
	return _rings

func _sleeve_at_rest(part: CharacterPart) -> float:
	var long := 0.0
	var rings := _rings_of(part)
	for i in range(1, rings.size()): long += _middle(rings[i - 1], func(corner: int) -> Vector3: return part.positions[corner]).distance_to(_middle(rings[i], func(corner: int) -> Vector3: return part.positions[corner]))
	return long

func _sleeve(animal: Animal, part: CharacterPart) -> float:
	var bones := animal.figure.skeleton
	var turned: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count(): turned.append(bones.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	var place := func(corner: int) -> Vector3:
		var at := Vector3.ZERO
		for k in range(corner * JOINTS, (corner + 1) * JOINTS): at += turned[part.joints[k]] * part.positions[corner] * part.weights[k]
		return at
	var long := 0.0
	var last := Vector3.INF
	for ring in _rings_of(part):
		var middle := _middle(ring, place)
		if last != Vector3.INF: long += last.distance_to(middle)
		last = middle
	return long

static func _middle(ring: Array, place: Callable) -> Vector3:
	var sum := Vector3.ZERO
	for corner: int in ring: sum += place.call(corner)
	return sum / ring.size()
