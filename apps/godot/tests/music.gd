extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/music.gd: when there's music and when there isn't, and how loud it is

const FRAME := 0.05
const HOUR := 3600000.0
var music: Music
var played: Array[StringName] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, _volume: float, _pitch: float, _place: Variant) -> void: played.append(name))
	await process_frame
	await process_frame
	for name: StringName in [Music.HOME, Music.SUNRISE, Music.NIGHTFALL, Music.SNOW]:
		var stream: AudioStreamOggVorbis = load(Music.MADE % name)
		is_true(stream != null and stream.loop == (name == Music.HOME), "%s is there, and only the one of the home screen goes on" % name)
	turns()
	await home_screen()
	days()
	snow()
	volume_off()
	not_loaded()

func fresh() -> void:
	if music:
		music._end()
		music.free()
	music = Music.new(null, null)
	played.clear()

# At a camp whose day takes `length` ms, so many hours after it opened
func at_camp(hours: float, weather := "clear", length := CampTime.DAY_LENGTH) -> Music.Now:
	var now := Music.Now.new()
	now.camp = ["ABCDEF", "Camp"]
	now.time = { hour = 0.0, since = 0.0, moves = true, length = length, zone = null, seed = 1 }
	now.clock = hours / 24 * length
	now.hour = CampTime.hour_at(now.time, now.clock)
	now.weathers = { picked = null, seed = 3, spell = 0, since = 1e15, length = 300000.0, auroras = "rare" }
	now.weather = weather
	return now

# Plays without waiting for it, as nothing is heard anyway: what began, and at which hour since the camp opened
func watch(from: float, until: float, step: float, weather := func(_hours: float) -> String: return "clear") -> Array:
	fresh()
	var begun := []
	var hours := from
	music.step(1.0, at_camp(hours, weather.call(hours)))
	while hours < until:
		hours += step
		var found := music._find(at_camp(hours, weather.call(hours)))
		if found: begun.append([found, snappedf(hours, 0.1)])
	return begun

func turns() -> void:
	var all := []
	for day in 4: for is_evening: bool in [false, true]: all.append(Music.is_turn(at_camp(day * 24 + 12), is_evening))
	is_equal(all, [true, false, false, true, false, false, true, false], "on short days, every third one, so they take turns")
	is_equal([false, true].map(func(is_evening: bool) -> bool: return Music.is_turn(at_camp(36, "clear", 24 * HOUR), is_evening)), [true, true], "all of them on days as long as real ones")

func days() -> void:
	is_equal(watch(1, 24 * 4, 0.02), [[&"sunrise", 5.2], [&"nightfall", 44.6], [&"sunrise", 77.2]], "four days")
	is_equal(watch(1, 24, 0.02, func(_hours: float) -> String: return "storm"), [], "none in a storm")
	is_equal(watch(5.3, 24, 0.02), [], "whoever comes later doesn't hear the end of it")
	fresh()
	music.step(1.0, at_camp(4.0))
	music._find(at_camp(4.01))
	is_equal(music._find(at_camp(12.0)), &"", "nor does anyone when the time is changed")
	# The player has a time of their own, which doesn't move
	var fixed := at_camp(5.0)
	fixed.hour = 12.0
	music.step(1.0, fixed)
	fixed = at_camp(5.4)
	fixed.hour = 12.0
	is_equal(music._find(fixed), &"", "nor someone for whom it's always noon")

func snow() -> void:
	var from := func(began: float) -> Callable: return func(hours: float) -> String: return "snow" if hours >= began else "clear"
	is_equal(watch(12, 18, 0.02, from.call(14.0)), [[&"snow", 14.0]], "it begins to snow")
	is_equal(watch(14.5, 18, 0.02, from.call(14.0)), [], "it already did")
	# A camp's day is 20 minutes, so an hour is 50 seconds
	var again := func(hours: float) -> String: return "snow" if hours < 14 or hours >= 18 else "clear"
	is_equal(watch(13, 19, 0.02, again), [], "it hardly stopped")
	var later := func(hours: float) -> String: return "snow" if hours < 1 or hours >= 14 else "clear"
	is_equal(watch(0.5, 15, 0.02, later).map(func(one: Array) -> StringName: return one[0]), [&"sunrise", &"snow"], "or a long time ago")
	is_equal(watch(12, 18, 0.02, func(hours: float) -> String: return "blizzard" if hours >= 14 else "clear"), [], "a blizzard is too loud")

func pass_time(seconds: float, now: Music.Now) -> void:
	for i in roundi(seconds / FRAME):
		music.step(FRAME, now)
		if i % 8 == 0: await process_frame

func home_screen() -> void:
	fresh()
	var home := Music.Now.new()
	home.is_home = true
	await pass_time(0.5, home)
	is_equal(played, [], "not right away")
	await pass_time(6.0, home)
	is_equal([played, music.piece], [[&"home"], &"home"], "the home screen has music, once")
	is_near(music._player.volume_linear, Music.LEVEL, "as loud as it should be", 1e-4)
	is_equal(String(music._player.bus), "music", "with a volume of its own")
	# Only its number, as holding on to it would keep it
	var first := music._player.stream.get_instance_id()
	home.is_talking = true
	await pass_time(0.5, home)
	is_near(music._player.volume_linear, Music.LEVEL * Music.BEHIND_VOICES, "quiet while someone talks", 1e-4)
	home.is_talking = false
	await pass_time(2.0, home)
	is_near(music._player.volume_linear, Music.LEVEL, "and back", 1e-4)
	var camp := at_camp(12)
	await pass_time(1.2, camp)
	is_true(music._player.volume_linear < Music.LEVEL * 0.6 and music._player.volume_linear > 0, "it fades out at a camp")
	await pass_time(1.5, camp)
	is_equal(music.piece, &"", "and ends")
	# In real time, for whatever plays it to let go of it
	await create_timer(0.5).timeout
	await pass_time(8.0, home)
	is_equal(played, [&"home", &"home"], "back home, it begins again")
	is_true(music._player.stream.get_instance_id() == first, "and is the very same one, as browsers keep each one they get for good")

func volume_off() -> void:
	Sounds.change({ &"music_volume": 0 })
	fresh()
	var home := Music.Now.new()
	home.is_home = true
	for i in 100: music.step(FRAME, home)
	is_equal(music.piece, &"", "nothing plays with the music turned off")
	Sounds.change({ &"music_volume": 100 })
	music.step(FRAME, home)
	is_equal(music.piece, &"home", "until it's turned on")
	music.free()

# A piece that couldn't be loaded isn't kept as nothing: that would be the end of it until the next start
func not_loaded() -> void:
	fresh()
	music.piece = &"nowhere"
	music._play(FRAME, at_camp(12))
	is_equal([music.piece, music._kept.has(&"nowhere")], [&"", false], "what didn't load is tried anew the next time")
	music.free()
