class_name UiGame
extends RefCounted
# What the interface asks the game to do: what session.ts, friends.ts and the like are for Pawfire's. This one does nothing, and
# is for trying the interface. The game has its own that extends it, and sets it as `Ui.game`. What it does shows in `UiState`.
# Those that ask the server can be awaited.

# One of the interface's own sounds, by the name of its recipe
func play_sound(_name: StringName) -> void: pass
# How the game and its menus sound together: whether one is open
func set_menu_open(_on: bool) -> void: pass

# Where there's more to read about the game, such as its terms. Empty if there's no such place.
func website() -> String: return ""

# --- Going somewhere. A target is { code, name }, or empty for everyone's camp.
func set_target(target: Dictionary) -> void: UiState.the.change({ &"target": target })
func join(_target: Dictionary) -> void: pass
func move(_target: Dictionary) -> void: pass
func leave() -> void: pass
func respawn() -> void: pass
# Only programs can: browsers have their own way
func quit() -> void: pass

# --- Camps
# Reads UiState.camps again
func read_camps() -> void: pass
func invite_to(code: String) -> String: return ServerAddress.LIVE + "/join?camp=" + code
# The player's own, see `mine` of the server: { about, sky, ... }. Null if they have none, or "unreachable".
func read_own_camp() -> Variant: return null
func change_own_camp(_details: Dictionary, _changes: Array) -> bool: return true
# Returns what it's listed as, or an empty one if it didn't work
func make_camp(_details: Dictionary, _changes: Array) -> Dictionary: return {}
# Gives the player's own camp, { code, name }, another code. Returns what went wrong, or "".
func recode_camp(_own: Dictionary) -> String: return ""
# The one they are at
func change_details(_details: Dictionary) -> void: pass
func change_sky(_change: Dictionary) -> void: pass
# The camp's clock, in ms
func now() -> float: return Time.get_ticks_msec()

# --- The player's character
func change_name(name: String) -> void: UiState.the.change({ &"my_name": name })
func change_look(parts: Dictionary) -> void: UiState.the.change({ &"look": UiState.the.look.merged(parts, true) })
func set_species(species: String) -> void: change_look({ species = species })
func set_hat(hat: String) -> void: change_look({ hat = hat })
func set_glasses(glasses: String) -> void: change_look({ glasses = glasses })
func set_face(face: String) -> void: change_look({ face = face })
func set_clothes(clothes: String) -> void: change_look({ clothes = clothes })
func set_back(back: String) -> void: change_look({ back = back })
func set_eyes(color: String) -> void: change_look({ eyes = color, otherEye = color })
func keep_look() -> void: UiState.the.change({ &"kept": UiState.the.kept + [UiState.the.look] })
func drop_look(look: Dictionary) -> void: UiState.the.change({ &"kept": UiState.the.kept.filter(func(one: Dictionary) -> bool: return one != look) })
# Has the character look into the camera
func set_posing(_on: bool) -> void: pass
# Shows the floatie, or what gives light, while its color is picked
func try_floatie(_on: bool) -> void: pass
func try_light(_on: bool) -> void: pass
func look_behind(_on: bool) -> void: pass
# How much of the screen a menu covers, from the left, the bottom and the top, for the character to stand in the rest
func set_menu_size(_left: float, _bottom: float, _top: float) -> void: pass
# A picture of someone's face, or null while there's none. `then` is called once there is.
func picture_of(_look: Dictionary, _then: Callable) -> Texture2D: return null
# The same of something to catch, or only its shape while it's `known` to nobody
func picture_of_find(_find: String, _is_known: bool, _then: Callable) -> Texture2D: return null

# --- The account
func sign_in() -> void: pass
# While the program waits for that: opens the page again, or gives up
func open_sign_in() -> void: pass
func cancel_sign_in() -> void: pass
# Whether the player can sign in with Steam here, and who they are there
func has_steam() -> bool: return false
# Whether Steam runs, even if they can't sign in with it
func is_on_steam() -> bool: return false
# Whether there's a keyboard on the screen for whoever has only a controller
func has_screen_keyboard() -> bool: return false
func steam_name() -> String: return ""
func sign_in_with_steam() -> void: pass
func connect_steam() -> void: pass
func connect_discord() -> void: pass
func open_connect() -> void: pass
func cancel_connect() -> void: pass
# The other way around, for "discord" or "steam". Says how it went: Accounts.disconnect_from
func disconnect_from(_place: String) -> String: return "done"
func sign_out() -> bool: return true
func delete_account() -> bool: return true
# The name of the file, or "" if that didn't work
func download_data() -> String: return "pawfire-data.json"
func change_privacy(changes: Dictionary) -> bool:
	UiState.the.change({ &"privacy": UiState.the.privacy.merged(changes, true) })
	return true
# The picture at an address, or null while there's none
func picture_at(_address: String, _then: Callable) -> Texture2D: return null

# --- Friends, by the id of the friendship, or of someone at the camp
func read_friends() -> void: pass
func accept_friend(_id: String) -> bool: return true
func drop_friend(_id: String) -> bool: return true
func invite_friend(_id: String) -> bool: return true
func block_friend(_id: String) -> bool: return true
func unblock(_id: String) -> bool: return true
func ask_player(_player: String, _name: String) -> void: pass
func block_player(_player: String, _name: String) -> void: pass
func unblock_player(_player: String, _name: String) -> void: pass

# --- The party
func create_party() -> bool: return true
func leave_party() -> bool: return true
func end_party() -> bool: return true
func set_party_public(_on: bool) -> bool: return true
func set_comes_along(_on: bool) -> bool: return true
func call_party() -> bool: return true
func go_to_leader() -> void: pass
func promote_member(_id: String) -> bool: return true
func remove_member(_id: String) -> bool: return true
func invite_to_party(_id: String, _name: String, _look := {}) -> bool: return true
func join_party(_id: String, _name: String, _look := {}) -> bool: return true
func join_party_of(_id: String, _name: String) -> bool: return true
func decline_party(_id: String) -> bool: return true
# Those that anyone can join, or null
func read_public_parties() -> Variant: return []

# --- Looking after the game or a camp
func read_moderation() -> Dictionary: return {}
func take_measure(_target: Dictionary, _name: String, _asked: Dictionary, _look: Variant = null) -> bool: return true
func lift_measure(_id: String) -> bool: return true
func close_report(_id: String) -> bool: return true
func read_report_sound(_id: String) -> PackedByteArray: return PackedByteArray()
# For the whole game, and only for developers, who have to type the name
func pick_game_moderator(_player: String, _name: String, _typed: String) -> void: pass
func drop_game_moderator(_id: String) -> bool: return true
# What the benchmark found for others, only for developers: see BenchmarkCalls
func read_benchmarks() -> Variant: return []
func read_benchmark(_id: String) -> String: return ""
func drop_benchmark(_id: String) -> bool: return true
# What was done, see Moderation. All may be empty, and so is what comes back if it didn't work.
func read_staff_history(_kind: String, _name: String, _before: String) -> Dictionary: return {}
func report(_player: String, _name: String, _reason: String, _note: String) -> void: pass
func send_out(_player: String, _name: String, _stays: bool) -> void: pass
# A camp is CampTeamCalls.OWN, or the code of one they help with: see UiState.camp_address
func read_kept_out(_camp: String) -> Variant: return []
func let_in(_camp: String, _id: String) -> bool: return true
# Only for the player's own camp
func pick_camp_moderator(_player: String, _name: String) -> void: pass
func drop_camp_moderator(_id: String, _name: String, _camp: String) -> void: pass
func stop_helping(_camp: String) -> bool: return true
func read_camp_moderators(_camp: String) -> Variant: return []
# What was done there, see CampTeam. Empty if that didn't work.
func read_camp_history(_camp: String, _before: String) -> Dictionary: return {}
func set_hidden(_on: bool) -> void: pass
func set_flying(_on: bool) -> void: pass
func go_to(_player: String) -> void: pass
func look_into(_report: String) -> void: pass
func bring(_player: String) -> void: pass
func announce(_text: String) -> void: pass

# --- The chat
# Whether the server gets what they write and do right now, which it doesn't after losing the connection
func is_heard() -> bool: return true
# Whether they write something that others at the camp will get, everyone or only `_player`
func write(_on: bool, _player: String) -> void: pass
func say(_text: String) -> void: pass
func whisper(_text: String, _player: String) -> void: pass
# What the player does, for everyone to read
func say_action(_text: String) -> void: pass
# "dice" or "coin"
func roll(_of: String) -> void: pass
func say_to_friend(_text: String, _friend: String) -> void: pass
func say_to_party(_text: String) -> void: pass
# Something that only the player reads
func add_line(title: String, text: String, tone := "") -> void:
	var line := { key = Time.get_ticks_usec(), from = {}, who = {}, title = title, parts = [{ text = text, mention = false }], tone = tone, at = Time.get_ticks_msec() }
	UiState.the.change({ &"chat": UiState.the.chat + [line] })
# The same about someone, next to their face. Their name goes where the text has {name}. `id` is theirs at the camp, in the
# party, or that of a friendship or an invite.
func add_about(_id: String, name: String, text: String, tone := "") -> void: add_line("", text.replace("{name}", name), tone)
# Whether the player has an account, and whether there are parties on this server. Both tell them if not.
func has_account() -> bool: return UiState.the.is_signed_in()
func has_parties() -> bool: return UiState.the.account != &""
# Tells them that they can't write ("chat") or talk ("voice"), if that's so
func is_barred(_from: String) -> bool: return false
# Whether they wrote so much to &"camp", &"friend" or &"party" just now that nobody would get more of it. Tells them so.
func is_too_quick(_whom: StringName) -> bool: return false
# What someone is to the player: "friend", "asking", "asked", "blocked" or ""
func relation_to(_id: String) -> String: return ""
# Whether the player just blocked someone, who may still be in their party
func is_blocking() -> bool: return false

# --- Playing
func emote(_name: String, _move := "") -> void: pass
func stop_emote() -> void: pass
func current_emote() -> String: return ""
# &"walk" or &"run" while they are on their way, or nothing
func pace() -> StringName: return &""
# Whether they are on land with nothing in the works, rather than in the water, in the air, or fishing or roasting something
func is_on_foot() -> bool: return true
func jump() -> void: pass
func sink(_is_down: bool) -> void: pass
func snowball() -> void: pass
# Whether a snowball leaves their paw right now
func is_throwing() -> bool: return false
func set_light(_on: bool) -> void: pass
# Puts it on, or takes it off
func toggle_floatie() -> void: pass
# Away for a while, or back
func set_away(_on: bool) -> void: pass
func take_offer() -> void: pass
# Keeps the neighbor from changing, for as long as there's a choice to make about them
func keep_neighbor(_on: bool) -> void: pass
# "pat" or "hug"
func touch(_touch: String) -> void: pass
# The same with someone who may not be the closest
func touch_someone(_touch: String, _id: String) -> void: pass
func dance_along() -> void: pass
func cook(_food: String) -> void: pass
func offer_food() -> void: pass
func accept_food() -> void: pass
# At a table
func play_game(_game: String) -> void: pass
func next_at_table() -> void: pass
func promote_pawn(_into: String) -> void: pass
func give_up() -> void: pass
func get_up() -> void: pass
# { you: { x, z, facing, floor }, others: { id: { x, z } } }
func whereabouts() -> Dictionary: return {}
# Marks who that is in the world, only for the player, or nobody with ""
func point_out(_id: String) -> void: pass
# The land that is there, for its map, or of another island
func picture_of_island(_size: String, _seed: int, _then: Callable) -> Texture2D: return null
# Has that picture be sharp enough to get closer to, or not anymore
func sharpen_island(_size: String, _seed: int, _on: bool) -> void: pass

# --- The voices of others, and the player's own
func has_voices() -> bool: return true
func has_discord() -> bool: return true
func set_muted(_id: String, _name: String, _on: bool) -> void: pass
func set_volume(_id: String, _percent: int) -> void: pass
func volume_of(_id: String) -> int: return VoiceLimits.USUAL
# Turns the microphone on or off
func set_talking(_on: bool, _channel := &"near") -> void: pass
# The key for it was pressed or let go of. Depending on the settings, that's for as long as it's held, or until the next time.
func press_talk(channel: StringName, is_down: bool) -> void:
	if Settings.of(&"microphone" if channel == &"near" else &"party_microphone") != &"open": set_talking(is_down, channel)
	elif is_down: set_talking(not UiState.the.channels[channel].get("is_on", false), channel)
# How loud someone in the party is right now, from 0 to 1, by their id there. Below 0 while their microphone is off.
func loudness_in_party(_id: String) -> float: return -1
# { id, name } of each
func microphones() -> Array: return []
# Starts or stops trying the microphone, without sending it to anyone. Returns whether there is one that may be used.
func try_microphone(_on: bool) -> bool: return true
# How loud it is right now, from 0 to 1, for as long as it's tried
func microphone_level() -> float: return 0

# --- Settings
func open_benchmark() -> void: pass
# Shakes the controller or the phone for a moment
func buzz() -> void: pass
func can_vibrate() -> bool: return OS.has_feature("mobile") or OS.has_feature("web_android")
# { fps, drawing: ms, calls, triangles, memory: bytes, delay: ms to the server and back, or below 0 }
func performance() -> Dictionary: return { fps = Engine.get_frames_per_second() }
