class_name Heaven
extends Node3D
# Light, air, weather and everything in the distance (sky.ts, and what game.ts does with the weather).
#
#   var heaven := Heaven.new()
#   add_child(heaven)
#   heaven.set_shadows("simple", "usual")      # as in the settings: off, static, simple or fine, and near, usual or far
#   # Before every picture:
#   heaven.hour = 18.5                          # the time of day, up to 24
#   heaven.weather = "storm"                    # one of `WeatherNow.CONDITIONS`
#   heaven.lightning = { ago = 120.0, turn = 1.0, far = 0.2, shape = 7 }   # the last one, or empty: `Weather.lightning_at`
#   heaven.season = "winter"                    # or a holiday, such as "pride", which has a rainbow
#   heaven.aurora = "clear"                     # "none", in "clear" nights, or "always": see `Aurora.seen_in`
#   heaven.now = clock.now()                    # the server's clock in ms, for what everyone sees at the same time
#   SharedTime.follow(clock.now(), seconds)     # and for everything that moves by itself
#   heaven.update(seconds, eyes, camera)        # where the player looks at, whom the shadows are around, and the Camera3D
# Instead of the first five, `heaven.follow(sky, now)` takes the camp's sky as `CampSky` keeps it, and works them out.
#
# For another island: `heaven.settle(Here.land, nature.growing.shared_flowers, nature.puddles)`.
# `heaven.particles` is the share of all particles from the settings, `heaven.feet` tells what everyone's feet do, and
# `heaven.flying.burst(...)` is for snowballs.
#
# What it knows then: `dark` from 0 by day to 1 at night, `weather_now` with the rain, the wind, the snow on the ground and how
# bright lightning is, `daylight` with all colors, and `sight`, up to where anything can be seen. It sets all global uniforms of
# the light, the haze, the weather and the seasons, which shaders and nobody else read.

const DOME := "res://game/sky/dome.gdshader"
const ISLANDS := "res://made/far-islands.res"
const ISLANDS_SHADER := "res://game/sky/far_islands.gdshader"

# What an aurora does to the light that comes from the sky: its color, how much of it, and how much brighter it gets
const AURORA_COLOR := "#5ff0a8"
const AURORA_SHARE := 0.5
const AURORA_BRIGHTER := 0.15
# From where on things fade into the distance, and where they're gone, in metres: usually, and in thick fog. From high up,
# people see further, by so much for every metre. That is what brings the end of the sea close to the horizon.
const CLEAR_NEAR := 45.0
const CLEAR_FAR := 260.0
const CLEAR_NEAR_RISES := 5.0
const CLEAR_FAR_RISES := 20.0
const FOG_NEAR := 2.5
const FOG_FAR := 46.0
const FOG_NEAR_RISES := 0.06
const FOG_FAR_RISES := 0.21
# Below this, in metres, it's as usual, with the camera above a player on a hill. Above the other, it stays the same.
const ABOVE_FROM := 14.0
const ABOVE_TO := 126.0
# How high up the clouds light up around lightning, seen from below, in radians
const GLOWS_AT := 0.42
# How much brighter a flash makes the light that gets everywhere, and the haze
const LIT_AIR := 2.6
const LIT_HAZE := 0.4
# A rainbow over the woods behind the camp: how far below the horizon its middle is, in radians, and how bright it is
const RAINBOW_BELOW := 0.2
const RAINBOW_BRIGHT := 0.55
# The haze in front of the other islands is painted in this color, which the time of day then changes
const HAZE_PAINT := "#fde3bf"
# How far away the other islands are, and how far away they seem to be for someone who moves, in metres. They stand at this share
# of the way to where the sea is gone, however high up it's seen from.
const ISLANDS_AWAY := 380.0
const ISLANDS_SEEM := 2500.0
const ISLANDS_STAND := 0.85
const ISLANDS_GONE := 0.98
const ISLANDS_PRIORITY := -127
# Drawn after everything else that's solid, as it would be worked out for the whole picture otherwise, also where nobody sees it
const LAST := 127
# How much snow there always is in winter, from 0 to 1
const WINTER_SNOW := 0.92
# How often the colors of the light and the sky are worked out while they only go along with the time of day, in seconds. Nobody sees
# such small steps. While they are further behind than this, as after the weather has changed, it's for every picture.
const COLORS_EVERY := 1.0 / 20.0
const BEHIND := 0.05
# How much more haze there has to be for that
const HAZIER := 0.002
const EVERYWHERE := AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

var hour := 12.0
var weather := "clear"
var lightning := {}
var season := "summer"
var aurora := "none"
# While the player's cat poses in the menu the sky is always nice, but snow stays where it is
var is_posing := false
# The server's clock, in ms
var now := 0.0
# The island, or null for none
var land: Land
# Which way the rainbow is from the middle of the island: where the Christmas tree would stand
var rainbow_at := Vector2(0, -1)
# The share of all particles that there are, from 0 to 1
var particles := 1.0

var daylight := Daylight.new()
var weather_now := WeatherNow.new()
var season_now := SeasonNow.new()
var clouds := Clouds.new()
var curtains := Aurora.new()
var bolt := LightningBolt.new()
var sun := SunShadows.new()
var precipitation := Precipitation.new()
var flying := Particles.new()
var feet := Feet.new(flying)
var fireflies := Fireflies.new()
# Only there while it's their time of the year, and once the browser is ready to draw them
var fireworks: Fireworks
var hearts: FloatingHearts
var _wanted := ""
var _prepared := ""
# Whether that's another camp than a moment ago, where nothing is left of the sky before
var _has_arrived := false
var _celebrated_at := NAN
var dome := ShaderMaterial.new()
var islands := MeshInstance3D.new()
var islands_material := ShaderMaterial.new()
var rainbow := 0.0
# Up to where anything can be seen, in metres
var sight := CLEAR_FAR
# The global uniforms as they are now
var values := {}
var aurora_color := Color(AURORA_COLOR).srgb_to_linear()
var haze_paint := Color(HAZE_PAINT).srgb_to_linear()

# How long the colors haven't been worked out, and what the haze and the flash were then
var _owed := 0.0
var _haze := -1.0
var _flash := 0.0

# How dark it is, from 0 by day to 1 at night
var dark: float:
	get: return daylight.light.amounts[Daylight.DARK]

func _init() -> void:
	dome.shader = load(DOME)
	dome.render_priority = LAST
	var sky := MeshInstance3D.new()
	sky.mesh = make_triangle()
	islands.mesh = load(ISLANDS)
	islands_material.shader = load(ISLANDS_SHADER)
	islands_material.render_priority = ISLANDS_PRIORITY
	for node: MeshInstance3D in [sky, islands]:
		node.material_override = dome if node == sky else islands_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = EVERYWHERE
	for part: Node in [sky, islands, clouds, curtains, bolt, sun, precipitation, flying, fireflies]: add_child(part)

# One that covers the whole picture
static func make_triangle() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(3, -1, 0), Vector3(-1, 3, 0)])
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

func has_shadows() -> bool: return sun.shadow_enabled

func set_shadows(shadows: String, distance := "usual") -> void:
	sun.set_kind(shadows, distance)
	# Whoever moves has none of their own then
	ContactShadow.under_everyone = shadows == "off" or shadows == "static"

# What a camp's sky is like at a moment on the server's clock, the same for everyone. `own` has what the player picked for
# themselves in the settings, if anything: an hour, a weather, a season, and "on" or "off" for the aurora.
func follow(sky: Dictionary, at: float, own := {}) -> void:
	now = at
	hour = own.get("hour", CampTime.hour_at(sky.time, now))
	season = own.get("season", sky.season.season)
	# In a season of their own, the weather goes along with it, unless the camp's is fixed
	weather = own.get("weather", Weather.weather_at(sky.weather, season, now))
	# There's no season before the first one, which has to be known for its snow to lie there
	if not season_now.started: season_now.update(Season.nature_of(season), 0.0)
	# Whoever comes to a camp finds the puddles that the last rain left
	if not weather_now.started:
		for ago in range(WeatherNow.SETTLED_AFTER, 0, -1):
			var before: String = own.get("weather", Weather.weather_at(sky.weather, season, now - ago * 1000.0))
			weather_now.update(before, 1.0, -1.0, 0.0, is_posing, lying_snow())
	# Whether any of it is seen is up to `weather_now`
	lightning = Weather.lightning_at(sky.weather, now)
	if own.has("aurora"): aurora = "always" if own.aurora == "on" else "none"
	elif is_posing or sky.weather.auroras == "never": aurora = "none"
	elif sky.weather.auroras == "always": aurora = "always"
	else: aurora = "clear" if CampTime.has_aurora(sky.time, now) else "none"

# How much of it there always is, from 0 to 1
func lying_snow() -> float: return season_now.share_of("winter") * WINTER_SNOW

# Comes to a camp, where the weather is what it is there at once
func arrive() -> void:
	weather_now = WeatherNow.new()
	_has_arrived = true

# Goes to another island. `flowers` are where fireflies live.
func settle(its_land: Land, flowers := PackedVector3Array(), puddles: Puddles = null, maps: GroundMaps = null) -> void:
	land = its_land
	flying.land = land
	precipitation.land = land
	precipitation.looked_at = Vector3.INF
	precipitation.puddles = puddles
	precipitation.settle(maps)
	fireflies.settle(flowers, land)
	if hearts: hearts.land = land
	if land and land.winter: rainbow_at = Vector2(land.winter.tree.x, land.winter.tree.z)

func update(seconds: float, player: Vector3, camera: Camera3D) -> void:
	change_weather(seconds)
	var eye := camera.global_position
	var weathers := weather_now
	_owed += seconds
	var has_colors := _owed >= COLORS_EVERY or daylight.behind > BEHIND or weathers.flash != _flash or absf(weathers.haze - _haze) > HAZIER
	if has_colors: daylight.update(hour, _owed, weathers.overcast, weathers.gloom, weathers.flash)
	sun.follow(daylight.source, player, camera)
	sun.fade(weathers.overcast)
	# Not before the last of the sunset is gone
	var shown := Aurora.seen_in(aurora, weathers.overcast, weathers.haze)
	var strength := curtains.strength
	curtains.update(smoothstep(0.7, 1.0, dark) * shown, seconds)
	if has_colors or curtains.strength != strength: set_light()
	tell("aurora_time", SharedTime.slow())
	set_haze(eye.y)
	place_islands(eye)
	# Nobody sees them behind a sky full of clouds
	clouds.haze = maxf(weathers.haze, smoothstep(0.6, 0.9, weathers.overcast))
	clouds.update()
	dome.set_shader_parameter("time", SharedTime.short())
	if has_colors:
		set_sky(_owed)
		_owed = 0.0
		_haze = weathers.haze
		_flash = weathers.flash
	strike(eye)
	flying.share = particles
	flying.fall = season_now.share_of("fall")
	flying.update(seconds, player, Season.nature_of(season))
	precipitation.update(seconds, weather_now, player, particles)
	# They stay in while it rains, and all winter
	fireflies.update(dark * (1.0 - maxf(weather_now.rain, weather_now.snow)) * (1.0 - season_now.share_of("winter")), seconds, particles)
	celebrate()

# It's midnight where the player is, and the year began at `began`, on the server's clock in ms
func greet(began: float) -> void: if fireworks: fireworks.greet(now, began)

func celebrate() -> void:
	if season != _wanted: _prepare()
	var is_new_year := _prepared == "newyear"
	if is_new_year and not fireworks:
		fireworks = Fireworks.new()
		add_child(fireworks)
	if fireworks: fireworks.update(now, dark, particles, is_new_year)
	# Those in the air burn out first, but for that the clock has to go on, which it doesn't in the menu
	if fireworks and not is_new_year and (not fireworks.rockets or _has_arrived or now == _celebrated_at):
		fireworks.queue_free()
		fireworks = null
	_has_arrived = false
	_celebrated_at = now
	if (_prepared == "valentines") != (hearts != null):
		if hearts:
			hearts.queue_free()
			hearts = null
		else:
			hearts = FloatingHearts.new()
			hearts.land = land
			add_child(hearts)
	if hearts:
		hearts.visible = particles > 0
		hearts.update(now, particles)

func _prepare() -> void:
	# The menu has waited for its first season already
	var is_first := not _wanted
	var wanted := season
	_wanted = wanted
	_prepared = ""
	if not is_first: await BrowserPage.prepare_shaders(wanted)
	# It may have changed again by now
	if wanted == _wanted: _prepared = wanted

func change_weather(seconds: float) -> void:
	season_now.update(Season.nature_of(season), seconds)
	weather_now.update(weather, seconds, lightning.get("ago", -1.0), lightning.get("far", 0.0), is_posing, lying_snow(), season_now.turning)
	tell("season", season_now.shares)
	SeasonLook.now = season_now.shares
	tell("snow_cover", weather_now.snow_cover)
	tell("snow_blown", weather_now.snow_blown)
	tell("wetness", weather_now.wetness)
	tell("puddles", weather_now.puddles)
	tell("rain", weather_now.rain)
	Wind.follow(weather_now)
	tell("wind", Wind.strength)
	tell("air_time", SharedTime.short())

# Sets one of the global uniforms, if it's another value than before
func tell(uniform: String, value: Variant) -> void:
	if values.get(uniform) == value: return
	values[uniform] = value
	RenderingServer.global_shader_parameter_set(uniform, value)

static func vector(color: Color, strength := 1.0) -> Vector3: return Vector3(color.r, color.g, color.b) * strength

# What the light of the world is made of, as in `light.gdshaderinc`
func set_light() -> void:
	var light := daylight.light
	var flash := weather_now.flash
	var strength := curtains.strength
	var above := light.colors[Daylight.ABOVE].lerp(aurora_color, strength * AURORA_SHARE).lerp(Daylight.flash_color, flash * Daylight.FLASH_SHARE)
	var air := light.amounts[Daylight.AIR] * (1.0 + strength * AURORA_BRIGHTER) + flash * LIT_AIR
	tell("sun_light", vector(light.colors[Daylight.SUN], light.amounts[Daylight.SUNLIGHT] / PI))
	tell("sun_way", daylight.source)
	# What bursts above the island lights it up for a moment
	var burst := vector(fireworks.light) if fireworks else Vector3.ZERO
	tell("air_above", vector(above, air / PI) + burst)
	tell("air_below", vector(light.colors[Daylight.BELOW], air / PI))
	var hazy: Color = light.colors[Daylight.HORIZON].lerp(Daylight.flash_color, flash * LIT_HAZE)
	tell("haze_color", vector(hazy))
	tell("haze_shown", vector(hazy.linear_to_srgb()))
	tell("dark", dark)
	tell("daylight", vector(daylight.tint))
	tell("mirror", vector(daylight.mirror) + burst)
	tell("overcast", weather_now.overcast)
	tell("aurora_strength", strength)
	# The other islands: whatever turns their haze into that of now
	islands_material.set_shader_parameter("color", vector(daylight.light.colors[Daylight.HORIZON]) / vector(haze_paint))
	islands_material.set_shader_parameter("opacity", 1.0 - weather_now.haze)

func set_haze(height: float) -> void:
	# Each step of the way halves it again, as a few metres more hardly matter far away
	var above := clampf(height, ABOVE_FROM, ABOVE_TO) - ABOVE_FROM
	var haze := weather_now.haze
	sight = pow(CLEAR_FAR + above * CLEAR_FAR_RISES, 1.0 - haze) * pow(FOG_FAR + above * FOG_FAR_RISES, haze)
	tell("haze_near", pow(CLEAR_NEAR + above * CLEAR_NEAR_RISES, 1.0 - haze) * pow(FOG_NEAR + above * FOG_NEAR_RISES, haze))
	tell("haze_far", sight)

# As small and as close as they are, they move along as if they were that far away, and stand where the sea ends
func place_islands(eye: Vector3) -> void:
	islands.visible = weather_now.haze < ISLANDS_GONE
	islands.position = eye * (1.0 - ISLANDS_AWAY / ISLANDS_SEEM)
	islands.position.y = eye.y * (1.0 - ISLANDS_AWAY / (sight * ISLANDS_STAND))

func set_sky(seconds: float) -> void:
	var light := daylight.light
	var weathers := weather_now
	var bow := RAINBOW_BRIGHT * (1.0 - dark) * (1.0 - weathers.overcast * 0.6) * (1.0 - weathers.haze) if season == "pride" else 0.0
	rainbow += (bow - rainbow) * (1.0 - exp(-seconds))
	var tones := { top = Daylight.TOP, middle = Daylight.MIDDLE, horizon = Daylight.HORIZON, glow = Daylight.SUN }
	for name: String in tones:
		var tone := vector(light.colors[tones[name]])
		dome.set_shader_parameter(name, tone)
		if clouds.visible: clouds.material.set_shader_parameter(name, tone)
	clouds.material.set_shader_parameter("source", daylight.source)
	var looks := {
		sun = daylight.sun, moon = daylight.moon, darkness = dark, rainbow = rainbow, overcast = weathers.overcast, haze = weathers.haze,
		bolt = weathers.bolt, flash = weathers.flash, bow = Vector3(rainbow_at.x, -rainbow_at.length() * tan(RAINBOW_BELOW), rainbow_at.y).normalized(),
	}
	for name: String in looks: dome.set_shader_parameter(name, looks[name])

func strike(eye: Vector3) -> void:
	if lightning.is_empty(): bolt.visible = false
	else:
		var way := bolt.strike(lightning.turn, lightning.far, lightning.shape, weather_now.bolt, weather_now.haze, eye, land)
		if way != Vector3.ZERO: dome.set_shader_parameter("struck", way * cos(GLOWS_AT) + Vector3.UP * sin(GLOWS_AT))
