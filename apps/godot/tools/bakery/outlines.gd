extends SceneTree
# Measures how far everything on an island reaches, from the shapes that are drawn: godot --headless --path . --script
# tools/bakery/outlines.gd. Has to run again after tools/bakery/nature.gd, things.gd or boards.gd made other shapes.

const OUT := "res://made/creatures/outlines.res"
# How close together the spots on a triangle are, in metres
const STEP := 0.05
# A sign with this many boards is as high as any
const BOARDS := 3
# Those that are made of one of several shapes, which count together
const ALIKE := { &"log": 36, &"tent": 4, &"table": 4, &"stone": 9 }
const SHELTERS := 5
# What's under their roofs belongs to them
const ROOFED: Array[StringName] = [&"tent", &"shelter0", &"shelter1", &"shelter2", &"shelter3", &"shelter4"]
const ROCKS := 5
const PLANTS: Array[StringName] = [&"pine", &"oak", &"birch", &"bush", &"berries"]
const SINGLE: Array[StringName] = [&"rack", &"wreck", &"lighthouse"]
# The flames of a campfire: how wide they are at the bottom and at the top, how high, and how far above the ground, in metres
const FLAMES := { bottom = 0.4, top = 0.15, high = 1.1, above = 0.14 }

var outlines := Outlines.new()

func _initialize() -> void:
	var nature: NatureShapes = load(Nature.SHAPES)
	for kind in PLANTS: measure(kind, [nature.meshes[kind].get_faces()])
	measure(&"oldTree", [nature.meshes["old-tree"].get_faces(), faces(ThingShelf.open("island").shape("old tree"))])
	for i in ROCKS: measure(StringName("rock%d" % i), [nature.meshes["rock%d" % i].get_faces()])
	var island := ThingShelf.open("island")
	for kind in SINGLE: measure(kind, [faces(island.shape(kind))])
	measure(&"campfire", [faces(island.shape("campfire")), _flames()])
	for kind: StringName in ALIKE:
		var all := range(ALIKE[kind]).map(func(i: int) -> PackedVector3Array: return faces(island.shape("%s %d" % [kind, i])))
		if kind == &"table": all.append_array(_games())
		measure(kind, all)
	for i in SHELTERS: measure(StringName("shelter%d" % i), [faces(island.shape("shelter %d" % i))])
	measure(&"sign", _signs())
	# The same kind looks different at some of the holidays
	var festive := {}
	for season: StringName in Decorations.FESTIVITIES:
		var about: Dictionary = Decorations.FESTIVITIES[season]
		var shelf := ThingShelf.open(about.shelf)
		for kind: StringName in about.looks:
			if not festive.has(kind): festive[kind] = []
			for shape: String in about.looks[kind]: festive[kind].append(faces(shelf.shape(shape)))
			if kind == &"flagPole": for i in Decorations.FLAG_KINDS: festive[kind].append(faces(shelf.shape("flags %d" % i)))
	for kind: StringName in festive: measure(kind, festive[kind])
	ResourceSaver.save(outlines, OUT, ResourceSaver.FLAG_COMPRESS)
	for kind in outlines.sizes: print(kind, " ", outlines.sizes[kind])
	quit()

func _flames() -> PackedVector3Array:
	var cone := CylinderMesh.new()
	cone.bottom_radius = FLAMES.bottom
	cone.top_radius = FLAMES.top
	cone.height = FLAMES.high
	return Transform3D(Basis.IDENTITY, Vector3.UP * (FLAMES.above + FLAMES.high / 2)) * cone.get_faces()

# Any game can be on any table: the rack is the highest board, and kings are the highest pieces
func _games() -> Array:
	var shapes := BoardShapes.open()
	var all := [shapes.shape("connectFour", "board", false).get_faces()]
	var king := shapes.shape("chess", "k", false).get_faces()
	var rules := BoardGames.rules_of("chess")
	for cell in rules.columns * rules.rows: all.append(Transform3D(Basis.IDENTITY, BoardSizes.spot_of("chess", cell)) * king)
	return all

# Every place there is a sign to
func _signs() -> Array:
	var all := []
	for name: String in Signs.names().entries:
		if name == "arrow": continue
		var prop := Prop.make(&"sign", 0, 0, 0, 0.1)
		for i in BOARDS: prop.boards.append(Prop.Board.new(name, &"left"))
		all.append(faces(Signs.shape_of(prop)))
	return all

static func faces(shape: ThingShape) -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in shape.index: found.append(shape.places[i])
	return found

func measure(kind: StringName, all: Array) -> void:
	var spots := PackedVector3Array()
	for corners: PackedVector3Array in all:
		for i in range(0, corners.size(), 3):
			var a := corners[i]
			var ab := corners[i + 1] - a
			var ac := corners[i + 2] - a
			var steps := ceili(maxf(maxf(ab.length(), ac.length()), (ab - ac).length()) / STEP)
			for k in steps + 1: for j in steps + 1 - k: spots.append(a + ab * k / steps + ac * j / steps)
	var low := INF
	var high := -INF
	var most := 0.0
	for spot in spots:
		low = minf(low, spot.y)
		high = maxf(high, spot.y)
	# What's in the ground is in nobody's way
	low = maxf(low, 0)
	var reaches := PackedFloat32Array()
	reaches.resize(Outlines.LEVELS * Outlines.WAYS)
	reaches.fill(-1)
	for spot in spots:
		if spot.y < low: continue
		var level := mini(int((spot.y - low) / (high - low) * Outlines.LEVELS), Outlines.LEVELS - 1)
		var away := Vector2(spot.x, spot.z).length()
		var i := level * Outlines.WAYS + int(fposmod(atan2(spot.x, spot.z) / TAU, 1) * Outlines.WAYS) % Outlines.WAYS
		reaches[i] = maxf(reaches[i], away)
		most = maxf(most, away)
	if ROOFED.has(kind): for i in range(reaches.size() - Outlines.WAYS - 1, -1, -1): reaches[i] = maxf(reaches[i], reaches[i + Outlines.WAYS])
	outlines.sizes[kind] = Vector3(low, high, most)
	outlines.reaches[kind] = reaches
