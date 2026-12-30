class_name Voice
extends Node
# Voices of those who are close, which get quieter the further away they are, and of the player's party, wherever they are
# (voice.ts). Others aren't even sent. Pawfire's players hear those of the Godot version, and the other way around.
#   var voice := Voice.new(session)        add it to the tree. It gets by on its own with what the session says,
#   voice.change(Settings.the.values)      with the settings, again whenever they change,
#   Sounds.listen(place, yaw)              and where the player is, which it knows from the sounds
#   voice.press(&"near", true)             the key to talk is down, or up again; &"party" for the one to talk to the party
#   voice.toggle(&"near")                  the button for it
#   voice.heard                            whose microphone is on, by their ids at the camp, the player's own too: { id: Hearing.Heard }
#   voice.in_party                         the same by the ids in the party
#   voice.channels                         what the buttons show, and `channels_changed` when it's something else

signal channels_changed
# The browser asks the player for their microphone, or doesn't anymore. They need the mouse for that.
signal asked(is_asking: bool)

const PROGRAM := "res://game/sound/voice_program.gd"
const NEAR := &"near"
const PARTY := &"party"
# How often it looks who is where, in seconds
const STEP := 0.1
# The settings it knows, see `Settings`
const USUAL := {
	&"voice": true, &"microphone": &"push", &"party_microphone": &"push", &"microphone_id": "", &"noise_suppression": false,
	&"echo_cancellation": false, &"voice_volume": 100, &"party_volume": 100, &"hears_until": 20, &"heard_until": 20,
	&"main_volume": 100, &"background": &"messages",
}

var session: Session
var line: VoiceLine
# Returns where everyone else is, as a Vector3 by their ids at the camp. Usually that's where the session last showed them.
var places := Callable()
var heard: Dictionary[String, Hearing.Heard] = {}
var in_party: Dictionary[String, Hearing.Heard]:
	get: return _rooms[PARTY].heard
# { near, party }, each { is_connected, is_on, listens_only, unseen }, or empty without one
var channels := { NEAR: {}, PARTY: {} }
# The microphones there are, { id, name }. Browsers only tell once the player has let the game use one.
var microphones: Array[Dictionary]:
	get: return line.devices
# Whether the player tries their microphone
var is_testing := false

var _settings := USUAL.duplicate()
var _rooms: Dictionary[StringName, VoiceChannel] = { NEAR: VoiceChannel.new(), PARTY: VoiceChannel.new() }
var _next_step := 0.0
var _was_asking := false
var _me := Hearing.Heard.new()
var _spoke_at := -Hearing.GAP

func _init(its_session: Session, its_line: VoiceLine = null) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	session = its_session
	line = its_line if its_line else make_line()
	add_child(line)
	session.voice_entered.connect(enter)
	session.voice_left.connect(leave)
	session.browser.run_in_background(step)

static func make_line() -> VoiceLine:
	if OS.has_feature("web"): return VoicePage.new()
	if is_possible(): return load(PROGRAM).new()
	var none := VoiceLine.new()
	none.carries = false
	return none

# In programs only where the plugin is, which there isn't for every system
static func is_possible() -> bool: return OS.has_feature("web") or ClassDB.class_exists(&"LiveKitRoom")

func change(changes: Dictionary) -> void:
	for name: StringName in USUAL: if changes.has(name): _settings[name] = changes[name]
	_soon()

func enter(chat: StringName, entry: Dictionary) -> void:
	var one := _rooms[chat]
	# It goes on while they go from camp to camp
	if chat == PARTY and one.is_open() and one.entry.party == entry.party and one.entry.member == entry.member: return
	one.enter(entry)
	step()

func leave(chat: StringName) -> void:
	if _rooms[chat].entry.is_empty(): return
	_rooms[chat].leave()
	step()

# The player holds the key to talk, or lets go of it
func press(chat: StringName, down: bool) -> void:
	# Lets go of it in any case, or they would be heard without knowing
	if down and not _may_talk(chat): return
	_rooms[chat].press(down)
	_soon()

# The same for those without keys
func toggle(chat: StringName) -> void:
	if not _may_talk(chat): return
	_rooms[chat].toggle()
	_soon()

# Says why not, if so
func _may_talk(chat: StringName) -> bool:
	if not _settings.voice: return false
	var entry := _rooms[chat].entry
	if entry.is_empty():
		if chat == NEAR and session.camp and not session.camp.about.voice: session.chat.fail("The owner has turned the voice chat off at this camp")
		return false
	if entry.unseen: session.chat.fail("You can't talk while you listen without being seen")
	elif session.ghost.hidden and chat == NEAR: session.chat.fail("You can't talk while nobody sees you")
	elif entry.listensOnly: session.chat.fail("Guests can only listen. Sign in from the menu to talk")
	else: return not session.moderation.is_barred("voice")
	return false

# Opens the microphone for the player to see `my_level`, without sending it to anyone, until it's called with false. Returns
# whether there is one that may be used, once the player has answered their browser.
func try_microphone(on: bool) -> bool:
	is_testing = on
	step()
	while is_testing and line.level < 0.0: await get_tree().process_frame
	return is_testing

# Whether someone else says something that the player hears
func is_talked_to() -> bool:
	for all: Dictionary in [heard, in_party]:
		for id: String in all: if id != session.you and all[id].talks and not all[id].is_silenced: return true
	return false

# How loud the player is, from 0 to 1, while their microphone is on or they try it
func my_level() -> float: return Hearing.fill_for(line.level) if line.level > 0.0 else 0.0

func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_WM_WINDOW_FOCUS_OUT: return
	# The key goes up somewhere else, where the game doesn't hear of it
	for chat in _rooms: if not _rooms[chat].is_open_mode: _rooms[chat].press(false)

func _soon() -> void: _next_step = 0.0

func _process(seconds: float) -> void:
	_next_step -= seconds
	if _next_step <= 0.0: step()

func step() -> void:
	_next_step = STEP
	var near := _rooms[NEAR]
	var party := _rooms[PARTY]
	near.is_open_mode = _settings.microphone == &"open"
	party.is_open_mode = _settings.party_microphone == &"open"
	near.volume = _settings.voice_volume / 100.0
	party.volume = _settings.party_volume / 100.0
	var ears := Sounds.the().ears
	var there: Dictionary = places.call() if places.is_valid() else _places()
	for id: String in there.keys(): if session.friend_calls.relation_to(id) == "blocked": there.erase(id)
	near.from = Hearing.who_is_near(ears.position, there, near.from, _settings.hears_until, Hearing.GETS_FROM, Hearing.GETS_UNTIL)
	near.to = Hearing.who_is_near(ears.position, there, near.to, _settings.heard_until, Hearing.SENDS_FROM, Hearing.SENDS_UNTIL)
	var members := {}
	for one: Dictionary in session.party_calls.others(): members[one.id] = true
	party.from = members
	party.to = members

	var wants := VoiceLine.Wants.new()
	wants.ears = ears.position
	wants.yaw = ears.rotation.y
	wants.silent_at = _settings.hears_until
	wants.loudness = 0.0 if Sounds.is_away() and _settings.background == &"nothing" else (_settings.main_volume / 100.0) ** 2
	wants.microphone = _settings.microphone_id
	wants.without_noise = _settings.noise_suppression
	wants.without_echo = _settings.echo_cancellation
	wants.is_tested = is_testing
	for chat in _rooms:
		_rooms[chat].step(session.bars.get("voice") != null)
		var room := _rooms[chat].room() if _settings.voice else VoiceLine.Chat.new()
		for id: String in _rooms[chat].from: room.hears[id] = 0.0 if session.muted.has(id) else _rooms[chat].volume * session.voices.volume_of_player(id) / 100.0
		wants.rooms[chat] = room
	wants.rooms[NEAR].places = there
	wants.rooms[NEAR].is_placed = true
	line.apply(wants)
	_take()
	_look()

# Where the others are as they were last shown
func _places() -> Dictionary:
	var there := {}
	for id: String in session.motions:
		var motion: RemoteMotion = session.motions[id]
		if motion.last_time > 0.0: there[id] = motion.shown.place()
	return there

func _take() -> void:
	for chat in _rooms:
		var state := line.state_of(chat)
		var one := _rooms[chat]
		var was_on := one.is_on
		if not _settings.voice: one._close()
		else: one.take(state)
		if one.is_on != was_on and not one.entry.is_empty(): Sounds.play(&"talk_on" if one.is_on else &"talk_off")
		if state.has_failed: _say_why()
		# It answers a frame later in the browser, and the player waits for that
		if one.is_on != one.wanted: _soon()
	if is_testing:
		_soon()
		if line.has_failed: is_testing = false
	if line.is_asking != _was_asking:
		_was_asking = line.is_asking
		asked.emit(_was_asking)

func _say_why() -> void:
	session.chat.fail("There's no microphone, or your %s doesn't let the game use it" % ("browser" if OS.has_feature("web") else "device"))

# What there is to see of it all
func _look() -> void:
	for chat in _rooms: for id in _rooms[chat].heard: _rooms[chat].heard[id].is_silenced = session.muted.has(id)
	heard = _rooms[NEAR].heard.duplicate()
	# Those of the party who are here as well
	for one: Dictionary in session.party.get("members", []):
		var theirs: Hearing.Heard = in_party.get(one.id)
		if not one.player or not theirs: continue
		if not heard.has(one.player) or theirs.level >= heard[one.player].level: heard[one.player] = theirs
	if session.you and line.level >= 0.0 and (_rooms[NEAR].is_on or _rooms[PARTY].is_on):
		var now := Time.get_ticks_msec()
		if line.level > Hearing.TALKING: _spoke_at = now
		_me.talks = now - _spoke_at < Hearing.GAP
		_me.level = my_level()
		heard[session.you] = _me
	var shown := {}
	for chat in _rooms:
		var one := _rooms[chat]
		shown[chat] = {} if one.entry.is_empty() or not line.carries else { is_connected = one.is_connected, is_on = one.is_on, listens_only = one.entry.listensOnly, unseen = one.entry.unseen }
	if shown == channels: return
	channels = shown
	channels_changed.emit()
