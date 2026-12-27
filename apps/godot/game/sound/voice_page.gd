class_name VoicePage
extends VoiceLine
# Voices in the browser: a script next to the page does it with LiveKit's own library and the browser's microphone and speakers
# (tools/voice/page.ts, the only JavaScript there is). It gets how all should be as text, and answers with how it is.

const SCRIPT := "voices.js"
# When to get it again, if it isn't there by then, in ms
const AGAIN := 15_000

var _window := JavaScriptBridge.get_interface("window")
var _again_at := 0
var _voices: JavaScriptObject

func apply(wants: Wants) -> void:
	if _voices == null:
		# It's a lot, so only those who use it get it
		if wants.is_tested or wants.rooms.values().any(func(room: Chat) -> bool: return room.url != ""): _load()
		if _voices == null: return
	var rooms := {}
	for called in wants.rooms: rooms[called] = _describe(wants.rooms[called])
	var answer: Dictionary = JSON.parse_string(_voices.step(JSON.stringify({
		ears = _list(wants.ears) + [wants.yaw], silentAt = wants.silent_at, loudness = wants.loudness, isTested = wants.is_tested,
		microphone = { id = wants.microphone, withoutNoise = wants.without_noise, withoutEcho = wants.without_echo }, rooms = rooms,
	})))
	for called: String in answer.rooms:
		var state := state_of(called)
		var now: Dictionary = answer.rooms[called]
		state.is_connected = now.isConnected
		state.is_lost = now.isLost
		state.is_on = now.isOn
		state.has_failed = now.hasFailed
		state.levels = now.levels
	level = answer.level
	has_failed = answer.hasFailed
	is_asking = answer.isAsking
	devices.assign(answer.devices)

func _load() -> void:
	var now := Time.get_ticks_msec()
	if now >= _again_at:
		_again_at = now + AGAIN
		var document: JavaScriptObject = _window.document
		var script: JavaScriptObject = document.createElement("script")
		script.src = SCRIPT
		document.head.appendChild(script)
	_voices = _window.pawfireVoices

static func _describe(room: Chat) -> Dictionary:
	var places := {}
	for id in room.hears: if room.places.has(id): places[id] = _list(room.places[id])
	return { url = room.url, token = room.token, hears = room.hears, sends = room.sends, talks = room.talks, places = places if room.is_placed else null }

static func _list(place: Vector3) -> Array: return [place.x, place.y, place.z]
