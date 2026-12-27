class_name IslandScene
extends Node3D
# Everything that belongs to one island, and is made anew for the next one (world.ts)

# How much of the way to a finished island each part takes
const GROWS := 0.4
const NATURE := 0.4

var land: Land
var nature := Nature.new()
var things := Things.new()
var creatures := Creatures.new()
var boards := Boards.new()

# `progress` gets numbers from 0 to 1
func make(its_land: Land, lamps: Lamps, season: String, progress: Callable) -> void:
	land = its_land
	nature.plants = Settings.of(&"plants")
	nature.season = StringName(Season.nature_of(season))
	things.season = StringName(season)
	things.shows_animals = Settings.of(&"animals")
	for part: Node3D in [nature, things, creatures, boards]: add_child(part)
	await nature.make(land, func(part: float) -> void: progress.call(GROWS + part * NATURE))
	await things.make(land, Extras.new(land), lamps)
	things.melts = nature.melt
	creatures.flowers = nature.growing.flowers
	creatures.log_top = things.log_top
	@warning_ignore("redundant_await")
	await creatures.make(land)
	boards.make(land)
	progress.call(1.0)
