class_name SoundLoop
extends RefCounted
# A sound that goes on, such as rain: see `Sounds.loop`. It's silent until it gets a volume, and stops by itself a while after it
# got silent again.

# How long it's kept in case it comes back, in seconds, once nobody hears it
const KEPT := 3.0
# Placed ones are recorded for both ears, and Godot has both a bit quieter for what's in the middle
const WIDE := sqrt(2.0)
# Nobody hears that something is louder or quieter by such a share of it
const UNHEARD := 0.01

var _sounds: Sounds
var _name: StringName
var _is_placed: bool
var _player: Node
var _wanted := 0.0
var _volume := 0.0
var _told := 0.0
var _place := Vector3.ZERO
var _silent := 0.0

func _init(sounds: Sounds, name: StringName, placed: bool) -> void:
	_sounds = sounds
	_name = name
	_is_placed = placed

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
	# The browser is told about each of these, and most of them stay as they are for long
	if absf(_volume - _told) > _told * UNHEARD or (_volume == 0.0) != (_told == 0.0):
		_told = _volume
		_player.volume_linear = _volume * SoundRecipes.ALL[_name].level * (WIDE if _is_placed else 1.0)
	if _is_placed and _place != _player.position: _player.position = _place

func _start() -> void:
	var one := _sounds.cooked(_name) if _sounds._is_awake else null
	if one == null: return
	if _is_placed: _player = _sounds.make_placed()
	else:
		_player = AudioStreamPlayer.new()
		_sounds._set_up(_player)
	_player.stream = one.variants[0]
	_player.bus = SoundRecipes.ALL[_name].group
	_player.volume_linear = 0.0
	_volume = 0.0
	_told = 0.0
	if _is_placed: _player.position = _place
	_player.play(_part_now(_player.stream))

# Everyone hears the same part of it at the same moment. If there's a second one of the same somewhere else, that's half of it behind.
func _part_now(stream: AudioStreamOggVorbis) -> float:
	var round_length := stream.get_length() - stream.loop_offset
	var others := _sounds._loops.filter(func(one: SoundLoop) -> bool: return one != self and one._name == _name and one._player != null)
	return stream.loop_offset + fposmod(SharedTime.exact + others.size() * round_length / 2.0, round_length)

func stop() -> void:
	_wanted = 0.0
	_volume = 0.0
	_silent = 0.0
	_sounds.end_loop(self)
	if _player: _player.queue_free()
	_player = null
