class_name Decorations
extends Node3D
# What only stands at the camp for part of the year, with everything that moves then: decorations.ts and what's in `festive` of
# Pawfire. `Things` has one of these. Set `season` whenever it changes: what belongs to it is made over many frames, and only shown
# once all of it is there. The fireworks of New Year are in game/sky.

const TIED := 4.4
const CHRISTMAS := { cane = Vector3(0, TIED, -0.36), christmasTree = Vector3(0, TIED / 0.95, 0) }
# For each season: which shapes it takes, how each prop looks, the strings of lights with where they're tied to a prop, and more
const FESTIVITIES := {
	&"winter": { shelf = "christmas", looks = { snowman = ["snowman"] } },
	&"christmas": {
		shelf = "christmas", looks = { snowman = ["snowman"], christmasTree = ["christmasTree", "christmasTree green"], cane = ["cane"] },
		colors = ["#ff6b57", "#ffc84a", "#6fd487", "#6cc3f2"], from = CHRISTMAS,
	},
	&"newyear": {
		shelf = "christmas", looks = { snowman = ["snowman party"], christmasTree = ["christmasTree", "christmasTree green"], cane = ["cane"] },
		colors = ["#ffc84a", "#fff0cf", "#ffa94a"], from = CHRISTMAS,
	},
	&"valentines": {
		shelf = "valentines", looks = { balloons = ["balloons"], heart = ["heart"], heartPole = ["heartPole"] },
		colors = ["#ff6f91", "#ffe3ea", "#ff3f5f"], from = { heart = Vector3(0, TIED, 0), heartPole = Vector3(0, TIED, 0) },
	},
	&"easter": {
		shelf = "easter", looks = { eggBasket = ["eggBasket"], eggTree = ["eggTree"], ribbonPole = ["ribbonPole"] },
		colors = ["#ff8fb5", "#ffe07a", "#8fe3b8", "#93cdfa", "#c9a6ff"], from = { eggTree = Vector3(0, TIED, 0), ribbonPole = Vector3(0, TIED, 0) },
	},
	&"pride": {
		shelf = "pride", looks = { balloons = ["balloons"], arch = ["arch"], flagPole = ["flagPole"] },
		colors = ["#e8414b", "#f98f33", "#fbd43c", "#4fb765", "#3f83e0", "#8c52c9"], from = { arch = Vector3(1.35, TIED, 0), flagPole = Vector3(0, TIED, 0) },
	},
	&"halloween": {
		shelf = "halloween", looks = { pumpkins = ["pumpkins"], grinningTree = ["grinningTree"], lanternPole = ["lanternPole"] },
		colors = ["#ff8a2b", "#a865ff", "#ffc84a"], from = { lanternPole = Vector3(0, TIED, 0), grinningTree = Vector3(0, 3.85, -0.1) },
	},
}
# Drawn along with the strings between them, as nobody can hide behind them
const POLES: Array[StringName] = [&"cane", &"heartPole", &"ribbonPole", &"flagPole", &"lanternPole"]
const FLAG_KINDS := 4
# What hangs on something there, by where that is, and how wide and how long it is at most, in metres
const HANGS := {
	lanternPole = [Vector3(0.03, 3.58, 0.62)],
	grinningTree = [Vector3(1.08, 2.6, 0.24), Vector3(-1.02, 2.38, 0.27), Vector3(-0.48, 3.72, 0.03)],
}
const HANGS_WIDE := 0.26
const HANGS_LONG := 0.95
const TREES: Array[StringName] = [&"christmasTree", &"eggTree"]
# Where the branches of trees are, and how wide their trunk is, see `OutOfBranches.Plant`. No season has more than one of them.
const BRANCHES := { &"christmasTree": [Vector4(2.3, 0.4, 6.3, 1), 0.3], &"eggTree": [Vector4(3.5, 2.7, 7.5, 0), 0.45], &"grinningTree": [Vector4(1.6, 1.6, 4.0, 0), 0.4] }
const WORKS := 4.0

# Something that moves by itself in a season
class Moving:
	extends Node3D
	# Whether it's an animal, which the settings can leave out
	var is_animal := false
	func move(_seconds: float, _eyes: Vector3, _dark: float) -> void: pass


# All there is in one season
class Party:
	extends Node3D
	var paints: ThingPaints.Pair
	# For the tree, which bends in the wind, and goes while the camera is in it
	var of_tree: ThingPaints.Pair
	var face: Node3D
	# The light that falls out of its mouth
	var spill: MeshInstance3D
	var giving_way := GivingWay.new()
	var moving: Array[Moving] = []


var land: Land
var extras: Extras
var shows_animals := true
var fineness := 1.0:
	set(value):
		fineness = value
		if party:
			for pair in [party.paints, party.of_tree]: pair.give(&"fineness", value)
var party: Party
# The one that isn't there yet, for `Ending` to find
var _comes: Party
var shown := &""
# How often that has changed: whatever was being made for an earlier one isn't wanted anymore, also if it's the same season again
var _changes := 0
var season := &"summer":
	set(value):
		season = value
		if land: _change()


func make(its_land: Land, its_extras: Extras) -> void:
	land = its_land
	extras = its_extras
	await _change()


func update(seconds: float, camera: Camera3D, eyes: Vector3, dark: float) -> void:
	if not party: return
	party.giving_way.look(camera.global_position, eyes)
	party.giving_way.branches.look(seconds, camera.global_transform)
	for one in party.moving:
		one.visible = shows_animals or not one.is_animal
		if one.visible: one.move(seconds, eyes, dark)


# Whether what the season has is all there
func is_made() -> bool: return shown == season and (party != null or not FESTIVITIES.has(shown))


func _change() -> void:
	var wanted := season
	if wanted == shown: return
	shown = wanted
	_changes += 1
	var change := _changes
	if party: party.queue_free()
	party = null
	if not FESTIVITIES.has(wanted): return
	await Later.arrives(Later.THINGS)
	if change != _changes: return
	await BrowserPage.prepare_shaders(String(wanted))
	if change != _changes: return
	var made := Party.new()
	_comes = made
	await _fill(made, wanted, Pause.new(WORKS))
	# It may have changed again by now
	if change != _changes or not is_inside_tree():
		made.free()
		return
	var shows: Array[Node] = made.get_children().filter(func(one: Node3D) -> bool: return one.visible)
	for one: Node3D in shows: one.visible = false
	add_child(made)
	party = made
	# In one frame each, as it takes a moment to draw something for the first time
	for one in shows:
		if not is_instance_valid(one): return
		(one as Node3D).visible = true
		await get_tree().process_frame


func _fill(made: Party, name: StringName, pause: Pause) -> void:
	var about: Dictionary = FESTIVITIES[name]
	var shelf := ThingShelf.open(about.shelf)
	var props := extras.in_season(name)
	if pause.is_due(): await pause.over()
	made.paints = ThingPaints.festive(shelf)
	made.of_tree = ThingPaints.festive(shelf)
	for pair in [made.paints, made.of_tree]: pair.give(&"fineness", fineness)
	if pause.is_due(): await pause.over()
	var together := ThingJoiner.new()
	var lights := FairyLights.new()
	made.add_child(lights)
	var tied: Array[Vector3] = []
	var poles := 0
	var casts := ThingJoiner.new()
	# Shadows of what the wind moves
	var waving := ThingJoiner.new()
	for prop in props:
		var at := Things.place_of(prop)
		# The other foot of an arch is there already
		if prop.shape > 0: continue
		var is_pole := POLES.has(prop.kind)
		var joiner := together if is_pole else ThingJoiner.new()
		var is_tree := TREES.has(prop.kind)
		if prop.kind != &"balloons":
			for shape: String in about.looks.get(prop.kind, []): _put(joiner, casts, waving, _loosened(shelf.shape(shape), prop.kind), Transform3D.IDENTITY if is_tree else at, not is_tree)
		if prop.kind == &"flagPole":
			# They all fly the way the wind blows
			_put(joiner, casts, waving, shelf.shape("flags %d" % (poles % FLAG_KINDS)), Transform3D(Basis(Vector3.UP, -Wind.WAY.angle() + poles * 0.06), at.origin))
		if is_pole: poles += 1
		elif prop.kind == &"balloons":
			# They sway around what they're tied to, seen from where they are
			var shape := shelf.shape("balloons")
			_stand(made, shape.mesh(), at)
			_cast(made, shape.caster().mesh(), made.paints.whole).transform = at
		elif is_tree:
			# Bends from its foot
			made.of_tree.give(&"is_tree", true)
			_stand(made, joiner.shape().mesh(), at, made.of_tree)
			var cast := ThingJoiner.new()
			for shape: String in about.looks[prop.kind]: cast.add_shadow(shelf.shape(shape), Transform3D.IDENTITY)
			_cast(made, cast.shape().shadow(), made.of_tree.whole).transform = at
		else: _stand(made, joiner.shape().mesh(), Transform3D.IDENTITY, made.of_tree if BRANCHES.has(prop.kind) else made.paints)
		if about.get("from", {}).has(prop.kind): tied.append(at * (about.from[prop.kind] as Vector3))
		var first_light := lights.count()
		for light: Dictionary in shelf.about.get("lights", {}).get(prop.kind, []):
			var faces := prop.rotation if light.faces else FairyLights.ALL_WAYS
			var spot := Vector3(light.at[0], light.at[1], light.at[2])
			var held := _held(prop.kind, spot)
			lights.add(at * spot, Color(light.color as String).srgb_to_linear(), light.size, light.glow, faces, true, 0.0, at.basis * Vector3(held.x, held.y, held.z), held.w)
		if BRANCHES.has(prop.kind): made.giving_way.branches.add(at.origin, prop.scale, BRANCHES[prop.kind][0], BRANCHES[prop.kind][1], _fade_tree.bind(made, lights, first_light, lights.count() - first_light))
		if pause.is_due(): await pause.over()
	if tied: FestiveWires.hang(land, tied, about.colors, lights, together)
	if pause.is_due(): await pause.over()
	if together.places:
		var shape := together.shape()
		_stand(made, shape.mesh(), Transform3D.IDENTITY)
		if pause.is_due(): await pause.over()
	_cast(made, casts.shape().shadow())
	if waving.places: _cast(made, waving.shape().mesh(), made.paints.whole)
	lights.finish()
	if pause.is_due(): await pause.over()
	match name:
		&"valentines": made.add_child(await FestiveSpots.hearts(land, props, shelf, pause))
		&"easter":
			made.add_child(await FestiveSpots.hidden_eggs(land, shelf, made.paints.whole, pause))
			for prop in props: if prop.kind == &"eggTree": made.moving.append(HangingEggs.new(prop, shelf, made.paints.whole))
		&"halloween":
			made.face = FestiveSpots.grin(made, props, shelf)
			made.spill = FestiveSpots.spill(land, props, &"grinningTree")
			for one: MeshInstance3D in [FestiveSpots.spill(land, props, &"pumpkins"), made.spill]: if one: made.add_child(one)
			var ghosts := Ghosts.new()
			made.moving.append(ghosts)
			await ghosts.make(land, props, shelf, pause)
			var bats := Bats.new()
			made.moving.append(bats)
			await bats.make(land, props, shelf, pause)
	for one in made.moving: made.add_child(one)
	shelf.forget()


static func _fade_tree(gone: float, made: Party, lights: FairyLights, first: int, count: int) -> void:
	made.of_tree.clear.set_shader_parameter(&"left_out", gone)
	if count: lights.fade(first, count, 1.0 - gone)
	if made.face: made.face.visible = gone < 0.5
	if made.spill: (made.spill.material_override as ShaderMaterial).set_shader_parameter(&"left", 1.0 - gone)
	for one in made.moving: if one is HangingEggs: one.is_gone = gone > 0.5


# Tells it what the wind does to it
static func _loosened(shape: ThingShape, kind: StringName) -> ThingShape:
	if HANGS.has(kind) and not shape.more: shape.hang(HANGS[kind], HANGS_WIDE, HANGS_LONG)
	return shape


# Where a light is, seen from what it moves with, and how that moves, or 0 for not at all
static func _held(kind: StringName, spot: Vector3) -> Vector4:
	if TREES.has(kind): return Vector4(spot.x, spot.y, spot.z, FairyLights.BENDS)
	for top: Vector3 in HANGS.get(kind, []):
		var from := spot - top
		if from.y < 0.0 and from.y > -HANGS_LONG and Vector2(from.x, from.z).length() < HANGS_WIDE: return Vector4(from.x, from.y, from.z, ThingShape.HANGS)
	return Vector4.ZERO


# Its shadow goes to the others, or to those that move along with what they are of
static func _put(joiner: ThingJoiner, casts: ThingJoiner, waving: ThingJoiner, shape: ThingShape, at: Transform3D, has_shadow := true) -> void:
	joiner.add(shape, at, -1, false)
	if not has_shadow: return
	if shape.more: waving.add(shape.caster(), at)
	else: casts.add_shadow(shape, at)


static func _draw(made: Party, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.add_child(node)
	return node


static func _stand(made: Party, mesh: Mesh, at: Transform3D, paints := made.paints) -> void:
	var node := _draw(made, mesh, paints.whole)
	node.transform = at
	var box := at * mesh.get_aabb()
	made.giving_way.add(node, box.get_center(), box.size.length() / 2 + Things.SWAYS, paints.whole, paints.clear)


# Only the sun has shadows of it. What moves needs its own `paint` for that, as its shader moves it.
static func _cast(made: Party, mesh: Mesh, paint: Material = null) -> MeshInstance3D:
	if not mesh: return null
	var node := _draw(made, mesh, paint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.layers = Crowd.SUN_ONLY
	return node
