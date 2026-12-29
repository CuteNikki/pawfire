class_name Wind
# The wind for whatever isn't moved by a shader: ears and tails, torches, eggs on strings, leaves and flakes. The same gusts as in
# game/sky/wind.gdshaderinc, which says more about them, on the server's clock and so the same for everyone.
#
#   Wind.at(place)          # which way it blows there and how hard right now, as a Vector2 of x and z. 1 is about 8 m/s.
#   Wind.gust_at(place)     # from 0 in a lull to 1 in the middle of a gust, however hard it blows
#   Wind.strength           # how hard it blows on average, from 0 to about 1.25 in a blizzard

const WAY := Vector2(0.864533, 0.502577)
const A_ROUND := TAU / 7200.0
const FRONTS := 1467
# A blizzard is harder than a storm
const IN_SNOW := 0.25
# What's left of it for those who want less motion
const CALMER := 0.35

static var strength := 0.0
# The same without less motion, for what has to land in the same spot on every screen
static var whole := 0.0

# Once a frame, by the sky
static func follow(weather: WeatherNow) -> void:
	whole = weather.wind * (1.0 + weather.snow * weather.wind * IN_SNOW)
	strength = whole * (CALMER if WeatherNow.less_motion else 1.0)

# `time` is on the clock of `SharedTime.short`
static func gust_at(place: Vector3, time := SharedTime.short()) -> float:
	var along := place.x * WAY.x + place.z * WAY.y
	var across := place.z * WAY.x - place.x * WAY.y
	var front := sin(front_at(place, time))
	var lull := sin(along * 0.027 - time * 252.0 * A_ROUND)
	var eddy := sin(along * 0.52 + across * 0.33 - time * 4870.0 * A_ROUND)
	return clampf(0.5 + front * 0.28 + lull * 0.17 + eddy * 0.1, 0.0, 1.0)

# Which gust is there and how far it has come, in radians: each is `TAU` long, with its lull a quarter of that before a whole one. They come one
# after the other, about 12 a minute, and there are `FRONTS` of them until the clock starts over.
static func front_at(place: Vector3, time := SharedTime.short()) -> float:
	var along := place.x * WAY.x + place.z * WAY.y
	var across := place.z * WAY.x - place.x * WAY.y
	return along * 0.16 - time * FRONTS * A_ROUND + sin(across * 0.07 + time * 126.0 * A_ROUND) * 1.4

static func blows_at(place: Vector3) -> float: return strength * (0.3 + 1.2 * gust_at(place))

# What blew, or will blow, at a moment on the clock of `SharedTime.exact`, whatever the settings say
static func blew_at(place: Vector3, moment: float) -> float: return whole * (0.3 + 1.2 * gust_at(place, fposmod(moment, SharedTime.STARTS_OVER)))

static func at(place: Vector3) -> Vector2: return WAY * blows_at(place)
