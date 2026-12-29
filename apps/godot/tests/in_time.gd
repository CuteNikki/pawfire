extends "res://tests/checks.gd"
# Sounds that go on, such as waves: that everyone hears the same part of them at the same moment, also after the clock turned out to be another
# one, and that two of the same are never heard as one with an echo

const STEP := 0.05
# How far off the player may be from where it should be, in seconds, as sound is made in bits
const EXACT := 0.12

func run() -> void:
	root.add_child(Camera3D.new())
	SharedTime.exact = 1790000000.0
	await process_frame
	await joins()
	await comes_back()
	pairs()

# How far the part that's heard is from the one that everyone else hears
func _off(loop: SoundLoop) -> float:
	var stream := loop._player.stream as AudioStreamOggVorbis
	var length := stream.get_length() - stream.loop_offset
	return absf(fposmod(loop._player.get_playback_position() - loop._part_now(stream) + length / 2, length) - length / 2)

# As the sky does it, for so many seconds
func _wait(seconds: float) -> void:
	var until := Time.get_ticks_usec() / 1e6 + seconds
	var last := Time.get_ticks_usec()
	while Time.get_ticks_usec() / 1e6 < until:
		await process_frame
		SharedTime.exact += (Time.get_ticks_usec() - last) / 1e6
		last = Time.get_ticks_usec()

# From the home screen to a camp, whose clock is another one
func joins() -> void:
	for placed: bool in [false, true]:
		var waves := Sounds.loop(&"waves", placed)
		waves.set_volume(0.8)
		await _wait(0.5)
		var first := waves._player
		is_true(_off(waves) < EXACT, "it begins %.2f s off" % _off(waves))
		SharedTime.exact += 4.6
		is_true(_off(waves) > 1.0, "another clock")
		await _wait(0.3)
		is_true(waves._player == first and waves._leaving == null, "nothing changes at once")
		# One fades into the other, and nobody hears more or less of it meanwhile
		var least := INF
		var most := 0.0
		var both := 0
		for i in int((SoundLoop.OFF_FOR + SoundLoop.FADES + 1.0) / STEP):
			waves.step(STEP)
			if waves._leaving == null: continue
			both += 1
			var loud := sqrt(waves._player.volume_linear ** 2 + waves._leaving.volume_linear ** 2)
			least = minf(least, loud)
			most = maxf(most, loud)
		is_true(both > SoundLoop.FADES / STEP * 0.8 and most < least * 1.02, "both for %d steps, between %.3f and %.3f" % [both, least, most])
		is_true(waves._player != first and waves._leaving == null, "then only the new one is left")
		await _wait(0.3)
		is_true(_off(waves) < EXACT, "which is %.2f s off" % _off(waves))
		var second := waves._player
		await _wait(0.5)
		for i in 200: waves.step(STEP)
		is_true(waves._player == second and waves._leaving == null, "and stays")
		waves.stop()

# Silent, but not for long enough to be gone, while the clock changed
func comes_back() -> void:
	var waves := Sounds.loop(&"waves")
	waves.set_volume(0.8)
	await _wait(0.4)
	var player := waves._player
	waves.set_volume(0.0)
	for i in 10: waves.step(STEP)
	waves._silent = -100.0
	SharedTime.exact += 7.3
	for i in int(SoundLoop.OFF_FOR / STEP) + 2: waves.step(STEP)
	is_true(waves._player == player and waves._leaving == null, "nobody hears it, so it doesn't have to fade")
	await _wait(0.3)
	is_true(_off(waves) < EXACT, "it's %.2f s off when it comes back" % _off(waves))
	waves.stop()

# Whichever of them starts first, stops and starts again
func pairs() -> void:
	var one := Sounds.loop(&"waves", true)
	var other := Sounds.loop(&"waves", false, 0.5)
	var stream := Sounds.the().cooked(&"waves").variants[0] as AudioStreamOggVorbis
	var length := stream.get_length() - stream.loop_offset
	for order: Array in [[one, other], [other, one]]:
		order[0].set_volume(1.0)
		order[0].step(STEP)
		order[1].set_volume(1.0)
		order[1].step(STEP)
		order[0].stop()
		order[0].set_volume(1.0)
		order[0].step(STEP)
		is_near(fposmod(one._part_now(stream) - other._part_now(stream), length), length / 2, "they are half of it apart", 0.001)
		one.stop()
		other.stop()
	# Every second one of a sound that there is
	var ambience := Ambience.new()
	var noises := Noises.new()
	var seen := {}
	for owner: Object in [ambience, noises]:
		for property in owner.get_property_list():
			if not owner.get(property.name) is SoundLoop: continue
			var loop: SoundLoop = owner.get(property.name)
			var is_like := [loop._name, loop._behind]
			is_true(not seen.has(is_like), "%s and %s would be at the same part" % [property.name, seen.get(is_like, "")])
			seen[is_like] = property.name
	is_true([&"fire", 0.0] in seen.keys() and [&"fire", 0.5] in seen.keys(), "a fire and torches")
