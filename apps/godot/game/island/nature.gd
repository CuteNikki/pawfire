class_name Nature
extends Node3D
# Everything on an island that nobody made by hand: the ground, the sea and the river, trees, rocks, plants, grass, puddles, and
# what people leave behind in them, such as prints, rings and trails (terrain.ts, sea.ts, trees.ts, plants.ts, puddles.ts,
# rustle.ts, giving-way.ts, footprints.ts and splash.ts of Pawfire).
#
#   var nature := Nature.new()
#   nature.plants = &"some"                        # &"few", &"some" or &"all", as in the settings, also later on
#   nature.season = &"winter"                      # the nature of the season, not a holiday
#   add_child(nature)
#   await nature.make(Here.land)                   # over many frames, or first `make_ground` and then `grow`
#   # Before every picture:
#   nature.update(seconds, visitors, camera, eyes, weather_now)
#
# After `make_ground` the ground, the water, the trees and the rocks are there, and people can walk around, while `grow` brings up
# the plants and the grass. `is_made` is true once that's done, and `grown` is emitted.
#
# `visitors` has everyone who is around: any id > { at = where their feet are, speed = in m/s }. `eyes` is the head of the player,
# which nothing may hide. To go to another island, free this one and make a new one.
#
# Others can ask or tell:
# - `giving_way.add(node, middle, radius, whole, clear)`: something else that gets holes in front of the player.
# - `melt(fire, x, z, burns)`: a fire keeps the snow away from it, by how much it burns.
# - `stirs.shook` and `stirs.are_out`: bushes that rustle by themselves.
# - `slides`: snow that slides off the pines.
# - `growing.shared_flowers`, `growing.bushes()`, `growing.loose_near(x, z)`: for animals, and for petals and leaves that fly up.
# - `puddles.is_in(x, z)`, `puddles.sunk`, `Footing.felt_at(...)`: what someone stands on.
# - `footprints.leave(...)`, `splashes.plop(...)`, `.puddle(...)`, `.fling(...)`, `.struggle(...)`, and the signals of `splashes`.
# - `Crowd.SUN_ONLY`: the layer of what fires and lamps have no shadows of. They need it left out of their `shadow_caster_mask`.
#
# The light, `air_time`, `wind`, `season`, `snow_cover` and so on are global uniforms, which `game/sky` sets. This sets `sight` and
# `pushes_a` to `pushes_c`.

signal grown

# The share of all plants there is for each choice in the settings
const SHARES := { &"few": 0.3, &"some": 0.65, &"all": 1.0 }
# How wide the squares are that trees and rocks are drawn in, in metres
const SQUARE := 40.0
# Each kind of tree: the color some of them are tinted with, up to all of it, how far the wind bends them, where its branches are and
# how wide its trunk is (see `OutOfBranches.Plant`)
const TREES := {
	&"pine": { tint = "#d5e6c4", sways = 0.0018, shader = "pine", crown = Vector4(2.25, 0.8, 6.16, 1), trunk = 0.32 },
	&"oak": { tint = "#e6f0b8", sways = 0.0018, shader = "leafy", crown = Vector4(2.0, 1.9, 4.7, 0), trunk = 0.3, tints = SeasonLook.OAK },
	&"birch": { tint = "#f1f3ea", sways = 0.0024, shader = "leafy", crown = Vector4(1.15, 2.2, 5.35, 0), trunk = 0.16, tints = SeasonLook.BIRCH },
	&"oldTree": { tint = "#ffffff", sways = 0.0004, shader = "leafy", crown = Vector4(4.8, 3.8, 9.4, 0), trunk = 1.1, tints = SeasonLook.OLD_TREE, shape = &"old-tree" },
}
# Snow lies where it's no steeper, from 0 for upright walls to 1
const LEAVES_STEEP := 0.3
const SHAPES := "res://made/nature.res"
const ROCKS := 5
const ROCK_COLOR := "#9ba1a8"
const ROCK_TINT := "#d8c9b4"
# People stand on rocks, so those only give way this far in front of them, in metres
const ROCK_CLOSEST := 1.0
# How much further than a roof goes nothing grows, in metres, and how far into the clearing around a fire grass does
const EAVES := 0.08
const GRASS_COMES := 2.0
# How much of a bush there's no grass under, as a share of its size, in metres
const UNDER_BUSH := 0.42
# How long it works on an island in each frame while it's made, in milliseconds
const WORKS := 12.0

var land: Land
var plants_shown := &"all"
var plants: StringName:
	get: return plants_shown
	set(value):
		plants_shown = value
		_set_amount()
var season := &"summer":
	set(value):
		season = value
		growing.set_nature(value)
var maps := GroundMaps.new()
var giving_way := GivingWay.new()
var rustle := Rustle.new()
var stirs := Stirs.new()
var slides := Slides.new()
var terrain := Terrain.new()
var sea := Sea.new()
var puddles := Puddles.new()
var growing := Plants.new()
var grass := Grass.new()
var footprints := Footprints.new()
var splashes := Splashes.new()
# Whether the ground, the water, the trees and the rocks are there, and all of it
var can_be_seen := false
var is_made := false

func make(its_land: Land, milliseconds := WORKS) -> void:
	await make_ground(its_land, Callable(), milliseconds)
	await grow(milliseconds)

# `progress` gets numbers from 0 to 1, and may be left out
func make_ground(its_land: Land, progress := Callable(), milliseconds := WORKS) -> void:
	land = its_land
	var shapes: NatureShapes = load(SHAPES)
	var pause := Pause.new(milliseconds)
	_set_amount()
	var tell := func(share: float) -> void: if progress.is_valid(): progress.call(share)
	await maps.make(land, pause)
	tell.call(0.5)
	terrain.name = "Terrain"
	add_child(terrain)
	await terrain.make(maps, pause)
	sea.name = "Sea"
	add_child(sea)
	await sea.make(maps, pause)
	footprints.name = "Footprints"
	add_child(footprints)
	footprints.make(land)
	splashes.name = "Splashes"
	add_child(splashes)
	splashes.make(land)
	splashes.puddles = puddles
	tell.call(0.6)
	for kind: StringName in TREES: await _stand(_tree(kind, shapes), kind, 0, TREES[kind].tint, pause)
	var rock := _rock("rock")
	var clear_rock := _rock("rock_clear")
	for shape in ROCKS:
		var look := Crowd.Look.new()
		look.mesh = shapes.meshes[StringName("rock%d" % shape)]
		look.whole = rock
		look.clear = clear_rock
		look.has_shadow = true
		await _stand(look, &"rock", shape, ROCK_TINT, pause)
	can_be_seen = true
	tell.call(1.0)

# Someone may already walk around on it
func grow(milliseconds := Pause.SPARE) -> void:
	var shapes: NatureShapes = load(SHAPES)
	var pause := Pause.new(milliseconds)
	puddles.name = "Puddles"
	add_child(puddles)
	await puddles.make(land, pause)
	growing.name = "Growing"
	add_child(growing)
	await growing.make(land, shapes, pause, giving_way)
	stirs.settle(growing.shared_bushes())
	slides.settle(land.props)
	await _clear(pause)
	grass.name = "Grass"
	add_child(grass)
	await grass.make(maps, shapes, pause)
	is_made = true
	grown.emit()

func _set_amount() -> void:
	growing.set_amount(SHARES[plants_shown])
	grass.set_amount(SHARES[plants_shown])

func _tree(kind: StringName, shapes: NatureShapes) -> Crowd.Look:
	var about: Dictionary = TREES[kind]
	var shape: StringName = about.get("shape", kind)
	var look := Crowd.Look.new()
	look.mesh = shapes.meshes[shape]
	look.crown = about.crown
	look.trunk = about.trunk
	look.has_shadow = true
	look.whole = _material(about.shader, { sways = about.sways, steep = LEAVES_STEEP }, about.get("tints", {}))
	look.clear = _material(about.shader + "_clear", { sways = about.sways, steep = LEAVES_STEEP }, about.get("tints", {}))
	if shapes.meshes.has(shape + "-shadow"):
		look.caster = shapes.meshes[shape + "-shadow"]
		look.caster_material = _material("leafy_shadow", { sways = about.sways })
	return look

func _rock(shader: String) -> ShaderMaterial: return _material(shader, { color = Paints.plain(Color(ROCK_COLOR)), closest = ROCK_CLOSEST })

func _material(shader: String, values := {}, tints := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://game/island/%s.gdshader" % shader)
	for name: String in values: material.set_shader_parameter(name, values[name])
	if tints: SeasonLook.tint(material, tints)
	return material

# All props of one kind and shape, each tinted a little
func _stand(look: Crowd.Look, kind: StringName, shape: int, tint: String, pause: Pause) -> void:
	look.square = SQUARE
	var crowd := Crowd.new(look)
	var tinted := SeasonLook.linear(tint)
	for prop in land.props:
		if prop.kind == kind and prop.shape == shape: crowd.add(prop.x, prop.y, prop.z, prop.rotation, prop.scale, Color.WHITE.lerp(tinted, fmod(crowd.count * 0.37, 1)))
	crowd.finish(giving_way)
	crowd.name = kind + (str(shape) if shape else "")
	add_child(crowd)
	if pause.is_due(): await pause.over()

# No grass comes through what stands or lies on the ground
func _clear(pause: Pause) -> void:
	for prop in land.props:
		if pause.is_due(): await pause.over()
		match prop.kind:
			&"log":
				for along: float in Plants.LOGS:
					var at := prop.beside(prop.rotation + PI / 2, along * prop.scale)
					maps.keep_round_clear(at.x, at.z, Plants.LOGS_WIDE * prop.scale)
			&"tent", &"shelter": maps.keep_clear(prop.x, prop.z, 4.5 * prop.scale, _outside_roof.bind(prop))
			&"stone": maps.keep_round_clear(prop.x, prop.z, prop.radius)
	for spring in land.springs: maps.keep_round_clear(spring.x, spring.z, Spot.SPRING.radius + Spot.SPRING.shore)
	for spot in land.spots:
		if spot.kind == &"wreck":
			for along: float in [-0.75, -0.25, 0.25, 0.75]:
				var at := spot.beside(spot.heading, along * Spot.WRECK.half)
				maps.keep_round_clear(at.x, at.z, Spot.WRECK.wide)
		elif Spot.STANDS.has(spot.kind): maps.keep_round_clear(spot.x, spot.z, Spot.STANDS[spot.kind].radius)
	for deck in land.decks:
		if pause.is_due(): await pause.over()
		var middle := deck.middle()
		maps.keep_clear(middle.x, middle.z, deck.length / 2 + deck.half, _outside_deck.bind(deck))
	maps.keep_round_clear(0, 0, land.clearing - GRASS_COMES)
	for camp in land.hangouts: maps.keep_round_clear(camp.x, camp.z, camp.clearing - GRASS_COMES)
	if pause.is_due(): await pause.over()
	for kind in growing.kinds:
		if kind.name != &"bush" and kind.name != &"berries": continue
		for i in kind.tops.size():
			maps.keep_round_clear(kind.tops[i].x, kind.tops[i].z, kind.reaches[i] / 0.5 * UNDER_BUSH)
			if pause.is_due(): await pause.over()
	maps.finish_clear()

static func _outside_roof(x: float, z: float, prop: Prop) -> float: return Roofs.outside(prop, x, z, EAVES)

static func _outside_deck(x: float, z: float, deck: Deck) -> float:
	var dx := x - deck.x
	var dz := z - deck.z
	var along := dx * deck.ahead + dz * deck.aside
	return maxf(maxf(-along, along - deck.length), absf(dx * deck.aside - dz * deck.ahead) - deck.half)

# Keeps the snow away from one of `land.fires`, by how much it burns, from 0 to 1
func melt(fire: int, x: float, z: float, burns: float) -> void: terrain.melt(fire, x, z, burns)

func update(seconds: float, visitors: Dictionary, camera: Camera3D, eyes: Vector3, weather_now: WeatherNow) -> void:
	if not can_be_seen: return
	var from := camera.global_position
	RenderingServer.global_shader_parameter_set("sight", -(camera.global_transform.affine_inverse() * eyes))
	stirs.update()
	slides.update(eyes, weather_now.snow_cover)
	rustle.update(seconds, visitors, eyes, stirs.going)
	giving_way.look(from, eyes)
	giving_way.branches.look(seconds, camera.global_transform)
	grass.look(from)
	sea.follow(from)
	sea.set_wind(weather_now.wind)
	puddles.update(weather_now.puddles, weather_now.snow_cover)
	splashes.view = camera.global_transform
	splashes.follow(visitors, seconds)
	splashes.update(seconds)
