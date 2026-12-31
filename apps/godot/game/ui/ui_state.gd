class_name UiState
extends RefCounted
# Everything that the interface shows: what store.ts is for Pawfire. The game sets it with `UiState.the.change({ ... })`, and
# whoever shows some of it hears about it from `changed`. Most of it is called the same as in Session, and is in the same shape,
# which is that of the server's messages.

signal changed(name: StringName)

static var the := UiState.new()

# &"menu", &"joining", &"playing" or &"reconnecting"
var phase := &"menu"
var error := ""
# They are at a camp, and on their way to another one
var is_moving := false
# This device can't draw the game
var is_unsupported := false
var my_name := ""
# The last name for them or a camp that the server said no to
var bad_name := ""
# See Looks
var look: Dictionary = Looks.random_look()
# The characters they saved, to go back to
var kept: Array = []
# What they have caught, see Collection
var catches: Dictionary = {}
# &"guest" or &"signed-in". Empty until the server has said so, or when it has no accounts.
var account := &""
# Who they are at Discord: { name, picture: its address, or null }
var person: Dictionary = {}
# Where they can sign in to their account from: { discord, steam }, and whether the server lets people in from Steam at all
var connected: Dictionary = {}
var takes_steam := false
# How far connecting the other one is: empty, or { state, to }, see game/net/steam/steam_sign_in.gd
var connecting: Dictionary = {}
# "moderator", "developer" or "", as the account says
var account_role := ""
# What others see of them, while they are signed in and the server has said so
var privacy: Dictionary = {}
# See Friends, once the server has said so
var friends: Dictionary = {}
var has_sign_in_failed := false
# How far signing in with the program is: empty, or { state, code, address }, see ProgramSignIn
var signing_in: Dictionary = {}
# Whether there has been a controller since the game began
var has_pad := false
# Whether there's only the world to see, for a picture of it
var is_photo := false
# Everyone at the camp by id, oneself included: { name, look, isOwner, isCampModerator: null on older servers, role: one
# of Moderation.ROLES, or null }
var players: Dictionary = {}
# How long it takes to each of them and back, in ms, once that's known
var pings: Dictionary = {}
# What it's like at the camp, for everyone there: { about: see Camps, mayChange, sky: see CampSky }
var camp: Dictionary = {}
# The camp to join next, { code, name }, or nothing for everyone's
var target: Dictionary = {}
# The camps there are to go to, once the server has said so: { camps, mine: null if they have none }
var camps: Dictionary = {}
var is_camps_unreachable := false
# One's own id
var you := ""
# Who is close enough to do something with: { id, name, open: waits for a hug, dances: does something to join, hungry: takes food,
# treat: what they hold out, or "" }
var neighbor: Dictionary = {}
# What there is to do right here: { kind: see OfferButton.LABELS, seat: { table, seat, game, other } to &"play" }
var offer: Dictionary = {}
# The game they play at a table, if they sit at one: what Session.play_of says, and `promotes`: what their pawn is about to become,
# and `looks`: "board" or "around"
var board: Dictionary = {}
# Whether there's snow within reach to make a snowball of (&"near"), or one in the player's paw (&"held")
var snowball := &""
# Whether the player holds their lantern or torch
var light := false
# The voice chats there are for the player, near and party: { is_connected, is_on, listens_only, unseen }, or an empty one
var channels: Dictionary = { &"near": {}, &"party": {} }
# What the player can't do for now, and why, see Moderation
var bars: Dictionary = {}
# For those who look after the game: whether nobody sees them, whether they fly, and how many reports are open
var ghost: Dictionary = { &"hidden": false, &"flying": false }
var reports := 0
# What the player is asked once more before it's done about someone: { about: "block", "send-out", "keep-out", "camp-moderator",
# "drop-camp-moderator" (with the name of a `camp` that isn't this one), "stop-helping" (id is the address of the camp, and name its name),
# "new-code" (id is the code that it has, and name the name of the camp), "game-moderator" or "report", id, name }, with { look, camp, since } to tell whom that's about for a game moderator, or { about: "measure", target: { player } or { report }, measure, reason, name }
var asking: Dictionary = {}
# Their party, and those who want them in theirs, see Parties
var party: Dictionary = {}
var party_invites: Array = []
# Those whose voice the player doesn't want to hear, by their ids at the camp and in the party
var muted: Dictionary = {}
# How loud someone's voice is for them, by the ids they go by
var volumes: Dictionary = {}
# Lines of ChatLines
var chat: Array = []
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

# --- What more than one page asks

func is_in_menu() -> bool: return phase == &"menu" or phase == &"joining"
# On the way to a camp, whether it's from another one or not
func is_busy() -> bool: return is_moving or phase == &"joining"
# On purpose, there's nothing to say about it
func is_lost() -> bool: return phase == &"reconnecting" and not is_moving
# What to say about something that didn't work: nothing while the connection is lost, as every page of the menu says that on top already
func unless_lost(words: String) -> String: return "" if is_lost() else words
func called() -> String: return Texts.clean_text(my_name, Protocol.MAX_NAME_LENGTH)
func is_guest() -> bool: return account == &"guest"
func is_signed_in() -> bool: return account == &"signed-in"
# "moderator", "developer" or "", also without a camp
func my_role() -> String:
	var role: Variant = players.get(you, {}).get("role", account_role)
	return role if role is String else ""
func about() -> Dictionary: return camp.get("about", {})
# What everyone's camp is called, as far as the server has said so: it's the first one
func hub_name() -> String: return camps.camps[0].name if camps.get("camps") else String(Camps.EVERYONES_CAMP.name)
# What someone is at this camp, see CampTeam. The player themselves, if nobody else is meant.
func camp_rank(id := you) -> String: return CampTeam.rank_of(players.get(id, {}))
# How the camp they are at and look after is called when asking about it, see CampTeamCalls
func camp_address() -> String: return CampTeamCalls.OWN if camp_rank() == CampTeam.OWNER or not about().get("code") else about().code
func party_others() -> Array: return party.get("members", []).filter(func(member: Dictionary) -> bool: return member.id != party.you)

# Opens the chat to write to someone, or to the party without anyone
func write_to(whom := {}) -> void: change({ &"whisper_to": whom, &"to_party": whom.is_empty(), &"chat_opened": chat_opened + 1 })
