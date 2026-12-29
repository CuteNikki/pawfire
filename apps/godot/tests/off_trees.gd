extends "res://tests/checks.gd"
# The snow that a snowball knocks off a tree: outside of the branches, where it's seen, for every kind that can be shaken, the same on every
# screen, and only while there's snow

# Where the ball ends in a pine that isn't scaled, in metres from its trunk and above the ground
const ENDS := Vector2(1.1, 1.6)
# At least this much of what falls off has nothing of the tree in front of it
const SEEN := 0.8
const DEEP := 0.6
const FAR := 5.0

# Only writes down what would fly
class Written extends Particles:
	var begins: Array[Vector3] = []
	var says: Array = []
	var puffed: Array = []
	func flake(kind: StringName, at: Vector3, color: Color, speed: Vector3, random: Rounds.Chance = null, later := 0.0, always := false, big := 1.0) -> void:
		begins.append(at)
		says.append([kind, at, speed, random.next() if random else NAN, later, big])
		super(kind, at, color, speed, random, later, always, big)
	func puff(at: Vector3, color: Color, size: float, speed: Vector3, random: Rounds.Chance = null, later := 0.0) -> void:
		puffed.append([at, size, speed, random.next() if random else NAN])
		super(at, color, size, speed, random, later)

# Those of the last tree
var puffed: Array = []

func run() -> void:
	var trees := {}
	for scale in [1.0, 0.7, 1.4]:
		var tree := _tree(&"pine", scale)
		var fell := _shaken(tree, DEEP)
		is_equal(fell.size(), Particles.OFF_TREE, "how many come off a pine")
		var triangles := _mesh_of(&"pine").get_faces()
		var seen := 0
		for one: Array in fell: if _is_free(triangles, (one[1] - _foot(tree)) / scale): seen += 1
		is_true(seen >= fell.size() * SEEN, "%d of %d off a pine are seen" % [seen, fell.size()])
		# That's what was wrong: the ball itself ends within the branches
		is_true(not _is_free(triangles, Vector3(ENDS.x, ENDS.y, 0)), "the ball ends within them")
	for kind: StringName in [&"pine", &"christmasTree", &"oak", &"birch"]:
		is_true(Particles.is_shaky(kind), "%s can be shaken" % kind)
		trees[kind] = _shaken(_tree(kind), DEEP)
		is_true(trees[kind].size() >= 20, "snow comes off %s" % kind)
		var before := puffed
		is_equal(_shaken(_tree(kind), DEEP), trees[kind], "everyone sees the same come off %s" % kind)
		is_true(before.size() > 5 and puffed == before and not before.any(func(one: Array) -> bool: return is_nan(one[3])), "and the same puffs")
		is_equal(_shaken(_tree(kind), 0.0).size(), 0, "nothing comes off %s without snow" % kind)
	_by_itself()
	is_true(not Particles.is_shaky(&"oldTree") and not Particles.is_shaky(&"lamp"), "others stay as they are")

# What slides off a pine by itself has to be seen from wherever it's heard: some of it on each side
func _by_itself() -> void:
	var tree := _tree(&"pine")
	var hit := _shaken(tree, DEEP)
	var hit_puffs := puffed.size()
	var fell := _shaken(tree, DEEP, true)
	var puffs := puffed
	is_true(fell.size() > hit.size() and puffs.size() > hit_puffs * 2, "it's more than what a snowball knocks off")
	for side in 4:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, side * PI / 2)
		is_true(puffs.filter(func(one: Array) -> bool: return (one[0] - _foot(tree)).dot(way) > 0.3).size() >= 5, "some of it is on side %d" % side)
	is_equal([_shaken(tree, DEEP, true), puffed], [fell, puffs], "and everyone sees the same")
	is_equal(_landed(), _landed(), "also where it lands")

func _landed() -> Array:
	var particles := Written.new()
	root.add_child(particles)
	particles.land_snow(Vector3(3, 1, 2))
	var all := particles.puffed
	particles.free()
	return all

func _tree(kind: StringName, scale := 1.0) -> Prop:
	var tree := Prop.new()
	tree.kind = kind
	tree.x = 3.0
	tree.y = 1.5
	tree.z = -7.0
	tree.scale = scale
	return tree

func _foot(tree: Prop) -> Vector3: return Vector3(tree.x, tree.y, tree.z)

func _shaken(tree: Prop, snow_cover: float, by_itself := false) -> Array:
	var particles := Written.new()
	root.add_child(particles)
	particles.shake_tree(tree, _foot(tree) + Vector3(ENDS.x, ENDS.y, 0) * tree.scale, snow_cover, by_itself)
	var says := particles.says
	puffed = particles.puffed
	particles.free()
	return says

func _mesh_of(kind: StringName) -> Mesh: return (load(Nature.SHAPES) as NatureShapes).meshes[kind]

# Whether nothing of a tree is further out than a spot, at its height
func _is_free(triangles: PackedVector3Array, at: Vector3) -> bool:
	var way := Vector3(at.x, 0, at.z).normalized()
	for i in range(0, triangles.size(), 3):
		if Geometry3D.segment_intersects_triangle(at, at + way * FAR, triangles[i], triangles[i + 1], triangles[i + 2]) != null: return false
	return true
