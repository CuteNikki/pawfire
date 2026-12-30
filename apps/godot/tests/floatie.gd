extends "res://tests/checks.gd"
# Someone who puts on a floatie or takes it off: nothing about them jumps to another place because of that

# How much further something may get in a frame than in the one before, in metres: a jump is there in one frame and still in the next
const MOST := 0.045
const BEFORE := 90
# Long enough to be blown up, or gone, and for the tail to be where it goes
const AFTER := 70
const NAMES := { 8: "tail", 10: "end of the tail", Bones.HEAD: "head", Bones.LEFT_ARM: "left arm", 13: "left paw", 15: "right paw", 16: "left elbow", 17: "right elbow", Bones.LEFT_FOOT: "left foot" }

func run() -> void:
	_lets_light_through()
	var most := {}
	for species: String in ["raccoon", "cat", "monkey", "fox", "bunny", "bear"]:
		for named: StringName in [&"idle", &"walk", &"run", &"sit", &"idle lamp", &"idle rod", &"dance", &"wave", &"crouch"]:
			var one := EveryWay.new({ species = species, back = "none" }).does(named, 0)
			for i in BEFORE: one.step(i)
			var last := _spots(one.animal)
			var before := last
			for turn in 2:
				for i in AFTER:
					if i == 0: one.animal.has_floatie = turn == 0
					one.step(BEFORE + turn * AFTER + i)
					var now := _spots(one.animal)
					for bone: int in NAMES:
						# Those of someone who runs are stopped by the ground
						if bone == Bones.LEFT_FOOT and named == &"run": continue
						var went: float = (now[bone] - last[bone] * 2.0 + before[bone]).length()
						var what := "%s %s: %s" % [["on", "off"][turn], named, NAMES[bone]]
						if went > most.get(what, [0.0])[0]: most[what] = [went, species, i]
					before = last
					last = now
			one.animal.free()
	for what: String in most: is_true(most[what][0] < MOST, "%s jumps %.1f cm (%s, frame %d)" % [what, most[what][0] * 100, most[what][1], most[what][2]])
	var all := most.keys()
	all.sort_custom(func(a: String, b: String) -> bool: return most[a][0] > most[b][0])
	print("most: %.1f cm, %s" % [most[all[0]][0] * 100, all[0]])

func _spots(animal: Animal) -> Dictionary:
	var found := {}
	for bone: int in NAMES: found[bone] = (animal.figure.skeleton.get_bone_global_pose(bone)).origin
	return found

# The lantern of whoever wears one is so close to it that its shadow would be all around them. That of anyone else isn't.
func _lets_light_through() -> void:
	for lamp_first: bool in [true, false]:
		var one := Animal.new(Looks.random_look(PawRandom.new(4).next))
		root.add_child(one)
		if lamp_first: one.has_lamp = true
		one.has_floatie = true
		one.has_lamp = true
		is_equal(one._floatie.layers, Lamps.SHINES_THROUGH, "a ring with a lantern")
		is_true(one._floatie.layers & Lamps.LIGHTS != 0, "has its light on it")
		one.has_lamp = false
		is_equal(one._floatie.layers, 1, "a ring without one")
		one.free()
