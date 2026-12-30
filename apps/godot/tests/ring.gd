extends "res://tests/checks.gd"
# Whoever wears a swim ring has no paw, arm, leg or tail in it, with everything that can be done with it on, in all clothes: measured at the
# corners of what's drawn

const JOINTS := 4
# The simplest shapes are as wide as the others, and quicker to go through
const LEVEL := 2
# Every so many frames it's looked at
const EVERY := 4
# How long it takes to get into it, in seconds
const BEGINS := 0.6
# How far something may be in there, in metres: air and cloth give way a little
const PAW_IN := 0.006
const ARM_IN := 0.015
const LEG_IN := 0.017
const TAIL_IN := 0.012
# The furthest a paw gets in a frame, in metres
const JUMP := 0.09
# What the joints of the shapes belong to, by where they are in the skin of an animal
const LIMBS: Dictionary[String, Array] = { "left arm": [2, 14, 15, 16, 20], "right arm": [3, 17, 18, 19, 21], "left leg": [4], "right leg": [5], "tail": [7, 8, 9, 10] }
# From here on it's the paw, down an arm in metres
const PAW_FROM := -0.15
const ARMS: Array[String] = ["left arm", "right arm"]
# With a swim ring, and in water: how fast
const PLACES: Dictionary[String, float] = { "on land": -1.0, "treading water": 0.0, "swimming": 2.0 }
const DEEP := 0.6
# Nobody has a ring on in the air
const NOT_HERE: Array[StringName] = [&"hover", &"fly", &"soar"]
const CLOTHES: Array[String] = ["none", "sweater", "raincoat"]

class Skinned:
	var at := Vector3.ZERO
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()

# Corners by part, for each of the clothes
var _corners: Dictionary[String, Dictionary] = {}
# The deepest of all, by clothes and limb
var _deepest: Dictionary[String, float] = {}

func run() -> void:
	for clothes in CLOTHES:
		_corners[clothes] = _corners_of(clothes)
		for named: StringName in EveryWay.sets():
			if named in NOT_HERE: continue
			for style in EveryWay.styles(named):
				_look_at(_someone(clothes).does(named, style), clothes, "on land")
				var is_calm := named == &"idle" or named == &"sit"
				if (" " not in named and named not in [&"walk", &"run", &"jump", &"fall"] and not is_calm) or (is_calm and style == 0): _look_at(_someone(clothes).does(named, style), clothes, "treading water")
		for emote: StringName in [&"idle", &"sit"]: for manner in EveryWay.MANNERS: for at in EveryWay.spots():
			_look_at(_someone(clothes).does(emote, 0).reacts(manner, at), clothes, "on land")
		_look_at(_someone(clothes).does(&"idle", 0), clothes, "swimming")
		for kind: StringName in [&"idle", &"sit", &"swim", &"swim still", &"lie", &"lieBack"]: for way: Callable in Thinking.WAYS[kind]:
			var action := &"idle" if kind == &"idle" or kind.begins_with("swim") else kind
			_look_at(_someone(clothes).does(action, 0).thinks(way), clothes, "treading water" if kind.begins_with("swim") else "on land")
		for held: Array in [[&"lamp"], [&"rod"], [&"stick"], [&"ball"], [&"lamp", &"rod"]]: for place in PLACES:
			var one := _someone(clothes).does(&"idle", 0)
			for what: StringName in held: one.holds(what)
			one.title = "holds %s" % " and ".join(held)
			_look_at(one, clothes, place)
	for what in _deepest: print("  %s: %.1f cm at most" % [what, _deepest[what] * 100.0])

func _someone(clothes: String) -> EveryWay:
	var one := EveryWay.new({ species = "cat", clothes = clothes, neck = "none" })
	one.animal.has_floatie = true
	# It's blown up already, and the tail is out of its way
	one.animal._ring = 1.0
	one.animal._tail.under = 1.0
	return one

func _look_at(one: EveryWay, clothes: String, place: String) -> void:
	var animal := one.animal
	if PLACES[place] >= 0.0:
		one.state.floating = true
		one.state.depth = DEEP
		one.state.speed = PLACES[place]
	var deepest: Dictionary[String, float] = {}
	var jump := 0.0
	var before := {}
	for i in int(one.lasts / EveryWay.FRAME):
		one.step(i)
		for is_left: bool in [true, false]:
			var paw := ArmSpots.paw(animal, is_left)
			if is_left in before and i * EveryWay.FRAME > BEGINS: jump = maxf(jump, paw.distance_to(before[is_left]))
			before[is_left] = paw
		if i % EVERY == 0: _measure(animal, _corners[clothes], deepest)
	var which := "%s, %s, %s" % [one.title, clothes, place]
	for what in deepest:
		var most := PAW_IN if what.ends_with("paw") else (ARM_IN if what in ARMS else (TAIL_IN if what == "tail" else LEG_IN))
		is_true(deepest[what] <= most, "%s: the %s is %.1f cm in the ring" % [which, what, deepest[what] * 100.0])
		var all := "%s, %s" % [clothes, what]
		_deepest[all] = maxf(_deepest.get(all, 0.0), deepest[what])
	is_true(jump <= JUMP, "%s: a paw gets %.1f cm in a frame" % [which, jump * 100.0])
	animal.free()

func _measure(animal: Animal, corners: Dictionary, deepest: Dictionary[String, float]) -> void:
	var bones := animal.figure.skeleton
	var back := (animal._floatie.transform.affine_inverse()) * bones.transform
	var turned: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count(): turned.append(back * bones.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	for what: String in corners:
		var most: float = deepest.get(what, 0.0)
		for corner: Skinned in corners[what]:
			var at := Vector3.ZERO
			for k in corner.joints.size(): at += turned[corner.joints[k]] * corner.at * corner.weights[k]
			if absf(at.y) < SwimRing.THICKNESS: most = maxf(most, SwimRing.THICKNESS - Vector2(Vector2(at.x, at.z).length() - SwimRing.RADIUS, at.y).length())
		deepest[what] = most

# Of all that's drawn, but only what's seen: not what is under cloth
static func _corners_of(clothes: String) -> Dictionary:
	var files := ["cat-body"] if clothes == "none" else ["cat-body", "clothes-" + clothes]
	var found := {}
	for file: String in files:
		var part: CharacterPart = load("res://made/characters/%s-%d.res" % [file, LEVEL])
		var seen := Array(range(part.positions.size()))
		if clothes in part.under_corners:
			seen = []
			var ends: PackedInt32Array = part.under_corners[clothes]
			for i in range(0, ends.size(), 2): seen.append_array(range(ends[i], ends[i + 1]))
		for i: int in seen:
			var first := part.joints[i * JOINTS]
			for limb in LIMBS:
				if first not in LIMBS[limb]: continue
				var corner := Skinned.new()
				corner.at = part.positions[i]
				for k in JOINTS:
					if part.weights[i * JOINTS + k] < 0.01: continue
					corner.joints.append(part.joints[i * JOINTS + k])
					corner.weights.append(part.weights[i * JOINTS + k])
				var is_paw := limb in ARMS and corner.at.y < PAW_FROM
				var what := limb.replace("arm", "paw") if is_paw else limb
				if what not in found: found[what] = []
				found[what].append(corner)
	return found
