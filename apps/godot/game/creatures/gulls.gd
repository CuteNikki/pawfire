class_name Gulls
extends Flock
# Wide circles over the sea, with a few beats now and then

const TINTS: Array[String] = ["#ffffff"]
const COUNT := 9
# How far from the middle they circle, as shares of half the island, and how high, in metres
const LEAST := 0.35
const MOST := 0.85
const HEIGHT := Vector2(12, 19)
const BOBS := 1.4
# In m/s, and how far the middle of their circles is from that of the island
const PACE := 4.2
const ASIDE := 8.0
# How far above the treetops they stay, and how far next to their way they look for some, in metres
const ABOVE := 1.2
const ASIDE_OF := 2.0
const GLIDES := Vector3(0.14, 0.55, 8)

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("gulls", its_creatures, EVERYWHERE, 0.0, material)

# So high up that it gets over everything on its way
func plan(number: int) -> Trip:
	var height := chances_of([name, number]).between(HEIGHT.x, HEIGHT.y)
	var reach := _reach(number)
	for body in creatures.obstacles.bodies:
		if absf(Vector2(body.x, body.z - ASIDE).length() - reach) < body.reach + ASIDE_OF: height = maxf(height, body.y + body.high + BOBS + ABOVE)
	return Creatures.standing(Vector3(0, height, 0))

func _reach(number: int) -> float: return creatures.land.half * lerpf(LEAST, MOST, number / (COUNT - 1.0))

func move(critter: Critter, _seconds: float) -> bool:
	var time := SharedTime.exact
	var i := critter.number
	var reach := _reach(i)
	var way := 1 if i % 2 else -1
	var turn := time * PACE / reach * way + i * 1.9
	critter.at = Vector3(cos(turn) * reach, critter.home.y + sin(time * 0.35 + i) * BOBS, sin(turn) * reach + ASIDE)
	critter.heading = atan2(-sin(turn) * way, cos(turn) * way)
	var beats := maxf(0, sin(time * 0.5 + i * 2.3)) ** 2
	critter.wings = Vector3(GLIDES.x, GLIDES.y * beats, GLIDES.z)
	_flap(critter)
	return true
