extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/sounds.gd: whether sounds are there, how loud they come out at which
# ear, and what the settings do to them. Nothing of it reaches the speakers.

const REACH := 13.0
# Pawfire's own numbers: how loud something is from so far away, up to 13 and 28 metres (hearing.ts)
const FADES := [[1.0, 13.0, 1.0], [2.0, 13.0, 1.0], [5.0, 13.0, 0.5289256], [7.5, 13.0, 0.25], [12.0, 13.0, 0.0082645], [14.0, 13.0, 0.0], [15.0, 28.0, 0.25]]

# How many samples off a loop may start over
const SHIFT := 12

var heard := AudioEffectCapture.new()
# All there was of what `peaks` heard, as power
var _strength := 0.0

func run() -> void:
	for one: Array in FADES: is_near(Sounds.fading(one[0], one[1]), one[2], "fading at %s of %s" % [one[0], one[1]], 1e-6)
	var sounds := Sounds.the()
	root.add_child(Camera3D.new())
	heard.buffer_length = 2.0
	AudioServer.add_bus_effect(0, heard)
	await wait(0.1)
	for kind in SoundRecipes.KINDS:
		for name: StringName in SoundRecipes.KINDS[kind]: is_true(SoundRecipes.ALL.has(name), "%s of %s is a sound" % [name, kind])
	for name in SoundRecipes.ALL:
		var one := sounds.cooked(name)
		is_true(one != null and one.variants.size() > 0, "%s is there" % name)
		var group: StringName = SoundRecipes.ALL[name].group
		is_true(SoundRecipes.kinds_of(name).size() > 0 == (group in Sounds.IN_SIGHT), "%s can be turned off by itself" % name)

	# A click in the middle, as loud as it should be
	var click := await peaks(func() -> void: Sounds.play(&"click"))
	var playback := sounds.cooked(&"click").variants[0].instantiate_playback()
	playback.start()
	var highest := 0.0
	for frame in playback.mix_audio(1.0, 4000): highest = maxf(highest, absf(frame.x))
	is_near(click.x, highest * SoundRecipes.ALL[&"click"].level * Sounds.MIDDLE * Sounds.LOUDNESS, "a click is as loud as it should be", 0.02)
	is_near(click.x, click.y, "a click is in the middle", 0.001)
	Sounds.change({ &"menu_volume": 50 })
	await wait(1.0)
	var half := await peaks(func() -> void: Sounds.play(&"click"))
	is_near(half.x / click.x, 0.25, "half the volume", 0.03)
	Sounds.change({ &"menu_volume": 100 })

	# Voices come first
	Sounds.make_room(true)
	await wait(1.0)
	is_near(sounds._now[SoundRecipes.NATURE], Sounds.BEHIND_VOICES[SoundRecipes.NATURE], "nature gets quieter while someone talks", 0.02)
	is_near(sounds._now[SoundRecipes.MESSAGES], 1.0, "messages don't", 0.02)
	Sounds.make_room(false)
	await wait(2.5)
	is_near(sounds._now[SoundRecipes.NATURE], 1.0, "and comes back", 0.02)
	# A crowd isn't as loud as all of its steps
	var first := sounds._again(&"dirt", 1.0, 100000)
	var tenth := 1.0
	for i in 9: tenth = sounds._again(&"dirt", 1.0, 100000)
	is_near(first, 1.0, "the first step has all of its volume", 0.001)
	is_true(tenth < 0.45, "the tenth in a moment is a lot quieter: %.2f" % tenth)
	is_near(sounds._again(&"dirt", 1.0, 110000), 1.0, "and later they're as loud as ever", 0.01)

	# One that ends early, and leaves alone whatever is played there by now
	var bite := Sounds.play_at(&"bite", Vector3(3, 0, 0), REACH)
	var loud: float = bite.volume_linear
	Sounds.fade_out(&"reel", bite, 0.1)
	await wait(0.05)
	is_equal(bite.volume_linear, loud, "another sound goes on")
	Sounds.fade_out(&"bite", bite, 0.1)
	await wait(0.2)
	is_equal(bite.volume_linear, 0.0, "a bite is over right away")
	is_true(sounds._fades.is_empty(), "and done with")
	await wait(2.0)
	is_true(bite in sounds._free_around, "and there for the next one")

	# Someone else's step a moment ago doesn't take the player's own away, not even of someone who stands right in them
	var here := Sounds.the().ears.position
	for place: Vector3 in [here + Vector3(3, 0, 0), here + Vector3(0.3, 0, 0), here]:
		var steps := [0]
		var count := func(_name: StringName, _volume: float, _pitch: float, _place: Variant) -> void: steps[0] += 1
		for i in 3:
			Sounds.play_at(&"dirt", place, REACH)
			sounds.played.connect(count)
			Sounds.play_at(&"dirt", here, REACH, 1.0, 1.0, 0.0, 0.0, true)
			sounds.played.disconnect(count)
			await wait(0.1)
		is_equal(steps[0], 3, "every step of the player's own is heard with someone %.1f m away" % place.distance_to(here))

	# When many dance the same, it's the closest one's step that is heard, in whatever order they come, and only that one
	Sounds.listen(Vector3.ZERO, 0.0)
	await wait(2.0)
	for order: String in ["the closest last", "the closest first", "mixed"]:
		var away := range(1, 41).map(func(i: int) -> float: return Sounds.CLOSE + i * 0.25)
		if order == "the closest last": away.reverse()
		elif order == "mixed": away.shuffle()
		sounds._often.clear()
		for far: float in away: Sounds.play_at(&"dirt", Vector3(far, 0, 0), REACH)
		var playing := sounds.get_children().filter(func(it: Node) -> bool: return it is AudioStreamPlayer3D and it.playing)
		is_equal(playing.map(func(it: Node) -> float: return it.position.x), [Sounds.CLOSE + 0.25], "40 at once, %s" % order)
		is_near(playing[0].volume_linear, SoundRecipes.ALL[&"dirt"].level * Sounds.fading(Sounds.CLOSE + 0.25, REACH), "and as loud as if they were alone", 0.001)
		is_equal(sounds._playing, 1, "one plays")
		await wait(1.0)
		is_equal(sounds._playing, 0, "and ends")

	# From places: the camera looks along -z, so +x is on the right
	Sounds.listen(Vector3(10, 1, 10), 0.0)
	var right := await loudest(Vector3(15, 1, 10))
	var left := await loudest(Vector3(5, 1, 10))
	var ahead := await loudest(Vector3(10, 1, 5))
	is_true(right.y > right.x * 3.0, "from the right: %s" % right)
	is_true(left.x > left.y * 3.0, "from the left: %s" % left)
	is_near(ahead.x / ahead.y, 1.0, "from ahead", 0.02)
	# Someone else's step is as loud as the player's own, right from its beginning
	for name: StringName in [&"stone", &"lantern"]:
		var strength := func(place: Variant) -> float:
			await peaks(func() -> void:
				sounds._often.clear()
				sounds._play(name, 1.0, 1.0, 0.0, place, place == null, 0.0, 0))
			return _strength
		var own: float = await strength.call(null)
		var beside: float = await strength.call(Vector3(10, 1, 9))
		is_near(linear_to_db(sqrt(beside / own)), 0.0, "%s is as loud a metre away as it is at the player" % name, 1.6)
	Sounds.listen(Vector3(10, 1, 10), -PI / 2)
	var turned := await loudest(Vector3(15, 1, 10))
	is_near(turned.x / turned.y, 1.0, "what the player turns to is ahead", 0.02)
	is_near((await peaks(func() -> void: Sounds.play_at(&"landing", Vector3(30, 1, 10), REACH))).length(), 0.0, "too far away", 0.0001)

	Sounds.change({ &"silenced": [&"steps"] })
	is_near((await peaks(func() -> void: Sounds.play(&"landing"))).length(), 0.0, "steps are turned off", 0.0001)
	Sounds.change({ &"silenced": [] })
	Sounds.set_away(true)
	is_near((await peaks(func() -> void: Sounds.play(&"landing"))).length(), 0.0, "nothing of the world in another tab", 0.0005)
	is_true((await peaks(func() -> void: Sounds.play(&"message"))).x > 0.05, "messages are heard in another tab")
	Sounds.set_away(false)
	await wait(0.6)

	# One that goes on, its volume, and the end of it
	var rain := Sounds.loop(&"rain")
	rain.set_volume(1.0)
	await wait(0.8)
	is_near(rain.volume(), 1.0, "rain comes up", 0.01)
	is_true((await peaks(func() -> void: pass)).x > 0.02, "rain is heard")
	rain.set_volume(0.0)
	await wait(4.0)
	is_true(rain._player == null and sounds._loops.is_empty(), "rain is gone for good")

	# Where loops start over, right through their end
	for name in SoundRecipes.ALL:
		if SoundRecipes.ALL[name].has("loops"): starts_over(name, sounds.cooked(name).variants[0])

	# Every single one, and no more than so many at once
	for name in SoundRecipes.ALL:
		if SoundRecipes.ALL[name].has("loops"): continue
		Sounds.play_at(name, Vector3(12, 1, 10), 20.0)
	is_true(sounds._playing <= Sounds.MOST, "no more than %d at once" % Sounds.MOST)
	await wait(12.0)
	is_true(sounds._playing == 0, "all of them end: %d go on" % sounds._playing)

func wait(seconds: float) -> void: await create_timer(seconds).timeout

# How high both ears go after something was played
func peaks(run_it: Callable) -> Vector2:
	await wait(0.4)
	heard.clear_buffer()
	run_it.call()
	await wait(0.4)
	var most := Vector2.ZERO
	_strength = 0.0
	for frame in heard.get_buffer(heard.get_frames_available()):
		most = most.max(frame.abs())
		_strength += frame.length_squared()
	return most

func loudest(place: Vector3) -> Vector2: return await peaks(func() -> void: Sounds.play_at(&"landing", place, REACH))

# Whether it's the same after its end as it was where it goes on from
func starts_over(name: StringName, stream: AudioStreamOggVorbis) -> void:
	var rate := AudioServer.get_mix_rate()
	var playback := stream.instantiate_playback()
	playback.start()
	var length := roundi(stream.get_length() * rate)
	var frames := playback.mix_audio(1.0, length + 4000)
	var from := roundi(stream.loop_offset * rate)
	# A few samples earlier or later can't be heard, but a jump can
	var least := INF
	for shift in range(-SHIFT, SHIFT + 1):
		var off := 0.0
		var all := 0.0
		for i in range(100, 1500):
			off += (frames[length + i] - frames[from + i + shift]).length_squared()
			all += frames[from + i].length_squared()
		least = minf(least, sqrt(off / all))
	is_true(least < 0.25, "%s starts over where it should: %.2f off" % [name, least])
