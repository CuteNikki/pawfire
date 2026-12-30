class_name VoiceLine
extends Node
# What carries voices: the page in the browser (voice_page.gd), and a plugin in the program (voice_program.gd). `Voice` says again
# and again how all of it should be, and the line sees to it, and says how it is. This one is for wherever there is neither.

# How it should be
class Wants extends RefCounted:
	# Where the player listens from, and which way they look, 0 for along -z
	var ears := Vector3.ZERO
	var yaw := 0.0
	# From how many metres away on voices can't be heard
	var silent_at := 20.0
	# How loud all of them are, from 0 to 1
	var loudness := 1.0
	# Which microphone, empty for the usual one, and what's taken out of what it hears
	var microphone := ""
	var without_noise := false
	var without_echo := false
	# Whether it's on for the player to try, without anyone else hearing it
	var is_tested := false
	# By what they are called
	var rooms: Dictionary[StringName, Chat] = {}

	# What the settings for the microphone are, as it has to be opened anew when they change
	func opening() -> Array: return [microphone, without_noise, without_echo]

# How one of the rooms with voices should be
class Chat extends RefCounted:
	# What lets the player in. Without it, they aren't in there.
	var url := ""
	var token := ""
	# Whose voices should come, and how loud each of them is, from 0 to 2
	var hears: Dictionary[String, float] = {}
	# Where those are. Without places, voices are just there.
	var places: Dictionary = {}
	var is_placed := false
	# Who may get the player's voice
	var sends: PackedStringArray = []
	# Whether the microphone is on in there
	var talks := false

# How a room is
class State extends RefCounted:
	var is_connected := false
	# It has lost the server, or couldn't reach it. It stays like that until it isn't wanted anymore.
	var is_lost := false
	var is_on := false
	# There's no microphone, or the player doesn't let the game use it
	var has_failed := false
	# How loud everyone is whose voice comes and whose microphone is on, from 0 to 1, without how loud the player has them
	var levels := {}

# Whether it carries any at all. Where it doesn't, there's nothing to see of the voice chat.
var carries := true
# How each room is, by what it's called
var states: Dictionary[StringName, State] = {}
# How loud the player is, or below 0 while their microphone is closed, and whether trying it didn't work
var level := -1.0
var has_failed := false
# The microphones there are, { id, name }. Browsers only tell once the player has let the game use one.
var devices: Array[Dictionary] = []
# The browser asks the player for their microphone right now
var is_asking := false

func apply(_wants: Wants) -> void: pass

func state_of(room: StringName) -> State:
	if not states.has(room): states[room] = State.new()
	return states[room]
