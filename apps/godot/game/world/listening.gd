class_name Listening
extends WorldPart
# What there is to hear around the player

# What there is to hear of everyone, by their ids
var _audible := {}
# Seconds since it was last looked for
var _owed := World.OFTEN

func forget(id: String) -> void: _audible.erase(id)

func update(seconds: float) -> void:
	Sounds.listen(me.at(), orbit.yaw)
	_owed += seconds
	if _owed < World.OFTEN: return
	seconds = _owed
	_owed = 0.0
	var ears := me.at()
	for id: String in everyone:
		var one: Avatar = everyone[id]
		one.hear_all(ears)
		if world.voice:
			var heard: Hearing.Heard = world.voice.heard.get(id)
			one.show_voice(heard.level if heard else -1.0, heard != null and heard.talks, heard != null and heard.is_silenced)
		_audible[id] = one.audible
	noises.update(seconds, _audible, session.you)
	_follow_surroundings()
	world.ambience.update(seconds)

func _follow_surroundings() -> void:
	var ambience := world.ambience
	var weather := heaven.weather_now
	ambience.dark = heaven.dark
	ambience.hour = heaven.hour
	ambience.rain = weather.rain
	ambience.snow = weather.snow
	ambience.wind = weather.wind
	ambience.nature = Season.nature_of(heaven.season)
	ambience.lightning = heaven.lightning if weather.is_stormy() else {}
	ambience.fireworks = heaven.fireworks
	ambience.is_home = not player.is_playing
	ambience.flames = scene.things.flames_near(me.at())
	ambience.flies = player.flight.phase != &""
	ambience.roof = Surfaces.roof_above(Here.land, me.at())
	ambience.animals = scene.creatures.are_shown
	ambience.birds = scene.creatures.birds()
	ambience.gulls = scene.creatures.gulls()
	ambience.bee = scene.creatures.bee_near(me.at())
