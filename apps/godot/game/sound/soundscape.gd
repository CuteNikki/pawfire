class_name Soundscape
extends Node
# What there is to hear besides the world (`Noises` and `Ambience`, which it plays itself): messages, those who come and go, and
# voices. It also passes on the settings for all of it. Add it to the tree: Soundscape.new(session). Voices are `voice` in it.

var voice: Voice

func _init(session: Session) -> void:
	voice = Voice.new(session)
	add_child(voice)
	session.sound_wanted.connect(func(name: StringName, pitch: float) -> void: Sounds.play(StringName(String(name).to_snake_case()), 1.0, pitch))
	Settings.the.changed.connect(func(_name: StringName) -> void: _take_settings.call_deferred())
	_take_settings()

func _process(_seconds: float) -> void: Sounds.make_room(voice.is_talked_to())

func _take_settings() -> void:
	Sounds.change(Settings.the.values)
	voice.change(Settings.the.values)
