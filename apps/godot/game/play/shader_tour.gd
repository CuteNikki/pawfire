class_name ShaderTour
extends RefCounted
# Shows everything there is once, behind the loading screen of the program: the graphics driver compiles each shader when it's first
# drawn, and the game stops for that. The driver's work is kept after that (user://shader_cache), so it's only for the first start
# and after updates, or with another graphics card. Browsers have tools/shaders/page.ts instead.

signal progressed(part: float)

# For which program and graphics card that was done
const DONE := "user://shaders"
# Does it in any case, for tests
const ALWAYS := "--shader-tour"
# How many others there are, for all kinds of characters and what they do
const OTHERS := 18
# How many frames something is there for: it may only be drawn from the second one on
const FRAMES := 3
# How many spots there are to go to in a circle around the middle, and how far out, in metres
const SPOTS := 8
const RINGS: Array[float] = [30.0, 60.0, 90.0]
# How long to wait at most for what's still being made, in ms
const PATIENCE := 4000
# How long hearts, drops and rings on the water need to be gone, in seconds
const SETTLES := 1.5
const HOURS: Array[StringName] = [&"noon", &"night"]
const WEATHERS: Array[StringName] = [&"cloudy", &"rain", &"storm", &"fog", &"snow", &"blizzard"]
const DUSKS: Array[StringName] = [&"sunset", &"evening", &"sunrise", &"night"]
const EMOTES: Array[StringName] = [&"wave", &"love", &"cry", &"sleep", &"dance"]
# How the camera looks around at it
const TURNS := 3
const PITCH := 0.35
const DISTANCE := 9.0

var world: World
var actor: BenchmarkActor
var gallery := ShaderGallery.new()
var _done := 0

func _init(its_world: World) -> void: world = its_world

static func is_due() -> bool:
	if ALWAYS in OS.get_cmdline_user_args(): return true
	if OS.has_feature("web") or OS.has_feature("editor") or DisplayServer.get_name() == "headless": return false
	return not FileAccess.file_exists(DONE) or FileAccess.get_file_as_string(DONE) != _about()

static func _about() -> String:
	var program := OS.get_executable_path()
	return "\n".join([str(FileAccess.get_modified_time(program)), str(FileAccess.get_size(program)), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])

# The island has to be there already
func run() -> void:
	var session := world.session
	var before := { settings = Settings.the.values.duplicate(true), target = session.target, lines = session.chat.lines.duplicate() }
	var is_mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	actor = BenchmarkActor.new(world)
	actor.change({ &"auto_quality": false, &"frames": &"all", &"frames_away": &"all", &"vsync": &"off", &"performance": &"off" })
	await actor.arrive(OTHERS, { island = session.island.size, seed = session.island.seed })
	await _wait(actor.is_all_there)
	world.add_child(gallery)
	await _show_all()
	gallery.queue_free()
	world.player.stop_emote()
	world.me.animal.emote = &""
	actor.end()
	session.leave()
	Settings.change(before.settings, false)
	session.camp_calls.set_target(before.target)
	session.chat.lines = before.lines
	session.changed.emit(&"chat")
	# The sky as it is for the player, at once, and nothing in the air anymore of what they have done
	world.heaven.weather_now = WeatherNow.new()
	world.heaven.season_now = SeasonNow.new()
	await world.get_tree().create_timer(SETTLES).timeout
	world.me.animal.wet.dry()
	AudioServer.set_bus_mute(0, is_mute)
	var file := FileAccess.open(DONE, FileAccess.WRITE)
	if file: file.store_string(_about())

func _show_all() -> void:
	var own := { &"shadows": Settings.of(&"shadows"), &"resolution": Settings.of(&"resolution") }
	# All kinds of shadows take the same ones, but none at all takes others. So does a picture that's drawn smaller than it is
	# shown, as every quality but the highest does: that has its colors changed in the end, not with every thing.
	var other := { &"shadows": &"off" if own[&"shadows"] != &"off" else &"fine", &"resolution": &"most" if own[&"resolution"] == &"full" else &"full" }
	var others: Array[Dictionary] = [other, own.merged({ &"resolution": other[&"resolution"] }, true), own.merged({ &"shadows": other[&"shadows"] }, true)]
	var now := StringName(Season.season_now())
	var seasons: Array[StringName] = [now]
	for season: StringName in Settings.SEASONS: if season != now and season != &"camp": seasons.append(season)
	# What's most likely to be seen comes first, in case someone closes it
	var stops: Array[Dictionary] = []
	for hour in HOURS: stops.append({ time = hour, season = now, goes = true })
	for weather in WEATHERS: for hour in HOURS: stops.append({ time = hour, season = now, weather = weather })
	for hour in DUSKS: stops.append({ time = hour, season = now, aurora = &"on" })
	for season in seasons.slice(1): for hour in HOURS: stops.append({ time = hour, season = season, goes = hour == HOURS[0] })
	# By now the gallery has all there is, for which only the light and the picture still matter
	stops.append({ time = &"night", season = now, lights = true })
	for quality in others:
		stops.append({ time = &"noon", season = now, quality = quality })
		stops.append({ time = &"night", season = now, aurora = &"on", colors = &"vivid", quality = quality, lights = true })
		for weather: StringName in [&"storm", &"blizzard"]: stops.append({ time = &"night", season = now, weather = weather, quality = quality })
	for stop in stops:
		await _show(stop, own)
		_done += 1
		progressed.emit(float(_done) / stops.size())

func _show(stop: Dictionary, own: Dictionary) -> void:
	actor.change({ &"colors": stop.get("colors", &"usual") }.merged(stop.get("quality", own)))
	actor.set_sky({ &"time": stop.time, &"season": stop.season, &"weather": stop.get("weather", &"clear"), &"aurora": stop.get("aurora", &"off") })
	actor.put_at(actor.fire())
	world.set_light(stop.time == &"night")
	# Each by day and at night, and not at the end, for the last hearts and drops to be gone by then
	if _done < EMOTES.size() * HOURS.size(): world.player.emote(EMOTES[_done % EMOTES.size()])
	elif world.player.is_playing: world.player.stop_emote()
	await _draw()
	await _wait(world.scene.things.decorations.is_made)
	gallery.collect(world)
	gallery.global_position = world.player.eyes()
	if stop.time == &"night": await _wait(_is_lit)
	for turn in TURNS:
		actor.look(turn * TAU / TURNS, PITCH)
		world.orbit.distance = DISTANCE
		await _draw()
	if stop.get("lights", false): await _show_lights()
	if not stop.get("goes", false): return
	for place in actor.land().hangouts:
		actor.put_at(place)
		await _draw()
	BenchmarkScenes._on_dock(actor)
	await _draw()
	for ring in RINGS:
		for spot in SPOTS:
			var turn := spot * TAU / SPOTS
			actor.put(BenchmarkActor.standing(Point.new(cos(turn) * ring, sin(turn) * ring), atan2(-cos(turn), -sin(turn))))
			await _draw()

# In the light of only the fire, only a lantern, and nothing at all
func _show_lights() -> void:
	for is_away: bool in [false, true]:
		if is_away: BenchmarkScenes._on_dock(actor)
		for is_on: bool in ([true, false] if is_away else [false]):
			world.set_light(is_on)
			gallery.global_position = world.player.eyes()
			await _wait(func() -> bool: return world.me.lamp.light.glow == float(is_on))
			await _draw()
			await _wait(_is_lit)
			await _draw()

# Whether the closest fire and lantern have their shadows, which take a moment to get to them
func _is_lit() -> bool:
	var lamps := world.lamps
	var lantern := lamps.slots[0]
	return (not lamps.fire or lamps.fire.glow <= 0 or lamps.fire_strength == 1) and (not lantern.lamp or lantern.strength == 1)

func _draw() -> void: for i in FRAMES: await world.get_tree().process_frame

func _wait(is_there: Callable) -> void:
	var until := Time.get_ticks_msec() + PATIENCE
	while not is_there.call() and Time.get_ticks_msec() < until: await world.get_tree().process_frame
