class_name UiState
extends RefCounted
# Everything that the interface shows: what store.ts is for Pawfire. The game sets it with `UiState.the.change({ ... })`, and
# whoever shows some of it hears about it from `changed`. Things have the same fields as the server's messages, in snake_case.

signal changed(name: StringName)

# How many lines the chat keeps
const CHAT_LINES := 60

static var the := UiState.new()

# &"menu", &"joining", &"playing" or &"reconnecting"
var phase := &"menu"
var error := ""
# They are at a camp, and on their way to another one
var is_moving := false
# This device can't draw the game
var is_unsupported := false
var name := ""
var look: Dictionary = LookNames.FIRST.duplicate()
# The characters they saved, to go back to
var kept: Array[Dictionary] = []
# What they have caught, by what it is: { number, smallest, biggest, special }
var catches: Dictionary = {}
# &"guest" or &"signed-in". Empty until the server has said so, or when it has no accounts.
var account := &""
# Who they are at Discord: { id, name, avatar }
var person: Dictionary = {}
# What others see of them, while they are signed in and the server has said so
var privacy: Dictionary = {}
# { friends, asking, asked, blocked }, once the server has said so
var friends: Dictionary = {}
var has_sign_in_failed := false
# Whether there has been a controller since the game began
var has_pad := false
# Whether there's only the world to see, for a picture of it
var is_photo := false
# Everyone at the camp by id, oneself included: { name, is_owner, role, portrait }
var players: Dictionary = {}
# How long it takes to each of them and back, in ms, once that's known
var pings: Dictionary = {}
# What it's like at the camp, for everyone there: { about, may_change, time, weather, season }
var camp: Dictionary = {}
# The camp to join next, { code, name }, or nothing for everyone's
var target: Dictionary = {}
# The camps there are to go to, once the server has said so: { camps, mine }
var camps: Dictionary = {}
# One's own id
var you := ""
# Who is close enough to do something with: { id, name, does, ... }
var neighbor: Dictionary = {}
# What there is to do right here
var offer: Dictionary = {}
# The game they play at a table, if they sit at one
var board: Dictionary = {}
# Whether there's snow within reach to make a snowball of (&"near"), or one in the player's paw (&"held")
var snowball := &""
# Whether the player holds their lantern or torch
var light := false
# The voice chats there are for the player, near and party: { is_connected, is_on, listens_only, unseen }
var channels: Dictionary = { &"near": {}, &"party": {} }
# What the player can't do for now, and why
var bars: Dictionary = {}
# For those who look after the game: whether nobody sees them, whether they fly, and how many reports are open
var ghost: Dictionary = { &"hidden": false, &"flying": false }
var reports := 0
# What the player is asked once more before it's done about someone
var asking: Dictionary = {}
# Their party, { members, leader, you, ... }, and those who want them in theirs
var party: Dictionary = {}
var party_invites: Array = []
# Those whose voice the player doesn't want to hear, by their ids at the camp and in the party
var muted: Dictionary = {}
# How loud someone's voice is for them, by the ids they go by
var volumes: Dictionary = {}
# Lines of { key, from, who, title, parts, tone }
var chat: Array[Dictionary] = []
# Who gets what is typed into the chat, unless it's everyone: { id, name, friend }
var whisper_to: Dictionary = {}
# Or whether that's their party
var to_party := false
# How often something else than the chat has opened it to write to someone
var chat_opened := 0
# Who whispered to the player last
var last_whisper := ""

func change(changes: Dictionary) -> void:
	var news: Array[StringName] = []
	for one: StringName in changes:
		if typeof(get(one)) == typeof(changes[one]) and get(one) == changes[one]: continue
		set(one, changes[one])
		news.append(one)
	for one in news: changed.emit(one)
