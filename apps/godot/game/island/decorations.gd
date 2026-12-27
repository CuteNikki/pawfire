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
	var giving_way := GivingWay.new()
	var moving: Array[Moving] = []


var land: Land
var extras: Extras
var shows_animals := true
var fineness := 1.0:
	set(value):
		fineness = value
		if party: party.paints.give(&"fineness", value)
var party: Party
var shown := &""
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
	for one in party.moving:
		one.visible = shows_animals or not one.is_animal
		if one.visible: one.move(seconds, eyes, dark)


# Whether what the season has is all there
func is_made() -> bool: return shown == season and (party != null or not FESTIVITIES.has(shown))


func _change() -> void:
	var wanted := season
	if wanted == shown: return
	shown = wanted
	if party: party.queue_free()
	party = null
	if not FESTIVITIES.has(wanted): return
	await BrowserPage.prepare_shaders(String(wanted))
	var made := Party.new()
	await _fill(made, wanted, Pause.new(WORKS))
	# It may have changed again by now
	if wanted != season or not is_inside_tree():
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
	made.paints.give(&"fineness", fineness)
	if pause.is_due(): await pause.over()
	var together := ThingJoiner.new()
	var lights := FairyLights.new()
	var tied: Array[Vector3] = []
	var poles := 0
	var casts := ThingJoiner.new()
	for prop in props:
		var at := Things.place_of(prop)
		# The other foot of an arch is there already
		if prop.shape > 0: continue
		var is_pole := POLES.has(prop.kind)
		var joiner := together if is_pole else ThingJoiner.new()
		for shape: String in about.looks.get(prop.kind, []): joiner.add(shelf.shape(shape), at)
		if prop.kind == &"flagPole":
			# They all blow the same way
			joiner.add(shelf.shape("flags %d" % (poles % FLAG_KINDS)), Transform3D(Basis(Vector3.UP, 0.5 + poles * 0.06), at.origin))
		if is_pole: poles += 1
		elif prop.kind == &"balloons":
			# They sway around what they're tied to, seen from where they are
			var shape := shelf.shape("balloons")
			_stand(made, shape.mesh(), at)
			casts.add_shadow(shape, at)
		else:
			_stand(made, joiner.shape().mesh(), Transform3D.IDENTITY)
			for shape: String in about.looks[prop.kind]: casts.add_shadow(shelf.shape(shape), at)
		if about.get("from", {}).has(prop.kind): tied.append(at * (about.from[prop.kind] as Vector3))
		for light: Dictionary in shelf.about.get("lights", {}).get(prop.kind, []):
			var faces := prop.rotation if light.faces else FairyLights.ALL_WAYS
			lights.add(at * Vector3(light.at[0], light.at[1], light.at[2]), Color(light.color as String).srgb_to_linear(), light.size, light.glow, faces)
		if pause.is_due(): await pause.over()
	if tied: FestiveWires.hang(land, tied, about.colors, lights, together)
	if pause.is_due(): await pause.over()
	if together.places:
		var shape := together.shape()
		_stand(made, shape.mesh(), Transform3D.IDENTITY)
		if pause.is_due(): await pause.over()
		_cast(made, shape.shadow())
	_cast(made, casts.shape().shadow())
	lights.finish()
	made.add_child(lights)
	if pause.is_due(): await pause.over()
	match name:
		&"valentines": made.add_child(await FestiveSpots.hearts(land, props, shelf, pause))
		&"easter":
			made.add_child(await FestiveSpots.hidden_eggs(land, shelf, made.paints.whole, pause))
			for prop in props: if prop.kind == &"eggTree": made.moving.append(HangingEggs.new(prop, shelf, made.paints.whole))
		&"halloween":
			FestiveSpots.grin(made, props, shelf)
			made.add_child(FestiveSpots.spill(land, props))
			var ghosts := Ghosts.new()
			made.moving.append(ghosts)
			await ghosts.make(land, props, shelf, pause)
			var bats := Bats.new()
			made.moving.append(bats)
			await bats.make(land, props, shelf, pause)
	for one in made.moving: made.add_child(one)
	shelf.forget()


static func _draw(made: Party, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.add_child(node)
	return node


static func _stand(made: Party, mesh: Mesh, at: Transform3D) -> void:
	var node := _draw(made, mesh, made.paints.whole)
	node.transform = at
	var box := at * mesh.get_aabb()
	made.giving_way.add(node, box.get_center(), box.size.length() / 2 + Things.SWAYS, made.paints.whole, made.paints.clear)


# Only the sun has shadows of it
static func _cast(made: Party, mesh: Mesh) -> void:
	if not mesh: return
	var node := _draw(made, mesh, null)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.layers = Crowd.SUN_ONLY
