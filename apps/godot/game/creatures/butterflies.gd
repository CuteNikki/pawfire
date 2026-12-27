class_name Butterflies
extends Flock
# They flutter around their flowers, sit down on some, and now and then on the head of someone who has been still for a while

const TINTS: Array[String] = ["#ffb347", "#8fc7ff", "#ff9ec4", "#fff3a8", "#c9a7ff", "#ffffff"]
const SEEN := 24.0
const ROOM := 0.2
# Beating to fly, and slowly opening and closing
const FLIES := Vector3(0.3, 0.95, 24)
const RESTS := Vector3(0.75, 0.55, 2.4)
const PACE := 1.5
const PACE_TO_HOST := 2.4
const AGILITY := 2.6
# How likely it sits down next, for how long, and how long it flies somewhere otherwise, in seconds
const SITS := 0.45
const SITS_FOR := Vector2(5, 9)
const FLIES_FOR := Vector2(1.5, 4)
# How far from a flower it flies, and how high above the ground, in metres
const ASIDE := 2.5
const HEIGHT := Vector2(0.6, 1.9)
const TRIES := 12
# Whoever moved in the last so many seconds scares one that sits this close, in metres
const CALM := 0.5
const SCARED := 1.3
# It never flies quite straight: how fast it drifts to all sides, in m/s
const LOOSE := 0.5
# This close to what it lands on it's there, in metres
const LANDS := 0.05
# When it visits a head: after how long of holding still, how close to flowers in metres, how long it stays and what's between
# visits, in seconds. If nobody is there to visit it looks again after a moment.
const STILL := 20.0
const FROM_FLOWERS := 4.0
const VISITS_FOR := Vector2(8, 25)
const VISITS_EVERY := Vector2(60, 180)
const LOOKS_AGAIN := 2.0
const MOVES := 0.3

# Who has one on their head, or on its way there
var host: Visitor
var _guest: Critter
var _leaves_in := 0.0
var next_visit := randf_range(VISITS_EVERY.x, VISITS_EVERY.y) / 2

func _init(its_creatures: Creatures, material: ShaderMaterial) -> void: super("butterflies", its_creatures, SEEN, ROOM, material)

func sits_on(visitor: Visitor) -> bool: return host != null and host == visitor and _guest.is_resting and _guest.awake > 0

func visit(seconds: float, is_bedtime: bool) -> void:
	if host:
		_leaves_in -= seconds
		if is_bedtime or _leaves_in <= 0 or host.still < MOVES or not host in creatures.people: _send_off()
		return
	next_visit -= seconds
	if next_visit > 0 or is_bedtime: return
	next_visit = LOOKS_AGAIN
	for visitor in creatures.people:
		# None of them leave their flowers for the beach, or the dock
		if visitor.still < STILL or not visitor.is_shown or not creatures.flower_map.has_near(visitor.at, FROM_FLOWERS): continue
		if Roofs.is_under(creatures.land, visitor.at.x, visitor.at.z, Creatures.ROOF_MARGIN): continue
		for critter in near:
			if not _guest or critter.at.distance_squared_to(visitor.at) < _guest.at.distance_squared_to(visitor.at): _guest = critter
		if not _guest: return
		host = visitor
		_leaves_in = randf_range(VISITS_FOR.x, VISITS_FOR.y)
		creatures.is_clear(_guest.at, host.at, _guest)
		return

func _send_off() -> void:
	_guest.is_resting = false
	_guest.lands = false
	_guest.target = _guest.at + Vector3(randf_range(-3, 3), 1.2, randf_range(-3, 3))
	_guest.left = 2
	# With a start, faster than whoever jumps up under it
	_guest.speed = Vector3(0, 2.5, 0)
	_guest = null
	host = null
	next_visit = randf_range(VISITS_EVERY.x, VISITS_EVERY.y)

func move(critter: Critter, seconds: float) -> bool:
	var to := host if critter == _guest else null
	if to:
		critter.target = to.head
		critter.is_resting = critter.at.distance_to(critter.target) < LANDS
		if critter.is_resting: critter.at = critter.target
	else:
		critter.left -= seconds
		if critter.is_resting and critter.left > 0:
			for visitor in critter.around:
				if (visitor.still < CALM and visitor.beside(critter.at) < SCARED) or (visitor.is_shown and visitor.away_from(critter.at) < room): critter.left = 0
		if critter.left <= 0: _think(critter)
		elif critter.lands and not critter.is_resting and critter.at.distance_to(critter.target) < LANDS: critter.is_resting = true
	if critter.is_resting:
		hold(critter, RESTS)
		critter.speed = Vector3.ZERO
		return to != null
	hold(critter, FLIES)
	var before := critter.at
	var distance := critter.fly(seconds, PACE_TO_HOST if to else PACE, AGILITY)
	# Until it's about to land
	var loose := minf(1, distance) * LOOSE * seconds
	var time := creatures.time
	critter.at += Vector3(sin(time * 3.1 + critter.number), cos(time * 12), cos(time * 2.7 + critter.number * 2)) * loose
	if stop_at_roof(critter, before):
		critter.left = 0
		if to: _leaves_in = 0
	# The closer it is to the head it sits down on, the less room it needs there
	go_around(critter, seconds, to, minf(room, (critter.at.distance_to(critter.target) - LANDS) / 2))
	return true

func _think(critter: Critter) -> void:
	critter.lands = not critter.is_resting and randf() < SITS
	critter.is_resting = false
	for i in TRIES:
		var flower := creatures.flower_map.pick(critter.home, critter.home)
		var there := flower + Vector3.UP * 0.02
		if not critter.lands:
			there += Vector3(randf_range(-ASIDE, ASIDE), 0, randf_range(-ASIDE, ASIDE))
			there.y = creatures.land.floor_height(there.x, there.z) + randf_range(HEIGHT.x, HEIGHT.y)
		if creatures.is_taken(there, room * STAYS) or not creatures.is_clear(critter.at, there, critter): continue
		critter.target = there
		critter.home = flower
		break
	critter.left = randf_range(SITS_FOR.x, SITS_FOR.y) if critter.lands else randf_range(FLIES_FOR.x, FLIES_FOR.y)
