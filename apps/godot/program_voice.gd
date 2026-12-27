extends Node
# Voice chat for the program, over the godot-livekit plugin: what tools/voice/voice.ts does in the browser, with the same
# numbers as Pawfire. Only loaded where the plugin is, as the browser doesn't have it.

const DISTANCE := 20.0
const LOUD_UNTIL := 1.5
# From how many metres past what can be heard a voice is fetched, and until where it stays
const GETS := { from = 3.0, until = 6.0 }
# The same for who gets the player's voice. Nobody does any earlier than they want.
const SENDS := { from = 0.0, until = 1.0 }
# Our addition to the plugin, which its own releases don't have
const PERMIT := "set_track_subscription_permissions"
# How loud it has to be to count as talking, and how long someone still talks after that, in ms
const TALKING := 0.012
const GAP := 250
const RATE := 48000
# What is sent at once: 10 ms
const PART := RATE / 100
# How much of a voice is kept ready, in seconds, as it doesn't arrive evenly
const READY := 0.06
const HOLDS := 0.16
# A voice further away than this is too quiet to tell whether it says something
const QUIETEST := 0.02

var room: LiveKitRoom
var state := "off"
var wanted := false
var is_on := false
var source: LiveKitAudioSource
var track: LiveKitLocalAudioTrack
# Takes what comes out of the speakers out of what goes into the microphone
var cleaner: LiveKitAudioProcessingModule
var speakers := AudioEffectCapture.new()
var ears := AudioListener3D.new()
var from := {}
var to := {}
# Whom the server gives the player's voice, or null until it was told
var allowed: Variant = null
var voices := {}
var mine := PackedFloat32Array()
var played := PackedFloat32Array()

func _ready() -> void:
	add_child(ears)
	speakers.buffer_length = 0.5
	AudioServer.add_bus_effect(0, speakers)

func join(url: String, token: String) -> void:
	leave()
	ears.make_current()
	state = "connecting"
	room = LiveKitRoom.new()
	room.connected.connect(func() -> void: state = "ready")
	# It has to be told again after it lost the player
	room.reconnected.connect(func() -> void: allowed = null)
	room.disconnected.connect(func() -> void: state = "lost")
	room.connection_failed.connect(func(why: String) -> void: state = "failed: " + why)
	room.track_subscribed.connect(func(heard: LiveKitTrack, _publication: LiveKitRemoteTrackPublication, who: LiveKitRemoteParticipant) -> void:
		if heard.get_kind() == LiveKitTrack.KIND_AUDIO: add(who.get_identity(), heard))
	room.track_unsubscribed.connect(func(_heard: LiveKitTrack, _publication: LiveKitRemoteTrackPublication, who: LiveKitRemoteParticipant) -> void: silence(who.get_identity()))
	room.participant_disconnected.connect(func(who: LiveKitRemoteParticipant) -> void:
		silence(who.get_identity())
		from.erase(who.get_identity()))
	room.connect_to_room(url, token, { auto_subscribe = false })

func leave() -> void:
	for id in voices.keys(): silence(id)
	if room: room.disconnect_from_room()
	if track: AudioServer.set_input_device_active(false)
	room = null
	track = null
	source = null
	wanted = false
	is_on = false
	from = {}
	to = {}
	allowed = null
	state = "off"

func _exit_tree() -> void: leave()

func press(on: bool) -> void: wanted = on

func add(id: String, heard: LiveKitTrack) -> void:
	silence(id)
	# On a way of its own, to tell how loud it is
	var bus := "voice " + id
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 0.2
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, meter)
	var player := AudioStreamPlayer3D.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = RATE
	stream.buffer_length = HOLDS
	player.stream = stream
	player.bus = bus
	# Pawfire's own fading is used, without voices getting dull further away
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.attenuation_filter_cutoff_hz = 20500
	player.volume_linear = 0.0
	add_child(player)
	player.play()
	voices[id] = { player = player, meter = meter, bus = bus, stream = LiveKitAudioStream.from_track(heard), spoke_at = -INF, holds = 0 }

func silence(id: String) -> void:
	if not voices.has(id): return
	var voice: Dictionary = voices[id]
	voices.erase(id)
	if voice.stream: voice.stream.close()
	voice.player.queue_free()
	AudioServer.remove_bus(AudioServer.get_bus_index(voice.bus))

func _process(_seconds: float) -> void:
	if state != "ready": return
	for id in voices:
		var voice: Dictionary = voices[id]
		var playback: AudioStreamGeneratorPlayback = voice.player.get_stream_playback()
		if not playback or not voice.stream: continue
		voice.holds = maxi(voice.holds, playback.get_frames_available())
		# It ran out, or just began: some silence first gives the rest time to arrive
		if playback.get_frames_available() >= voice.holds: playback.push_buffer(filled(int(READY * RATE)))
		voice.stream.poll(playback)
	apply()
	send()

func filled(count: int) -> PackedVector2Array:
	var silent := PackedVector2Array()
	silent.resize(count)
	return silent

func apply() -> void:
	# Nothing is said before the server knows who may hear it
	if is_on == wanted or (wanted and allowed == null): return
	if not wanted: track.mute()
	elif track: track.unmute()
	else:
		if AudioServer.set_input_device_active(true) != OK or int(AudioServer.get_input_mix_rate()) != RATE:
			state = "no microphone"
			wanted = false
			get_tree().create_timer(5.0).timeout.connect(func() -> void: if state == "no microphone": state = "ready")
			return
		cleaner = LiveKitAudioProcessingModule.create({ echo_cancellation = true, auto_gain_control = true, high_pass_filter = true })
		cleaner.set_stream_delay_ms(int(AudioServer.get_output_latency() * 1000.0))
		source = LiveKitAudioSource.create(RATE, 1)
		track = LiveKitLocalAudioTrack.create("microphone", source)
		room.get_local_participant().publish_track(track, { source = LiveKitTrack.SOURCE_MICROPHONE })
	is_on = wanted
	# What was said before isn't meant for anyone
	AudioServer.get_input_frames(AudioServer.get_input_frames_available())
	mine.clear()

# Hands on what the microphone picked up since the last frame
func send() -> void:
	take(speakers.get_buffer(speakers.get_frames_available()), played)
	if not track: return
	take(AudioServer.get_input_frames(AudioServer.get_input_frames_available()), mine)
	while played.size() >= PART:
		cleaner.process_reverse_stream(played.slice(0, PART), RATE, 1)
		played = played.slice(PART)
	while mine.size() >= PART:
		var clean := cleaner.process_stream(mine.slice(0, PART), RATE, 1)
		mine = mine.slice(PART)
		if is_on: source.capture_frame(clean, RATE, 1, PART)

func take(frames: PackedVector2Array, into: PackedFloat32Array) -> void:
	for frame in frames: into.append((frame.x + frame.y) / 2.0)

# How loud a voice is from so far away, as the browser works it out for Pawfire
func loudness(away: float) -> float:
	return 1.0 - (clampf(away, LOUD_UNTIL, DISTANCE) - LOUD_UNTIL) / (DISTANCE - LOUD_UNTIL)

# As in the browser: ten times a second, with where everyone is. Returns the state and who talks.
func step(places: String) -> String:
	var talking := {}
	var known: Dictionary = JSON.parse_string(places)
	if state == "ready":
		var at := Vector3(known.ears.x, known.ears.y, known.ears.z)
		ears.position = at
		ears.rotation.y = known.ears.yaw
		var people := room.get_remote_participants()
		var near := {}
		var close := {}
		for id in known.others:
			var place := Vector3(known.others[id][0], known.others[id][1], known.others[id][2])
			var away := place.distance_to(at)
			if away < DISTANCE + (GETS.until if from.has(id) else GETS.from): near[id] = true
			if away < DISTANCE + (SENDS.until if to.has(id) else SENDS.from): close[id] = true
			if voices.has(id):
				voices[id].player.position = place
				voices[id].player.volume_linear = loudness(away)
				if says(voices[id], loudness(away)): talking[id] = 1.0
		for id in people:
			for publication in people[id].get_track_publications().values():
				if publication.get_subscribed() != near.has(id): publication.set_subscribed(near.has(id))
		from = near
		to = close
		permit()
	return JSON.stringify({ state = state, isOn = is_on, talking = talking })

# Only those close by get the player's voice, whatever they ask for
func permit() -> void:
	var now := to.keys()
	now.sort()
	if now == allowed: return
	allowed = now
	var player := room.get_local_participant()
	if player.has_method(PERMIT): player.call(PERMIT, false, PackedStringArray(now))
	else: print("This plugin can't choose who gets the voice")

func says(voice: Dictionary, volume: float) -> bool:
	var frames: PackedVector2Array = voice.meter.get_buffer(voice.meter.get_frames_available())
	if volume > QUIETEST and frames.size():
		var sum := 0.0
		for i in range(0, frames.size(), 8): sum += frames[i].length_squared()
		if sqrt(sum / ceilf(frames.size() / 8.0)) / volume > TALKING: voice.spoke_at = Time.get_ticks_msec()
	return Time.get_ticks_msec() - voice.spoke_at < GAP
