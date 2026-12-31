extends "res://tests/checks.gd"
# How large tents, shelters and trees are is written down in more than one place, as shaders can't ask for it. Whoever makes a roof wider in
# only one of them would have rain below it: godot --headless --path . --script tests/roofs.gd

# Which way a roof falls, as the shaders of rain and snow count it
const FALLS: Array[StringName] = [&"sides", &"front", &"around"]
# By how much what birds fly around may be another size than what's drawn, in metres
const NEARLY := 0.35

func run() -> void:
	_tents()
	_shelters()
	_trees()

func _tents() -> void:
	var size := Vector3(Surfaces.TENT_HALF, Surfaces.TENT_HEIGHT, Surfaces.TENT_DEPTH)
	is_equal(Roofs.TENT, Vector2(size.x, size.z), "snow stays off the ground below all of a tent")
	is_equal(Precipitation.TENT, [Vector4(size.x, size.z, size.y, 0.0), float(FALLS.find(&"sides"))], "and so do rain and snow in the air")
	is_true("const vec3 TENT = vec3(%s, %s, %s);" % [Surfaces.TENT_HALF, Surfaces.TENT_HEIGHT, Surfaces.TENT_DEPTH] in FileAccess.get_file_as_string("res://game/island/thing.gdshaderinc"), "its cloth is as large")

func _shelters() -> void:
	is_equal(Precipitation.SHELTERS.size(), Shelters.KINDS.size(), "every shelter keeps the rain off")
	for shape in Shelters.KINDS.size():
		var roof: Dictionary = Shelters.KINDS[shape].roof
		var name := Shelters.NAMES[shape]
		is_equal(Precipitation.SHELTERS[shape], [Vector4(roof.half, roof.depth, roof.ridge, roof.eaves), float(FALLS.find(roof.falls))], "no rain falls through the roof of a %s, nor stops next to it" % name)
		is_true(maxf(roof.half, roof.depth) <= Precipitation.WIDEST_ROOF, "a %s is looked for from far enough away" % name)

func _trees() -> void:
	for kind: StringName in Nature.TREES:
		var crown: Vector4 = Nature.TREES[kind].crown
		var size: Vector2 = Flyways.TREES[kind]
		is_true(absf(size.x - crown.x) < NEARLY and absf(size.y - crown.z) < NEARLY, "birds know how large a %s is: %s and %s" % [kind, size, crown])
