extends Node3D
# Someone in tools/voice/check.ts, in a browser or in the program. It says how it's with the voices, over and over, and gets told
# what to do: --told-by=<url> --me=<id>

# What the program has instead of a microphone: a tone
class Tone extends "res://game/sound/voice_program.gd":
	const HEIGHT := 440.0
	const LOUD := 0.2
	var _from := 0
	var _said := 0
	func _open(_called: String) -> bool:
		_from = Time.get_ticks_usec()
		_said = 0
		return true
	func _shut() -> void: pass
	func _frames() -> PackedVector2Array:
		var frames := PackedVector2Array()
		var until := int((Time.get_ticks_usec() - _from) * RATE / 1e6)
		while _said < until:
			frames.append(Vector2.ONE * LOUD * sin(TAU * HEIGHT * _said / RATE))
			_said += 1
		return frames
	func _find_devices() -> void: devices = [{ id = "tone", name = "A tone" }]

const OFTEN := 0.1

var session: Session
var voice: Voice
var there := {}
var told_by := ""
var me := ""
# What comes out of the speakers of the program, for how loud it is in each ear
var speakers := AudioEffectCapture.new()

func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--told-by="): told_by = argument.trim_prefix("--told-by=")
		if argument.begins_with("--me="): me = argument.trim_prefix("--me=")
	add_child(Camera3D.new())
	Sounds.the()
	session = Session.new(Storage.new("user://test-voices/" + me))
	add_child(session)
	session.update({ you = me, camp = { about = { voice = true } } })
	voice = Voice.new(session, null if OS.has_feature("web") else Tone.new())
	voice.places = func() -> Dictionary: return there.duplicate()
	add_child(voice)
	AudioServer.add_bus_effect(0, speakers)
	Sounds.listen(Vector3.ZERO, 0.0)
	var request := HTTPRequest.new()
	add_child(request)
	while true:
		request.request("%s?me=%s" % [told_by, me], [], HTTPClient.METHOD_POST, JSON.stringify(describe()))
		var answer: Array = await request.request_completed
		if answer[1] != 200: break
		for what: Array in JSON.parse_string(answer[3].get_string_from_utf8()): call(what[0], what[1])
		await get_tree().create_timer(OFTEN).timeout
	get_tree().quit()

func describe() -> Dictionary:
	var ears := Vector2.ZERO
	for frame in speakers.get_buffer(speakers.get_frames_available()): ears = ears.max(frame.abs())
	var heard := {}
	for id in voice.heard: heard[id] = [voice.heard[id].talks, voice.heard[id].level, voice.heard[id].is_silenced]
	return {
		channels = voice.channels, heard = heard, party = voice.in_party.keys(), ears = [ears.x, ears.y], level = voice.my_level(), devices = voice.devices,
		chat = session.chat.lines.size(), frames = Engine.get_frames_per_second(), testing = voice.is_testing,
	}

func enter(what: Dictionary) -> void: voice.enter(what.chat, what.entry)
func leave(what: Dictionary) -> void: voice.leave(what.chat)
func press(what: Dictionary) -> void: voice.press(what.chat, what.down)
func update(what: Dictionary) -> void: session.update(what)
func change(what: Dictionary) -> void: voice.change(what)
func test(what: Dictionary) -> void: voice.test(what.on)
func place(what: Dictionary) -> void: for id: String in what: there[id] = Vector3(what[id][0], what[id][1], what[id][2])
