class_name Dragonflies
extends Flock
# Along the shore: a quick dash, and then one hangs still in the air

const TINTS: Array[String] = ["#6fd3e8", "#7fa8ff", "#74dba0"]
const SEEN := 24.0
const ROOM := 0.22
const FLIES := Vector3(0, 0.35, 60)
const PACE := 6.0
const AGILITY := 7.0
const STAYS_FOR := Vector2(0.8, 3)
# How far it gets from where it lives, and how high above the ground or the water, in metres
const ASIDE := 4.0
const HEIGHT := Vector2(0.45, 1.3)

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("dragonflies", its_creatures, SEEN, ROOM, material)

func move(critter: Critter, seconds: float) -> bool:
	hold(critter, FLIES)
	critter.left -= seconds
	if critter.left <= 0:
		critter.left = randf_range(STAYS_FOR.x, STAYS_FOR.y)
		var there := critter.home + Vector3(randf_range(-ASIDE, ASIDE), 0, randf_range(-ASIDE, ASIDE))
		there.y = maxf(0, creatures.land.floor_height(there.x, there.z)) + randf_range(HEIGHT.x, HEIGHT.y)
		if not creatures.is_taken(there, room * STAYS) and creatures.is_clear(critter.at, there, critter): critter.target = there
	var before := critter.at
	critter.fly(seconds, PACE, AGILITY)
	if stop_at_roof(critter, before): critter.left = 0
	go_around(critter, seconds)
	return true
