class_name SoundLoop
extends RefCounted
# A sound that goes on, such as rain: see `Sounds.loop`. It's silent until it gets a volume, and stops by itself a while after it
# got silent again. Everyone hears the same part of it at the same moment, from the server's clock.

# How long it's kept in case it comes back, in seconds, once nobody hears it
const KEPT := 3.0
# Placed ones are recorded for both ears, and Godot has both a bit quieter for what's in the middle
const WIDE := sqrt(2.0)
# Nobody hears that something is louder or quieter by such a share of it
const UNHEARD := 0.01
# Once the clock is further off than this from where it was, in seconds, and stays there for so long, as when someone comes to a camp, it goes
# on at the part that is right by then: one fades into the other, as long as it takes until nobody notices, in seconds
const OFF := 0.1
const OFF_FOR := 3.0
const FADES := 2.0

var _sounds: Sounds
var _name: StringName
var _is_placed: bool
# How far behind the clock it is, as a share of a round, for a second one of the same sound
var _behind: float
var _player: Node
# The one that fades out at the old part of it, or null, and how far that is, from 0 to 1
var _leaving: Node
var _faded := 1.0
# How far the clock was from that of the computer when it began, and for how long it has been off
var _clock := 0.0
var _off_for := 0.0
var _wanted := 0.0
var _volume := 0.0
var _told := 0.0
var _place := Vector3.ZERO
var _silent := 0.0

func _init(sounds: Sounds, name: StringName, placed: bool, behind := 0.0) -> void:
	_sounds = sounds
	_name = name
	_is_placed = placed
	_behind = behind

# To be called whenever it changes. `place` is where it comes from, in the world.
func set_volume(volume: float, place := Vector3.ZERO) -> void:
	_wanted = volume
	_place = place
	if volume > Sounds.SMALL: _sounds.start_loop(self)

# How loud it is right now
func volume() -> float: return _volume
func name() -> StringName: return _name

func step(seconds: float) -> void:
	var wanted := _wanted if _wanted > Sounds.SMALL and not _sounds.is_silenced(_name) else 0.0
	if wanted > 0.0 and _player == null: _start()
	if _player == null: return
	_silent = 0.0 if wanted > 0.0 else _silent + seconds
	if _silent > KEPT:
		stop()
		return
	_volume = lerpf(_volume, wanted, 1.0 - exp(-seconds / Sounds.EASE))
	_stay_in_time(seconds)
	# The browser is told about each of these, and most of them stay as they are for long
	if absf(_volume - _told) > _told * UNHEARD or (_volume == 0.0) != (_told == 0.0) or _leaving:
		_told = _volume
		var loud: float = _volume * SoundRecipes.ALL[_name].level * (WIDE if _is_placed else 1.0)
		_player.volume_linear = loud * sin(_faded * PI / 2)
		if _leaving: _leaving.volume_linear = loud * cos(_faded * PI / 2)
	if _is_placed and _place != _player.position: _player.position = _place
	if _leaving:
		if _is_placed: _leaving.position = _place
		if _faded == 1.0: _leave()

# Another part of it at once would be heard, unless it's silent
func _stay_in_time(seconds: float) -> void:
	if _leaving:
		_faded = minf(1.0, _faded + seconds / FADES)
		return
	_off_for = _off_for + seconds if absf(_clock_now() - _clock) > OFF else 0.0
	if _off_for < OFF_FOR: return
	if _volume > Sounds.SMALL:
		_leaving = _player
		_faded = 0.0
		_player = _make()
	_begin()

func _leave() -> void:
	if _leaving: _leaving.queue_free()
	_leaving = null
	_faded = 1.0

func _start() -> void:
	if not _sounds._is_awake or _sounds.cooked(_name) == null: return
	_player = _make()
	_volume = 0.0
	_told = 0.0
	_begin()

func _make() -> Node:
	var player: Node
	if _is_placed: player = _sounds.make_placed()
	else:
		player = AudioStreamPlayer.new()
		_sounds._set_up(player)
	player.stream = _sounds.cooked(_name).variants[0]
	player.bus = SoundRecipes.ALL[_name].group
	player.volume_linear = 0.0
	if _is_placed: player.position = _place
	return player

func _begin() -> void:
	_clock = _clock_now()
	_off_for = 0.0
	_player.play(_part_now(_player.stream))

static func _clock_now() -> float: return SharedTime.exact - Time.get_ticks_usec() / 1e6

func _part_now(stream: AudioStreamOggVorbis) -> float:
	var round_length := stream.get_length() - stream.loop_offset
	return stream.loop_offset + fposmod(SharedTime.exact - _behind * round_length, round_length)

func stop() -> void:
	_wanted = 0.0
	_volume = 0.0
	_silent = 0.0
	_sounds.end_loop(self)
	if _player: _player.queue_free()
	_player = null
	_leave()
