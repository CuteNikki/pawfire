extends RefCounted
# Everything that stands on an island as the triangles that are drawn, for tests to find out what goes through it. It only knows
# what's there, not what the game believes to be there.

# What's thin and soft, or lies flat, is no obstacle
const SOFT: Array[StringName] = [&"daisy", &"lavender", &"tulip", &"rose", &"fern", &"reeds", &"mushroom", &"red-mushroom", &"pebble", &"shell", &"star", &"fallen"]
# Bits for what it hits
const ALWAYS := 1
# Light and what's as good as air, and many of the same at once that can be bumped into
const NOTHING: Array[String] = ["spill.gdshader", "grin.gdshader", "beams.gdshader", "spring.gdshader"]
const COPIED := { "buoy.gdshader": "buoy", "festive.gdshader": "egg" }
# The flames of a campfire, as wide at the bottom and as high as they look, and how far above the ground they begin, in metres
const FLAMES := { wide = 0.3, high = 1.0, above = 0.14 }
# The one of a holiday, from the first of `SEASONS` on
const FIRST_SEASON := 2
const SEASONS: Array[StringName] = [&"winter", &"christmas", &"newyear", &"valentines", &"easter", &"pride", &"halloween"]

var space: RID
var state: PhysicsDirectSpaceState3D
var labels: Dictionary[RID, String] = {}
# Those with many things in them, which are told apart by where they were hit: what stood there
var apart: Array[RID] = []
var props: Array[Prop] = []
var shapes: Dictionary[Mesh, RID] = {}
var ray := PhysicsRayQueryParameters3D.new()
var round_one := PhysicsShapeQueryParameters3D.new()
var ball := SphereShape3D.new()
var count := 0
# Where `through` found something the last time
var last_hit := Vector3.ZERO

func _init() -> void:
	space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(space, true)
	state = PhysicsServer3D.space_get_direct_state(space)
	ray.hit_back_faces = true
	ray.hit_from_inside = false
	round_one.shape = ball

func add(mesh: Mesh, at: Transform3D, label: String, layer := ALWAYS) -> void:
	if not shapes.has(mesh):
		var shape := PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(shape, { "faces": mesh.get_faces(), "backface_collision": true })
		shapes[mesh] = shape
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, shapes[mesh])
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	PhysicsServer3D.body_set_collision_layer(body, layer)
	PhysicsServer3D.body_set_space(body, space)
	labels[body] = label
	if label.is_empty(): apart.append(body)
	count += 1

func add_crowd(crowd: Crowd) -> void:
	for square: Crowd.Square in crowd.squares.values():
		var copies := square.drawn[0].multimesh
		var numbers := copies.buffer
		for i in copies.instance_count:
			var n := i * Crowd.EACH
			var basis := Basis(Vector3(numbers[n], numbers[n + 4], numbers[n + 8]), Vector3(numbers[n + 1], numbers[n + 5], numbers[n + 9]), Vector3(numbers[n + 2], numbers[n + 6], numbers[n + 10]))
			add(copies.mesh, Transform3D(basis, Vector3(numbers[n + 3], numbers[n + 7], numbers[n + 11])), crowd.name)

# What `Things` drew by itself, and what's drawn together
func add_things(things: Things) -> void:
	props.append_array(things.land.props)
	for node in things.get_children() + things.spots.get_children(): _add_node(node, ALWAYS)
	var fire := CylinderMesh.new()
	fire.bottom_radius = FLAMES.wide
	fire.top_radius = 0
	fire.height = FLAMES.high
	for prop in things.land.props:
		if prop.kind == &"campfire": add(fire, Transform3D(Basis.IDENTITY, Vector3(prop.x, prop.y + FLAMES.above + FLAMES.high / 2, prop.z)), "flames")

# What can be on a table: the board that stands, and the pieces of the game that has the highest ones
func add_games(land: Land) -> void:
	var shapes := BoardShapes.open()
	var cells: String = BoardMatch.new("chess").position.cells
	for prop in land.props:
		if prop.kind != &"table": continue
		var table := Transform3D(Basis(Vector3.UP, prop.rotation), Vector3(prop.x, prop.y, prop.z))
		add(shapes.shape("connectFour", "board", true), table, "game")
		for cell in cells.length():
			if cells[cell] != BoardRules.EMPTY: add(shapes.shape("chess", BoardSizes.shape_of("chess", cells[cell]), true), table.translated_local(BoardSizes.spot_of("chess", cell)), "piece")

func add_season(things: Things, extras: Extras, season: StringName) -> void:
	things.season = season
	while not things.decorations.is_made(): await things.get_tree().process_frame
	if not things.decorations.party: return
	props.append_array(extras.in_season(season))
	for node in things.decorations.party.get_children(): _add_node(node, FIRST_SEASON << SEASONS.find(season))

func _add_node(node: Node, layer: int) -> void:
	var many := node as MultiMeshInstance3D
	if many and many.material_override is ShaderMaterial:
		var label: String = COPIED.get((many.material_override as ShaderMaterial).shader.resource_path.get_file(), "")
		if label: for i in many.multimesh.instance_count: add(many.multimesh.mesh, many.global_transform * many.multimesh.get_instance_transform(i), label, layer)
	var drawn := node as MeshInstance3D
	if not drawn or drawn.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not drawn.mesh is ArrayMesh: return
	var paint := drawn.material_override as ShaderMaterial
	if paint and paint.shader.resource_path.get_file() in NOTHING: return
	add(drawn.mesh, drawn.global_transform, "", layer)

func _name_of(body: RID, at: Vector3) -> String:
	if labels[body]: return labels[body]
	var best := "deck"
	var least := 0.6
	for prop in props:
		var away := Vector2(prop.x - at.x, prop.z - at.z).length() - prop.radius
		if away > least or prop.kind in [&"pine", &"oak", &"birch", &"rock"]: continue
		least = away
		best = prop.kind
	return best

# What a way from one spot to another goes through first, or ""
func through(from: Vector3, to: Vector3, mask := ALWAYS) -> String:
	if from.is_equal_approx(to): return ""
	ray.from = from
	ray.to = to
	ray.collision_mask = mask
	var hit := state.intersect_ray(ray)
	if not hit: return ""
	last_hit = hit.position
	return _name_of(hit.rid, hit.position)

# What something round touches, or ""
func touches(at: Vector3, radius: float, mask := ALWAYS) -> String:
	ball.radius = radius
	round_one.transform.origin = at
	round_one.collision_mask = mask
	var hits := state.intersect_shape(round_one, 1)
	return _name_of(hits[0].rid, at) if hits else ""

func free_all() -> void:
	for body in labels: PhysicsServer3D.free_rid(body)
	for shape: RID in shapes.values(): PhysicsServer3D.free_rid(shape)
	PhysicsServer3D.free_rid(space)
