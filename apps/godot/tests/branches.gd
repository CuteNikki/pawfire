extends "res://tests/checks.gd"
# Whether trees and bushes go while the camera is in them: godot --headless --path . --script tests/branches.gd

const FRAME := 1.0 / 60
# How far branches may reach out of what is said about them, as a share of how wide they are
const OFF := 0.15
# From how high up on it's branches, and no trunk, in metres: where everything of a bush is
const FROM := { &"pine": 0.8, &"oak": 2.2, &"birch": 2.4, &"oldTree": 4.0, &"bush": 0.1 }

func run() -> void:
	shapes()
	festive()
	goes_and_comes()
	beside()
	trunks()
	above()
	await everyone_s_camp()

# What is said about where branches are is where they are
func _covers(mesh: Mesh, crown: Vector4, from: float, what: String) -> void:
	var branches := OutOfBranches.new()
	var plant := branches.add(Vector3(3, 1, -2), 1.5, crown)
	var most := -INF
	for corner: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if corner.y >= from: most = maxf(most, plant.away(plant.at + corner * plant.size) / plant.size)
	is_true(most < OFF * crown.x and most > -0.4, "%s reaches %.2f m further than where its branches are said to be" % [what, most])

func shapes() -> void:
	var all: NatureShapes = load(Nature.SHAPES)
	for kind: StringName in Nature.TREES: _covers(all.meshes[Nature.TREES[kind].get("shape", kind)], Nature.TREES[kind].crown, FROM[kind], kind)
	_covers(all.meshes[&"bush"], Plants.BUSH_CROWN, FROM.bush, "bush")

func festive() -> void:
	_covers(ThingShelf.open("christmas").shape("christmasTree green").mesh(), Decorations.BRANCHES.christmasTree[0], 0.4, "Christmas tree")
	_covers(ThingShelf.open("easter").shape("eggTree").mesh(), Decorations.BRANCHES.eggTree[0], 2.8, "egg tree")

static func _look_from(at: Vector3, to: Vector3) -> Transform3D: return Transform3D(Basis.looking_at(to - at), at)

func goes_and_comes() -> void:
	var branches := OutOfBranches.new()
	var told := []
	var tree := branches.add(Vector3.ZERO, 1, Nature.TREES.pine.crown, 0.0, func(gone: float) -> void: told.append(gone))
	var far := branches.add(Vector3(12, 0, 0), 1, Nature.TREES.pine.crown, 0.0, func(_gone: float) -> void: is_true(false, "a tree that's far away stays"))
	# As fast as someone runs, with the tree straight ahead
	var at := Vector3(0, 2.4, 9)
	var when_in := -1.0
	while at.z > 0:
		at.z -= Movement.RUN_SPEED * FRAME
		branches.look(FRAME, _look_from(at, at + Vector3.FORWARD))
		if when_in < 0 and tree.away(at) <= 0: when_in = tree.gone
	is_true(when_in > 0.9, "a tree is gone before the camera is in it, %.2f" % when_in)
	is_equal(tree.gone, 1.0, "and stays gone in there")
	is_equal(far.gone, 0.0, "but not the next one")
	var steps := told.size()
	is_true(steps > 5, "it goes softly, in %d frames" % steps)
	for i in 30: branches.look(FRAME, _look_from(at, at + Vector3.FORWARD))
	is_equal(told.size(), steps, "nothing is told again while nothing changes")
	for i in 30: branches.look(FRAME, _look_from(Vector3(0, 2.4, 30), Vector3.ZERO))
	is_equal(tree.gone, 0.0, "it's all there again far away")
	is_true(branches.going.is_empty(), "and nobody looks after it anymore")

# A tree next to the camera isn't in the way, unless it's in there
func beside() -> void:
	var branches := OutOfBranches.new()
	var tree := branches.add(Vector3.ZERO, 1, Nature.TREES.pine.crown, 0.0, func(_gone: float) -> void: pass)
	var at := Vector3(0, 2.4, 0)
	while tree.away(at) < (OutOfBranches.BESIDE + OutOfBranches.AHEAD) / 2: at.z += 0.05
	for i in 30: branches.look(FRAME, _look_from(at, at + Vector3.RIGHT))
	is_equal(tree.gone, 0.0, "a tree beside the camera stays")
	for i in 30: branches.look(FRAME, _look_from(at, at + Vector3.FORWARD))
	is_equal(tree.gone, 1.0, "one ahead of it goes")

# Trunks are as wide as the picture from close by
func trunks() -> void:
	var branches := OutOfBranches.new()
	var about: Dictionary = Nature.TREES.oak
	var tree := branches.add(Vector3.ZERO, 1, about.crown, about.trunk, func(_gone: float) -> void: pass)
	for i in 30: branches.look(FRAME, _look_from(Vector3(0, 0.6, 1), Vector3(0, 0.6, -3)))
	is_equal(tree.gone, 1.0, "the camera sees past a trunk right ahead of it")
	for i in 30: branches.look(FRAME, _look_from(Vector3(0, 0.6, 3), Vector3(0, 0.6, -3)))
	is_equal(tree.gone, 0.0, "but not past one further away")
	# Right below branches as well
	for i in 30: branches.look(FRAME, _look_from(Vector3(0, 1.7, 1.2), Vector3(0, 0.4, -3)))
	is_equal(tree.gone, 1.0, "also right below its branches")

# Someone under the crown of the old tree, which is all above the camera, still sees all of it
func above() -> void:
	var branches := OutOfBranches.new()
	var tree := branches.add(Vector3.ZERO, 1, Nature.TREES.oldTree.crown, 0.0, func(_gone: float) -> void: pass)
	for away: float in [2.0, 3.0, 4.0, 5.0, 6.0, 7.0]:
		var eyes := Vector3(0, 1.1, away)
		for i in 30: branches.look(FRAME, _look_from(eyes + Vector3(0, sin(0.3), cos(0.3)) * MenuView.play_distance(), eyes))
		is_equal(tree.gone, 0.0, "the old tree stays with someone %.0f m from it" % away)

# What isn't all there has the material that knows about it, whichever way someone runs through the woods
func _never_pops(nature: Nature) -> void:
	var drawn := {}
	for thing in nature.giving_way.things: if thing.node is MultiMeshInstance3D: drawn[(thing.node as MultiMeshInstance3D).multimesh] = thing
	var faded := {}
	for way in 12:
		var turn := way * TAU / 12
		var ahead := Vector3(sin(turn), 0, cos(turn))
		# Not those of the way before, as this one begins elsewhere
		for i in 30: nature.giving_way.branches.look(FRAME, _look_from(Vector3(0, 90, 0), Vector3(0, 90, 1)))
		var eyes := Vector3(ahead.z, 0, -ahead.x) * (way - 6) * 8.0 - ahead * 90
		for i in roundi(180 / Movement.RUN_SPEED / FRAME):
			eyes += ahead * Movement.RUN_SPEED * FRAME
			eyes.y = Here.land.floor_height(eyes.x, eyes.z) + 0.85
			# Looks around while running
			var looks := ahead.rotated(Vector3.UP, sin(i * 0.05) * 1.2)
			var camera := eyes - looks * 5 + Vector3.UP * 1.5
			nature.giving_way.look(camera, eyes)
			nature.giving_way.branches.look(FRAME, _look_from(camera, eyes))
			for plant in nature.giving_way.branches.going:
				if plant.gone == 0.0: continue
				faded[plant] = true
				if not drawn[plant.copies].is_clear: is_true(false, "a plant at %s is all there again at once" % plant.at)
	is_true(faded.size() > 50, "%d plants went on the way" % faded.size())

func everyone_s_camp() -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var nature := Nature.new()
	root.add_child(nature)
	await nature.make(Here.land, INF)
	var branches := nature.giving_way.branches
	var all := {}
	for square: Array in branches.squares.values(): for plant: OutOfBranches.Plant in square: all[plant] = true
	var trees := Here.land.props.filter(func(prop: Prop) -> bool: return Nature.TREES.has(prop.kind))
	var bushes: int = nature.growing.kinds.filter(func(kind: Plants.Kind) -> bool: return kind.name in [&"bush", &"berries"]).reduce(func(sum: int, kind: Plants.Kind) -> int: return sum + kind.crowd.count, 0)
	is_equal(all.size(), trees.size() + bushes, "every tree and bush makes way")
	for tree: Prop in trees:
		var found := (branches.squares[Vector2i(floori(tree.x / OutOfBranches.SQUARE), floori(tree.z / OutOfBranches.SQUARE))] as Array).any(func(plant: OutOfBranches.Plant) -> bool: return plant.at.distance_to(Vector3(tree.x, tree.y, tree.z)) < 0.01 and plant.copies != null)
		if not found: is_true(false, "a %s at (%.0f, %.0f) is where it stands" % [tree.kind, tree.x, tree.z])
	_never_pops(nature)
	# How long it takes where there are the most of them
	var most := Vector2i.ZERO
	for square in branches.squares: if branches.squares[square].size() > branches.squares.get(most, []).size(): most = square
	var there := _look_from(Vector3((most.x + 0.5) * OutOfBranches.SQUARE, 3, (most.y + 0.5) * OutOfBranches.SQUARE), Vector3.ZERO)
	for i in 30: branches.look(FRAME, there)
	var began := Time.get_ticks_usec()
	for i in 1000: branches.look(FRAME, there)
	print("%d plants in one square, %.1f us a frame" % [branches.squares[most].size(), (Time.get_ticks_usec() - began) / 1000.0])
	nature.free()
