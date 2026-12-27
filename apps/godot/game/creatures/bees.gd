class_name Bees
extends Flock
# They hover over a flower for a moment, and then over the next one

const TINTS: Array[String] = ["#ffffff"]
const SEEN := 16.0
const ROOM := 0.12
const FLIES := Vector3(0.35, 0.6, 70)
const PACE := 2.2
const AGILITY := 5.0
const STAYS_FOR := Vector2(2, 5)
# How far above a flower it hovers, and how far around that, in metres
const ABOVE := 0.09
const HOVERS := Vector3(0.09, 0.05, 0.09)
# It goes to the closest of so many, but not to the one it's at
const LOOKS_AT := 6
const SAME := 0.3

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("bees", its_creatures, SEEN, ROOM, material)

func move(critter: Critter, seconds: float) -> bool:
	hold(critter, FLIES)
	critter.left -= seconds
	if critter.left <= 0: _think(critter)
	var hover := creatures.time * 2 + critter.size * 40
	critter.target = critter.home + Vector3(sin(hover), sin(hover * 1.7), cos(hover * 0.8)) * HOVERS
	critter.target.y += ABOVE
	var before := critter.at
	critter.fly(seconds, PACE, AGILITY)
	if stop_at_roof(critter, before): critter.left = 0
	go_around(critter, seconds)
	# Someone is on its flower
	if critter.around and critter.left > 1 and creatures.is_taken(critter.home, room): critter.left = 0
	return true

func _think(critter: Critter) -> void:
	critter.left = randf_range(STAYS_FOR.x, STAYS_FOR.y)
	var closest := INF
	for i in LOOKS_AT:
		var flower := creatures.flower_map.pick(critter.home, critter.home)
		var far := flower.distance_to(critter.at)
		if far < SAME or far > closest or creatures.is_taken(flower, room * STAYS) or not creatures.is_clear(critter.at, flower, critter): continue
		closest = far
		critter.home = flower
