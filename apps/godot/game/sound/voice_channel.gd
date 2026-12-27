class_name VoiceChannel
extends RefCounted
# One voice chat the player is in: those close by, or their party (channel.ts). It decides whether they are in there, and whether
# their microphone is on.

# How long the microphone stays on after the player lets go of the key, in ms, for the end of the last word
const RELEASE := 200
# When to try again after the voice server was gone, in ms
const AGAIN := 10_000

# What lets the player in, { url, token, listensOnly, unseen }, or empty
var entry := {}
# The settings that this one has for itself
var is_open_mode := false
var volume := 1.0
# Whose voices should come, and who gets the player's
var from := {}
var to := {}
# How it is, and whether the microphone should be on
var is_connected := false
var is_on := false
var wanted := false
# How everyone sounds whose microphone is on, by the ids they have in there
var heard: Dictionary[String, Hearing.Heard] = {}
var _spoke_at := {}
var _was_open_mode := false
var _releases_at := INF
var _again_at := -INF

# Whether the player is in there, or about to be
func is_open() -> bool: return not entry.is_empty() and Time.get_ticks_msec() >= _again_at

func enter(with: Dictionary) -> void:
	leave()
	entry = with

func leave() -> void:
	_close()
	entry = {}
	_again_at = -INF

func _close() -> void:
	is_connected = false
	is_on = false
	wanted = false
	_releases_at = INF
	from = {}
	to = {}
	heard.clear()
	_spoke_at.clear()

# The player holds the key to talk, or lets go of it. With an open microphone it goes off and on instead.
func press(down: bool) -> void:
	if is_open_mode:
		if down: toggle()
	elif down: _turn(true)
	elif wanted: _releases_at = Time.get_ticks_msec() + RELEASE

func toggle() -> void: _turn(not wanted)

func _turn(on: bool) -> void:
	_releases_at = INF
	wanted = on and is_connected and not entry.listensOnly

# Goes along with the settings and the time. `is_barred` is whether the player can't talk for now.
func step(is_barred: bool) -> void:
	if is_open_mode != _was_open_mode:
		_was_open_mode = is_open_mode
		if is_connected: _turn(is_open_mode)
	if Time.get_ticks_msec() >= _releases_at: _turn(false)
	if is_barred: wanted = false

func room() -> VoiceLine.Chat:
	var one := VoiceLine.Chat.new()
	if not is_open(): return one
	one.url = entry.url
	one.token = entry.token
	one.sends = PackedStringArray(to.keys())
	one.talks = wanted
	return one

# Takes how it is by now. Returns whether something of that is new.
func take(state: VoiceLine.State) -> bool:
	if not is_open(): return false
	if state.is_lost:
		_close()
		_again_at = Time.get_ticks_msec() + AGAIN
		return true
	var is_new := is_connected != state.is_connected or is_on != state.is_on
	var has_come := state.is_connected and not is_connected
	is_connected = state.is_connected
	is_on = state.is_on
	if state.has_failed: wanted = false
	if has_come and is_open_mode: _turn(true)
	_hear(state.levels)
	return is_new

func _hear(levels: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	for id: String in heard.keys(): if not levels.has(id): heard.erase(id)
	for id: String in levels:
		if not from.has(id): continue
		if levels[id] > Hearing.TALKING: _spoke_at[id] = now
		var one: Hearing.Heard = heard.get_or_add(id, Hearing.Heard.new())
		one.talks = now - _spoke_at.get(id, -Hearing.GAP) < Hearing.GAP
		one.level = Hearing.fill_for(levels[id])
