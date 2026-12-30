extends "res://tests/checks.gd"
# Whoever crouches, sneaks or is on all fours: nothing of them is in the ground, level or not, paws are down on it and stay where they are
# while the body goes over them, and it's never sudden how they get down and up

const FRAME := 1.0 / 60
const SETTLED := 90
const SPECIES: Array[String] = ["cat", "bunny", "deer", "axolotl", "mouse", "bear"]
const CLOTHES: Array[String] = ["none", "pinafore", "raincoat", "robe"]
const HEMS: Array[String] = ["pinafore", "raincoat", "robe"]
# As height for each metre to the left and ahead
const CLIMBS: Array[Vector2] = [Vector2.ZERO, Vector2(0, 0.5), Vector2(0, -0.5), Vector2(0.5, 0)]
# How far any of it may be in the ground, and paws may be in it or off it while they're down, in metres
const DEEP := 0.025
const PAW_DEEP := 0.015
const PAW_OFF := 0.02
# How often each of them is looked at with all its corners, and every how many frames
const LOOKS := 8
const EVERY := 13
# How fast a paw may slide while it's down, in m/s, and for how long after touching the ground it doesn't count, in frames
const SLIDES := 0.35
const OFTEN := 240
const TOUCHES := 12
# Paws roll over the ground, and their middle goes up and down by this much on the way, in metres
const DOWN := 0.016

func run() -> void:
	var n := 0
	for named: StringName in Sneaks.SETS: for style in EveryWay.styles(named): for climb in CLIMBS:
		n += 1
		_in_nothing(named, style, climb, { species = SPECIES[n % SPECIES.size()], clothes = CLOTHES[(n + n / CLIMBS.size()) % CLOTHES.size()] })
	for style in EveryWay.styles(&"crawl"): _paws_stay(style)

static func _someone(named: StringName, style: int, climb: Vector2, wears: Dictionary) -> EveryWay:
	var one := EveryWay.new({ back = "none" }.merged(wears, true)).does(named, style)
	one.state.ground = Vector3(-climb.x, 1.0, -climb.y).normalized()
	return one

# Where all of its corners are, and which part each of them mostly goes with
static func _corners(animal: Animal) -> Array[Array]:
	var arrays := CharacterShapes.take(CharacterShapes.key_of(animal.look, 0), true).surface_get_arrays(0)
	var bones: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count(): bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var corners: Array[Array] = []
	for i in places.size():
		var at := Vector3.ZERO
		var most := 0.0
		var bone := 0
		for k in 4:
			var weight := weights[i * 4 + k]
			if not weight: continue
			at += bones[joints[i * 4 + k]] * places[i] * weight
			if weight <= most: continue
			most = weight
			bone = animal.figure.skin.get_bind_bone(joints[i * 4 + k])
		corners.append([at, bone])
	return corners

func _in_nothing(named: StringName, style: int, climb: Vector2, wears: Dictionary) -> void:
	var one := _someone(named, style, climb, wears)
	var lowest: Dictionary[String, float] = {}
	var off := 0.0
	for i in SETTLED + LOOKS * EVERY:
		one.step(i)
		if i < SETTLED or i % EVERY: continue
		var now: Dictionary[String, float] = {}
		for corner in _corners(one.animal):
			var at: Vector3 = corner[0]
			var part := one.animal.figure.skeleton.get_bone_name(corner[1])
			now[part] = minf(now.get(part, INF), (at.y - climb.x * at.x - climb.y * at.z) / sqrt(1.0 + climb.length_squared()))
		var paws := INF
		for part in now:
			lowest[part] = minf(lowest.get(part, INF), now[part])
			if _is_paw(part): paws = minf(paws, now[part])
		off = maxf(off, paws)
	for part in lowest:
		# Hems are moved out of the ground where they're drawn
		if part == "hips" and wears.clothes in HEMS: continue
		var deepest := PAW_DEEP if _is_paw(part) else DEEP
		is_true(lowest[part] > -deepest, "%s in %s on %s: %s is %.1f cm in the ground" % [one.title, wears, climb, part, -lowest[part] * 100.0])
	if one.state.low == Sneaks.CRAWLS: is_true(off < PAW_OFF, "%s in %s on %s: both paws are %.1f cm off the ground" % [one.title, wears, climb, off * 100.0])
	one.animal.free()

static func _is_paw(part: String) -> bool: return part.to_lower().contains("paw") or part.to_lower().contains("arm")

func _paws_stay(style: int) -> void:
	var one := _someone(&"crawl", style, Vector2.ZERO, {})
	for i in SETTLED: one.step(i)
	var animal := one.animal
	var slides := 0.0
	var downs := 0
	for is_left: bool in [true, false]:
		var was := Vector3.ZERO
		var low := INF
		var fast := PackedFloat64Array()
		for i in OFTEN * 4:
			animal.position.z += one.state.speed / OFTEN
			animal.update(one.state, 1.0 / OFTEN)
			var at := animal.position + animal.trunk.chest * ArmSpots.paw(animal, is_left)
			low = minf(low, at.y)
			if i > OFTEN * 2 and at.y < low + DOWN and at.distance_to(was) < 1.0: fast.append(Vector2(at.x - was.x, at.z - was.z).length() * OFTEN)
			else:
				for k in range(TOUCHES, fast.size() - TOUCHES):
					downs += 1
					slides = maxf(slides, fast[k])
				fast.clear()
			was = at
	is_true(downs > OFTEN / 2, "%s: paws are hardly ever down: %d" % [one.title, downs])
	is_true(slides < SLIDES, "%s: a paw slides at %.2f m/s" % [one.title, slides])
	animal.free()
