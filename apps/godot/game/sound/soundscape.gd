class_name Soundscape
extends Node
# Everything there is to hear, put together for the game:
#   var soundscape := Soundscape.new(session)       add it to the tree
#   soundscape.follow(heaven)                       every frame, for the weather and the time of day
#   soundscape.update(seconds, place, yaw, all)     every frame after that, while the player is on an island: where they are, which way
#                                                   the camera is turned, and what everyone does: { id: Audible }
#   soundscape.stop()                               off the island
# What happens at once is up to whoever makes it happen: `soundscape.noises.step(...)`, `Sounds.play_at(...)`. What else there is to
# say about the island are the variables of `soundscape.ambience`, and voices are `soundscape.voice`.

var session: Session
var noises := Noises.new()
var ambience := Ambience.new()
var voice: Voice

func _init(its_session: Session) -> void:
	session = its_session
	voice = Voice.new(session)
	add_child(voice)
	session.sound_wanted.connect(func(name: StringName, pitch: float) -> void: Sounds.play(StringName(String(name).to_snake_case()), 1.0, pitch))
	Settings.the.changed.connect(func(_name: StringName) -> void: _take_settings.call_deferred())
	_take_settings()

func _take_settings() -> void:
	Sounds.change(Settings.the.values)
	voice.change(Settings.the.values)

func follow(heaven: Heaven) -> void:
	var weather := heaven.weather_now
	ambience.dark = heaven.dark
	ambience.rain = weather.rain
	ambience.snow = weather.snow
	ambience.wind = weather.wind
	ambience.nature = Season.nature_of(heaven.season)
	ambience.lightning = heaven.lightning if weather.is_stormy() else {}

func update(seconds: float, place: Vector3, yaw: float, everyone: Dictionary) -> void:
	Sounds.listen(place, yaw)
	noises.update(seconds, everyone, session.you)
	ambience.update(seconds)

func stop() -> void:
	noises.stop()
	ambience.stop()
