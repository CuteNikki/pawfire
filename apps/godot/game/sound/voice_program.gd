extends VoiceLine
# Voices in the program, over the plugin in addons/godot-livekit. It isn't in the browser's version, and only loaded where the
# plugin is.

# How many times a second there's something to hand on, which is what LiveKit wants
const PARTS := 100
# What voices come as
const RATE := 48000
# How much of a voice is kept ready, in seconds, as it doesn't arrive evenly
const READY := 0.06
const HOLDS := 0.16
# How much of what's heard is kept for looking at it, in seconds
const KEPT := 0.5
# How quickly a voice gets louder and quieter, in seconds
const FOLLOWS := 0.05
# Every so many samples are enough to tell how loud something is
const SKIPS := 8
const SILENT := 0.00001

# Someone else's voice, on a bus of its own to tell how loud it is
class Incoming extends RefCounted:
	var track: LiveKitTrack
	var stream: LiveKitAudioStream
	var player: Node
	var bus: StringName
	var meter := AudioEffectCapture.new()
	var level := 0.0
	var volume := 0.0
	var wanted := 0.0
	var holds := 0

# One voice chat the player is in
class Talk extends RefCounted:
	var key := ""
	var room := LiveKitRoom.new()
	var is_ready := false
	var wants: Chat
	var voices: Dictionary[String, Incoming] = {}
	# Whom the server gives the player's voice, or null until it was told
	var allowed: Variant = null
	var source: LiveKitAudioSource
	var track: LiveKitLocalAudioTrack
	# It isn't tried again before the player lets go of the key
	var is_refused := false

var _talks: Dictionary[StringName, Talk] = {}
var _made := 0
# The settings that the microphone was opened with, or empty while it's closed
var _opened := []
var _rate := RATE
# Does to the player's voice what the settings say, and takes what comes out of the speakers out of it
var _cleaner: LiveKitAudioProcessingModule
var _speakers: AudioEffectCapture
var _mine := PackedFloat32Array()
var _played := PackedFloat32Array()

func _init() -> void: process_mode = PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	for called: StringName in _talks.keys(): _leave(called)
	_close()

func apply(wants: Wants) -> void:
	for called in wants.rooms:
		var room := wants.rooms[called]
		var key := "%s %s" % [room.url, room.token] if room.url else ""
		if _talks.has(called) and _talks[called].key != key: _leave(called)
		if key and not _talks.has(called): _join(called, key, room)
	_open_for(wants)
	for called in _talks: _step(called, wants)
	if devices.is_empty() or wants.is_tested: _find_devices()

# --- Coming and going

func _join(called: StringName, key: String, wants: Chat) -> void:
	var talk := Talk.new()
	talk.key = key
	talk.wants = wants
	_talks[called] = talk
	var state := State.new()
	states[called] = state
	# By their numbers, as things that know each other would never be freed
	var id := talk.get_instance_id()
	var its := func() -> Talk: return _talks.get(called) if _talks.has(called) and _talks[called].get_instance_id() == id else null
	talk.room.connected.connect(func() -> void: if its.call(): its.call().is_ready = true)
	# It has to be told again after it lost the player
	talk.room.reconnected.connect(func() -> void: if its.call(): its.call().allowed = null)
	talk.room.disconnected.connect(func() -> void: if its.call(): state.is_lost = true)
	talk.room.connection_failed.connect(func(why: String) -> void:
		push_warning("Voice chat: ", why)
		if its.call(): state.is_lost = true)
	talk.room.track_subscribed.connect(func(track: LiveKitTrack, _publication: LiveKitRemoteTrackPublication, who: LiveKitRemoteParticipant) -> void:
		if its.call() and track.get_kind() == LiveKitTrack.KIND_AUDIO: _add(its.call(), who.get_identity(), track))
	talk.room.track_unsubscribed.connect(func(track: LiveKitTrack, _publication: LiveKitRemoteTrackPublication, who: LiveKitRemoteParticipant) -> void:
		var now: Talk = its.call()
		# Another one of theirs may have come already
		if now and now.voices.has(who.get_identity()) and now.voices[who.get_identity()].track == track: _silence(now, who.get_identity()))
	talk.room.participant_disconnected.connect(func(who: LiveKitRemoteParticipant) -> void: if its.call(): _silence(its.call(), who.get_identity()))
	talk.room.connect_to_room(wants.url, wants.token, { auto_subscribe = false })

func _leave(called: StringName) -> void:
	var talk := _talks[called]
	_talks.erase(called)
	states[called] = State.new()
	for id: String in talk.voices.keys(): _silence(talk, id)
	talk.room.disconnect_from_room()

func _step(called: StringName, wants: Wants) -> void:
	var talk := _talks[called]
	var state := states[called]
	talk.wants = wants.rooms[called]
	state.is_connected = talk.is_ready and not state.is_lost
	state.has_failed = false
	if not state.is_connected: return
	var sends := Array(talk.wants.sends)
	sends.sort()
	if sends != talk.allowed:
		talk.allowed = sends
		talk.room.get_local_participant().set_track_subscription_permissions(false, PackedStringArray(sends))
	var people := talk.room.get_remote_participants()
	state.levels.clear()
	for id: String in people:
		var is_heard: bool = talk.wants.hears.has(id)
		var has_microphone := false
		for publication: LiveKitRemoteTrackPublication in people[id].get_track_publications().values():
			if publication.get_subscribed() != is_heard: publication.set_subscribed(is_heard)
			if not publication.get_muted(): has_microphone = true
		if talk.voices.has(id) and has_microphone: state.levels[id] = _level_of(talk.voices[id])
	for id in talk.voices:
		var voice := talk.voices[id]
		voice.wanted = talk.wants.hears.get(id, 0.0)
		if not talk.wants.is_placed: continue
		if not talk.wants.places.has(id): voice.wanted = 0.0
		else:
			voice.player.position = talk.wants.places[id]
			voice.wanted *= Hearing.fading(wants.ears.distance_to(voice.player.position), wants.silent_at)
	_talk(talk, state)

# --- What others say

func _add(talk: Talk, id: String, track: LiveKitTrack) -> void:
	_silence(talk, id)
	var voice := Incoming.new()
	_made += 1
	voice.bus = StringName("voice %d" % _made)
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, voice.bus)
	AudioServer.set_bus_volume_linear(AudioServer.bus_count - 1, SILENT)
	# This comes before the bus gets louder or quieter
	voice.meter.buffer_length = KEPT
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, voice.meter)
	if talk.wants.is_placed:
		var player := AudioStreamPlayer3D.new()
		# Only for the side it comes from
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.attenuation_filter_db = 0.0
		player.panning_strength = Sounds.SIDES
		player.area_mask = 0
		voice.player = player
	else: voice.player = AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = RATE
	stream.buffer_length = HOLDS
	voice.player.stream = stream
	voice.player.bus = voice.bus
	add_child(voice.player)
	voice.player.play()
	voice.track = track
	voice.stream = LiveKitAudioStream.from_track(track)
	talk.voices[id] = voice

func _silence(talk: Talk, id: String) -> void:
	if not talk.voices.has(id): return
	var voice := talk.voices[id]
	talk.voices.erase(id)
	if voice.stream: voice.stream.close()
	voice.player.queue_free()
	AudioServer.remove_bus(AudioServer.get_bus_index(voice.bus))

func _level_of(voice: Incoming) -> float:
	var frames := voice.meter.get_buffer(voice.meter.get_frames_available())
	if frames.is_empty(): return voice.level
	var sum := 0.0
	for i in range(0, frames.size(), SKIPS): sum += frames[i].length_squared()
	voice.level = sqrt(sum / ceilf(frames.size() / float(SKIPS)))
	# From somewhere it's as loud in both ears together as it came in, and otherwise in each of them
	if voice.player is AudioStreamPlayer: voice.level *= Sounds.MIDDLE
	return voice.level

func _process(seconds: float) -> void:
	for called in _talks:
		for voice: Incoming in _talks[called].voices.values(): _hand_on(voice, seconds)
	if _opened: _listen()

func _hand_on(voice: Incoming, seconds: float) -> void:
	if voice.volume != voice.wanted:
		voice.volume = lerpf(voice.volume, voice.wanted, 1.0 - exp(-seconds / FOLLOWS))
		if absf(voice.volume - voice.wanted) < Sounds.SMALL: voice.volume = voice.wanted
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(voice.bus), maxf(voice.volume, SILENT))
	var playback: AudioStreamGeneratorPlayback = voice.player.get_stream_playback()
	if not playback or not voice.stream: return
	voice.holds = maxi(voice.holds, playback.get_frames_available())
	# It ran out, or just began: some silence first gives the rest time to arrive
	if playback.get_frames_available() >= voice.holds:
		var silence := PackedVector2Array()
		silence.resize(int(READY * RATE))
		playback.push_buffer(silence)
	voice.stream.poll(playback)

# --- What the player says

func _talk(talk: Talk, state: State) -> void:
	if not talk.wants.talks: talk.is_refused = false
	if state.is_on == talk.wants.talks or talk.is_refused: return
	if talk.wants.talks and not _opened:
		talk.is_refused = true
		state.has_failed = true
		return
	if not talk.wants.talks: talk.track.mute()
	elif talk.track: talk.track.unmute()
	else:
		talk.source = LiveKitAudioSource.create(_rate, 1)
		talk.track = LiveKitLocalAudioTrack.create("microphone", talk.source)
		talk.room.get_local_participant().publish_track(talk.track, { source = LiveKitTrack.SOURCE_MICROPHONE })
	state.is_on = talk.wants.talks

# Opens the microphone for whoever needs it, and closes it once nobody does. After the first word it stays open until the player
# leaves, as it takes a moment.
func _open_for(wants: Wants) -> void:
	has_failed = false
	var is_needed := wants.is_tested
	for called in _talks:
		var talk := _talks[called]
		if talk.track or (wants.rooms[called].talks and talk.is_ready and not talk.is_refused): is_needed = true
	if not is_needed: _close()
	elif _opened != wants.opening():
		_close()
		if _open(wants.microphone): _opened = wants.opening()
		else:
			has_failed = true
			return
		_cleaner = LiveKitAudioProcessingModule.create({
			echo_cancellation = wants.without_echo, noise_suppression = wants.without_noise, auto_gain_control = true, high_pass_filter = true,
		})
		if wants.without_echo:
			_cleaner.set_stream_delay_ms(int(AudioServer.get_output_latency() * 1000.0))
			_speakers = AudioEffectCapture.new()
			_speakers.buffer_length = KEPT
			AudioServer.add_bus_effect(0, _speakers)

func _close() -> void:
	if not _opened: return
	_opened = []
	level = -1.0
	_cleaner = null
	_mine.clear()
	_played.clear()
	_shut()
	if not _speakers: return
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _speakers:
			AudioServer.remove_bus_effect(0, i)
			break
	_speakers = null

# Hands on what the microphone picked up since the last frame
func _listen() -> void:
	if _speakers:
		var rate := int(AudioServer.get_mix_rate())
		_mix(_speakers.get_buffer(_speakers.get_frames_available()), _played)
		var part := rate / PARTS
		var done := 0
		while _played.size() - done >= part:
			_cleaner.process_reverse_stream(_played.slice(done, done + part), rate, 1)
			done += part
		_played = _played.slice(done)
	_mix(_frames(), _mine)
	var part := _rate / PARTS
	var done := 0
	var sum := 0.0
	while _mine.size() - done >= part:
		var clean := _cleaner.process_stream(_mine.slice(done, done + part), _rate, 1)
		done += part
		for i in range(0, clean.size(), SKIPS): sum += clean[i] ** 2
		for called in _talks:
			# What's said while it's off isn't meant for anyone
			if _talks[called].source and states[called].is_on: _talks[called].source.capture_frame(clean, _rate, 1, part)
	_mine = _mine.slice(done)
	if done: level = lerpf(maxf(level, 0.0), sqrt(sum / (done / float(SKIPS))), 0.5)

static func _mix(frames: PackedVector2Array, into: PackedFloat32Array) -> void:
	for frame in frames: into.append((frame.x + frame.y) / 2.0)

# --- The device itself, which tests don't have

func _open(called: String) -> bool:
	# Without the one that the player picked, any other one will do
	AudioServer.input_device = called if called in AudioServer.get_input_device_list() else "Default"
	if AudioServer.set_input_device_active(true) != OK: return false
	_rate = int(AudioServer.get_input_mix_rate())
	AudioServer.get_input_frames(AudioServer.get_input_frames_available())
	return true

func _shut() -> void: AudioServer.set_input_device_active(false)
func _frames() -> PackedVector2Array: return AudioServer.get_input_frames(AudioServer.get_input_frames_available())

# Those there were when it last looked
var _listed := PackedStringArray()

func _find_devices() -> void:
	var there := AudioServer.get_input_device_list()
	# Finding out their names takes a moment
	if there == _listed: return
	_listed = there
	devices.assign(MicrophoneNames.of(Array(there).filter(func(called: String) -> bool: return called != "Default")))
