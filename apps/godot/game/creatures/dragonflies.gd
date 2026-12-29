class_name Dragonflies
extends Flock
# Along the shore: a quick dash, and then one hangs still in the air

const TINTS: Array[String] = ["#6fd3e8", "#7fa8ff", "#74dba0"]
const SEEN := 24.0
const ROOM := 0.22
const FLIES := Vector3(0, 0.35, 60)
const PACE := 6.0
const AGILITY := 7.0
# To how many places it goes, how fast it gets there, in metres a second, and how long it stays, in seconds
const STOPS := 16
const GETS_THERE := 4.0
const STAYS_FOR := Vector2(0.6, 2.6)
const TRIES := 12
# How far from everything its way leads, and where it stops, and how close it gets when it left that, in metres
const CLEAR := 0.35
const CLEAR_AT_ENDS := 0.25
const CLOSEST := 0.15
# How far it gets from where it lives, and how high above the ground or the water, in metres
const ASIDE := 4.0
const HEIGHT := Vector2(0.45, 1.3)

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("dragonflies", its_creatures, SEEN, ROOM, material)

func plan(number: int) -> Trip:
	var random := chances_of([name, number])
	var home := creatures.find_shore(random)
	var trip := Trip.new()
	var from := Vector3(home.x, maxf(0, home.y) + HEIGHT.x, home.z)
	for i in STOPS:
		for k in TRIES:
			var there := home + Vector3(random.between(-ASIDE, ASIDE), 0, 0)
			there.z += random.between(-ASIDE, ASIDE)
			there.y = maxf(0, creatures.land.floor_height(there.x, there.z)) + random.between(HEIGHT.x, HEIGHT.y)
			if not creatures.obstacles.is_way_open(from, there, CLEAR, CLEAR_AT_ENDS): continue
			from = there
			break
		trip.add(from, random.between(STAYS_FOR.x, STAYS_FOR.y))
	return trip.finish(GETS_THERE, random.next())

func move(critter: Critter, seconds: float) -> bool:
	hold(critter, FLIES)
	head(critter)
	critter.fly(seconds, PACE, AGILITY)
	stay_out(critter, seconds, CLOSEST)
	go_around(critter, seconds)
	return true
