class_name CampNow
extends RefCounted
# What it's like at the camp by the server: the sky, the season and the weather that everyone there has in common, whatever someone
# picked for their own eyes. `Heaven` is what the player sees. What characters do is up to this one, or they would do something else
# on each screen.

# How often it looks at most of it, in seconds
const LOOKS := 0.2
# From this much haze on, from 0 to 1, nobody sees what's far up in the sky
const HAZE := 0.5
# How dark it has to be for northern lights to begin, and to be all there, from 0 to 1
const AURORAS := Vector2(0.7, 1.0)

var hour := 12.0
# With holidays, and what nature is like meanwhile
var season := "summer"
var nature := "summer"
# As `Weather` calls it, how many spells of it there were, and what that means by now
var weather := "clear"
var spell := 0
var weather_now := WeatherNow.new()
# When it began to be like that, on the server's clock in ms, as far as that's known
var weather_since := 0.0
# How dark it is, and how strong northern lights are, from 0 to 1
var dark := 0.0
var aurora := 0.0
# The last one, or empty: see `Weather.lightning_at`
var lightning := {}
var _owed := INF


# Whoever comes to a camp finds everything as the weather before left it
func arrive() -> void:
	weather_now = WeatherNow.new()
	_owed = INF


# `now` is the server's clock in ms. Whether it looked again: only lightning can't wait for that.
func follow(sky: Dictionary, now: float, seconds: float) -> bool:
	if weather_now.is_stormy(): lightning = Weather.lightning_at(sky.weather, now)
	elif lightning: lightning = {}
	_owed += seconds
	if _owed < LOOKS: return false
	hour = CampTime.hour_at(sky.time, now)
	season = sky.season.season
	nature = Season.nature_of(season)
	spell = Weather.spell_at(sky.weather, now)
	var is_now := Weather.weather_at(sky.weather, season, now)
	if is_now != weather: weather_since = now if sky.weather.picked else float(sky.weather.since + (spell - int(sky.weather.spell)) * sky.weather.length)
	weather = is_now
	dark = Daylight.dark_at(hour)
	if not weather_now.started:
		for ago in range(WeatherNow.SETTLED_AFTER, 0, -1): _change(Weather.weather_at(sky.weather, season, now - ago * 1000.0), 1.0)
	_change(weather, 0.0 if is_inf(_owed) else _owed)
	_owed = 0.0
	var kind := "none"
	if sky.weather.auroras == "always": kind = "always"
	elif sky.weather.auroras != "never" and CampTime.has_aurora(sky.time, now): kind = "clear"
	aurora = smoothstep(AURORAS.x, AURORAS.y, dark) * Aurora.seen_in(kind, weather_now.overcast, weather_now.haze)
	return true


# Without a camp nobody else sees what the player's character does, so it may as well go along with what they see
func imagine(its_hour: float, its_season: String, its_weather: String, seconds: float) -> void:
	hour = its_hour
	season = its_season
	nature = Season.nature_of(season)
	weather = its_weather
	lightning = {}
	dark = Daylight.dark_at(hour)
	aurora = 0.0
	_change(weather, seconds)


func _change(to: String, seconds: float) -> void:
	weather_now.update(to, seconds, -1.0, 0.0, false, Heaven.WINTER_SNOW if nature == "winter" else 0.0)


# How full the puddles are, from 0 to 1
func puddles() -> float: return weather_now.puddles * (1.0 - weather_now.snow_cover)


# Whether what's far up can be seen
func is_clear() -> bool: return weather_now.haze < HAZE


# How bad the weather is for small animals, from 0 to 1 when they stay at home
func shelters() -> float:
	if nature == "winter": return 1.0
	return maxf(maxf(weather_now.rain, weather_now.snow), weather_now.snow_cover)
