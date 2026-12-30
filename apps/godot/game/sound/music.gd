class_name Music
extends Node
# The tune of Pawfire: all of it on the home screen, and now and then a short piece of it at a camp, when the sun rises, when night
# falls, and when it begins to snow. In between there's none for a long time. When a piece begins only depends on the camp's clock
# and weather, so everyone there hears it at the same time. It gets quiet while someone talks.
#   var music := Music.new(world, voice)   add it to the tree
#   music.begin()                          once there's something to see

const MADE := "res://made/music/%s.res"
const HOME := &"home"
const SUNRISE := &"sunrise"
const NIGHTFALL := &"nightfall"
const SNOW := &"snow"
# How loud it is next to other sounds, a little quieter than rain
const LEVEL := 0.3
# How long it takes to come and to go, in seconds, and how long someone is on the home screen before it begins
const COMES := 2.5
const GOES := 2.5
const HOME_AFTER := 1.0
# How much of it is left while someone talks, and how quickly it gets there and back, in seconds
const BEHIND_VOICES := 0.3
const BACKS_OFF := 0.25
const COMES_BACK := 1.6
# There's at least this much time from one sunrise or nightfall with music to the next, in ms
const APART := 25 * 60000.0
# If more time than this passes at once, in hours, someone changed it
const LEAP := 0.25
# It counts as the first snow if there was none for so long, in ms
const NO_SNOW := 10 * 60000.0
const MINUTE := 60000.0
# How long someone is at a camp before anything counts, in seconds, as its sky is only there a moment later
const SETTLES := 1.0
const SNOWY: Array[String] = ["snow", "blizzard"]
# Nobody would hear it in these
const LOUD: Array[String] = ["storm", "blizzard"]

# What it has to know
class Now:
	extends RefCounted
	var is_home := false
	# Which camp it is, or null
	var camp: Variant = null
	# The camp's time and weather as the server sends them, and what the player sees of them
	var time := {}
	var weathers := {}
	var hour := 12.0
	var weather := "clear"
	var season := "summer"
	# The server's clock, in ms
	var clock := 0.0
	var is_talking := false

# Which piece is playing or about to, or &"" for none
var piece := &""
var _world: World
var _voice: Voice
var _has_begun := false
var _player: AudioStreamPlayer
var _is_leaving := false
# What has been loaded. The browser unpacks every stream it hasn't seen yet, some 10 to 40 MB, and never lets go of one again: a piece
# that was loaded once more each time would be another one to it.
var _kept: Dictionary[StringName, AudioStream] = {}
# How much of it there is, from 0 to 1: as it comes and goes, and next to voices
var _shown := 0.0
var _behind := 1.0
var _camp: Variant = null
# For how long they have been where they are, in seconds, and what the sky was like the last time
var _since := 0.0
var _hour := NAN
var _snowed_at := -INF
var _was_snowing := false

func _init(world: World, voice: Voice) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_world = world
	_voice = voice

func begin() -> void: _has_begun = true

func _process(seconds: float) -> void:
	if not _has_begun: return
	var heaven := _world.heaven
	var session := _world.session
	var now := Now.new()
	if _world.player.is_playing and session.camp:
		var about: Dictionary = session.camp.about
		now.camp = [about.get("code"), about.get("name")]
		now.time = session.camp.time
		now.weathers = session.camp.weather
	# The benchmark is no place to be
	else: now.is_home = not session.camp and not _world.has_node(^"Benchmark")
	now.hour = heaven.hour
	now.weather = heaven.weather
	now.season = heaven.season
	now.clock = heaven.now
	now.is_talking = _is_anyone_talking()
	step(seconds, now)

func _is_anyone_talking() -> bool:
	for all: Dictionary in [_voice.heard, _voice.in_party]:
		for one: Hearing.Heard in all.values(): if one.talks and not one.is_silenced: return true
	return false

func step(seconds: float, now: Now) -> void:
	var is_elsewhere: bool = now.camp != _camp or (piece == HOME) != now.is_home
	if now.camp != _camp:
		_camp = now.camp
		_since = 0.0
	_since += seconds
	if piece and is_elsewhere: _is_leaving = true
	var wanted := _find(now)
	if wanted and not piece and _can_be_heard(): _start(wanted)
	_play(seconds, now)

func _can_be_heard() -> bool:
	var sounds := Sounds.the()
	return sounds.settings.music_volume > 0 and sounds.settings.main_volume > 0 and sounds.is_awake()

# What should begin right now, or &""
func _find(now: Now) -> StringName:
	if now.is_home: return HOME if _since > HOME_AFTER else &""
	if now.camp == null or _since < SETTLES:
		_hour = NAN
		return &""
	var snows := now.weather in SNOWY
	if is_nan(_hour):
		_hour = now.hour
		_was_snowing = snows
		_snowed_at = _last_snow(now)
		return &""
	var found := &""
	if snows and not _was_snowing and now.clock - _snowed_at > NO_SNOW: found = SNOW
	elif _has_passed(Daylight.SUN_RISES, now.hour) and is_turn(now, false): found = SUNRISE
	elif _has_passed(Daylight.SUN_SETS, now.hour) and is_turn(now, true): found = NIGHTFALL
	_hour = now.hour
	_was_snowing = snows
	if snows: _snowed_at = now.clock
	return &"" if now.weather in LOUD else found

# Whoever comes to a camp doesn't know when it snowed there before
static func _last_snow(now: Now) -> float:
	for ago in ceili(NO_SNOW / MINUTE) + 1:
		if Weather.weather_at(now.weathers, now.season, now.clock - ago * MINUTE) in SNOWY: return now.clock - ago * MINUTE
	return -INF

func _has_passed(at: float, hour: float) -> bool:
	var passed := CampTime.as_hour(hour - _hour)
	var until := CampTime.as_hour(at - _hour)
	return passed < LEAP and until > 0.0 and until <= passed

# Where days are short, most sunrises and nightfalls are left out. An odd number of them, so that they take turns.
static func is_turn(now: Now, is_evening: bool) -> bool:
	var every := ceili(APART / (CampTime.day_length(now.time) / 2))
	if every % 2 == 0: every += 1
	var day := floori(CampTime.days_at(now.time, now.clock))
	return posmod(day * 2 + int(is_evening), every) == 0

func _start(name: StringName) -> void:
	# The browser gets it a while after everything else
	if not ResourceLoader.exists(MADE % name): return
	# It takes a moment to load, and nobody should see that
	if not _kept.has(name) and ResourceLoader.load_threaded_request(MADE % name) != OK: return
	piece = name
	_shown = 0.0
	_is_leaving = false

func _play(seconds: float, now: Now) -> void:
	_behind = move_toward(_behind, BEHIND_VOICES if now.is_talking else 1.0, seconds * (1.0 - BEHIND_VOICES) / (BACKS_OFF if now.is_talking else COMES_BACK))
	if not piece: return
	if _player == null:
		if not _kept.has(piece):
			if ResourceLoader.load_threaded_get_status(MADE % piece) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
			var loaded: AudioStream = ResourceLoader.load_threaded_get(MADE % piece)
			# If that didn't work, it's tried anew the next time
			if loaded: _kept[piece] = loaded
		var stream: AudioStream = _kept.get(piece)
		if stream == null or _is_leaving:
			_end()
			return
		_player = Sounds.the().make_wide(SoundRecipes.MUSIC)
		_player.stream = stream
		_player.volume_linear = 0.0
		_player.finished.connect(_end)
		_player.play()
		Sounds.the().played.emit(piece, LEVEL, 1.0, null)
	_shown = move_toward(_shown, 0.0 if _is_leaving else 1.0, seconds / (GOES if _is_leaving else COMES))
	if _is_leaving and _shown == 0.0: _end()
	else: _player.volume_linear = LEVEL * _shown * _behind

func _end() -> void:
	if _player: _player.queue_free()
	_player = null
	piece = &""
	_is_leaving = false
