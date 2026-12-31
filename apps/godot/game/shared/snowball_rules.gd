class_name SnowballRules
# packages/shared/src/play/snowballs.ts: how snowballs fly. What one hits on its way is up to SnowballLanding, which needs the land.

# How fast they are thrown and pulled down, in m/s and m/s^2: 27 metres far at most where it's flat
const SPEED := 17.0
const GRAVITY := 11.0
const RADIUS := 0.075
# How long it takes to make one, and to throw it after that, in seconds
const SCOOP := 0.6
const WIND_UP := 0.16
# How high above someone's feet it leaves their paw, how far ahead of them and to their right, in metres
const HIGH := 0.95
const AHEAD := 0.3
const ASIDE := 0.16
# How far from someone their paw can be, in metres
const PAW_REACH := 2.0
# How close to where the server last heard of someone a ball has to come to have hit them, in metres
const CLOSE_ENOUGH := 2.2
# Nobody throws one so far that it takes longer than this, in seconds
const LONGEST_THROW := 5.0
# How often it's worked out where one is, in seconds
const TICK := 1.0 / 120
# A little more speed than there can be, for what gets lost on the way
const SPEED_ROOM := 1.02
# Above this there's snow on the ground, and further than this above that nobody reaches it, in metres
const SNOW_FROM := 0.23
const SNOW_REACH := 0.12

# Whether there's snow at someone's feet
static func has_snow(land: Land, season: String, at: Vector3) -> bool:
	if Season.nature_of(season) != "winter": return false
	var ground := land.terrain_height(at.x, at.z)
	return ground > SNOW_FROM and absf(at.y - ground) < SNOW_REACH and land.in_spring(at.x, at.y, at.z) == 0

# Whether someone at a spot could throw one like that
static func can_throw(from: Vector3, velocity: Vector3, at: Vector3) -> bool:
	return from.distance_to(at + Vector3(0, HIGH, 0)) < PAW_REACH and velocity.length() < SPEED * SPEED_ROOM

# Where it is so many seconds after it left the paw
static func flight_at(from: Vector3, velocity: Vector3, time: float) -> Vector3:
	return from + velocity * time - Vector3(0, GRAVITY * time * time / 2, 0)

# How to throw it for it to get to a spot in the lowest arc, or null if that's too far
static func aim_at(from: Vector3, to: Vector3) -> Variant:
	var way := to - from
	var far := maxf(0.01, Vector2(way.x, way.z).length())
	var squared := SPEED * SPEED
	var root := squared * squared - GRAVITY * (GRAVITY * far * far + 2 * way.y * squared)
	if root < 0: return null
	var up := atan((squared - sqrt(root)) / (GRAVITY * far))
	var flat := cos(up) * SPEED
	return Vector3(way.x / far * flat, sin(up) * SPEED, way.z / far * flat)

# Whether it may have hit someone by now, `since` seconds after it was thrown, as others see each other a moment late
static func may_hit(from: Vector3, velocity: Vector3, since: float, at: Vector3) -> bool:
	var time := 0.0
	while time < minf(since, LONGEST_THROW):
		if flight_at(from, velocity, time).distance_to(at + Vector3(0, HIGH / 2, 0)) < CLOSE_ENOUGH: return true
		time += TICK * 3
	return false
