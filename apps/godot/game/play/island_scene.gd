class_name IslandScene
extends Node3D
# Everything that belongs to one island, and is made anew for the next one (world.ts)

# How much of the way to a finished island each part takes
const GROWS := 0.4
const NATURE := 0.4
# From here on it's what someone has put there
const SCENERY := GROWS + NATURE
# How long it works in each frame while nothing else is to be seen, in milliseconds
const HURRIES := 40.0

signal grown

var land: Land
var nature := Nature.new()
var things := Things.new()
var creatures := Creatures.new()
var boards := Boards.new()
var is_grown := false

# Until people can walk around on it. Plants, grass and animals come up after that, with `grow`. `progress` gets numbers from 0 to 1.
func make(its_land: Land, lamps: Lamps, season: String, progress: Callable, hurries: bool) -> void:
	land = its_land
	nature.plants = Settings.of(&"plants")
	nature.season = StringName(Season.nature_of(season))
	things.season = StringName(season)
	things.shows_animals = Settings.of(&"animals")
	for part: Node3D in [nature, things, creatures, boards]: add_child(part)
	var nature_tells := func(part: float) -> void: progress.call(GROWS + part * NATURE)
	await nature.make_ground(land, nature_tells, HURRIES if hurries else Nature.WORKS)
	await things.make(land, Extras.new(land), lamps, HURRIES if hurries else Things.WORKS, func(part: float) -> void: progress.call(SCENERY + part * (1.0 - SCENERY)))
	things.melts = nature.melt
	creatures.log_top = things.log_top
	boards.make(land)
	progress.call(1.0)

func grow() -> void:
	await nature.grow()
	# They have to know where the bushes are to get around them
	creatures.bushes = nature.growing.bushes()
	creatures.flowers = nature.growing.shared_flowers
	await creatures.make(land, Pause.SPARE)
	is_grown = true
	grown.emit()

# Goes away once it's done growing, as that can't end halfway
func leave() -> void:
	visible = false
	if not is_grown: await grown
	queue_free()
