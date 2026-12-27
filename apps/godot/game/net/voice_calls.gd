class_name VoiceCalls
extends RefCounted
# apps/game/src/mutes.ts and volumes.ts: whose voice the player doesn't want to hear, and how loud everyone else's is

# How loud voices are, in percent of how they come in. Some microphones are quiet.
const LEAST := 0
const USUAL := 100
const MOST := 200
const STEP := 10
const MUTES := "/api/mutes"

var session: Session

func _init(its_session: Session) -> void: session = its_session

# Turns someone's voice off for the player, or on again, and tells in the chat how it went
func set_muted(id: String, called: String, on: bool) -> void:
	var who := session.chat.who_is(id, called)
	var done := "You muted {name}" if on else "You unmuted {name}"
	if session.account == "signed-in":
		var answer := await session.api.send("PUT", MUTES, { who = id, muted = on })
		await session.friend_calls.read()
		match answer.get("result", ""):
			"done": session.chat.add_about(who, done)
			"guest": session.chat.add_about(who, "{name} plays without an account, so nobody hears them", "error")
			"": session.chat.add_about(who, FriendCalls.FAILED, "error")
			_: session.chat.add_about(who, "{name} isn't here anymore", "error")
		return
	# Nobody else knows about it, so it lasts until one of them leaves. Someone in the party has two ids.
	var muted := session.muted.duplicate()
	for one in [id] + ids_in_party(id, session.party):
		if on: muted[one] = true
		else: muted.erase(one)
	session.update({ muted = muted })
	session.chat.add_about(who, done)

func volume_of_player(id: String) -> int: return volume_of(id, session.volumes, session.friends, session.party)

# Changes how loud someone's voice is for the player, in percent
func set_volume(id: String, volume: int) -> void:
	session.update({ volumes = with_volume(id, volume, session.volumes, session.friends, session.party) })
	# Only friends can be told apart from everyone else the next time. Without an answer from the server, those that were there
	# before are still friends.
	var kept: Array = read_volumes().keys()
	for one: Dictionary in session.friends.get("friends", []): kept.append(one.id)
	var saved := {}
	for one: String in session.volumes: if one in kept: saved[one] = session.volumes[one]
	session.storage.write(Storage.VOLUMES, saved)

func read_volumes() -> Dictionary: return parse_volumes(session.storage.read(Storage.VOLUMES))

# Makes volumes, by the ids someone goes by, of whatever was saved
static func parse_volumes(saved: Variant) -> Dictionary:
	var volumes := {}
	if not saved is Dictionary: return volumes
	for id: String in saved: if Checked.is_number(saved[id]) and saved[id] >= LEAST and saved[id] <= MOST: volumes[id] = int(saved[id])
	return volumes

static func ids_in_party(id: String, party: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for member: Dictionary in party.get("members", []):
		if member.id != id and member.player != id: continue
		if member.player: ids.append(member.player)
		ids.append(member.id)
		break
	return ids

# What someone goes by for longer than they are here, by one of the other ids they have
static func friend_id_of(id: String, friends: Dictionary) -> String:
	for one: Dictionary in friends.get("friends", []): if one.player == id or one.member == id: return one.id
	return ""

# Everything someone goes by: as a friend, at the camp and in the party
static func ids_of(id: String, friends: Dictionary, party: Dictionary) -> Array[String]:
	var ids := ids_in_party(id, party)
	var friend := friend_id_of(id, friends)
	if friend: ids.push_front(friend)
	ids.append(id)
	return ids

# How loud someone is for the player, in percent
static func volume_of(id: String, volumes: Dictionary, friends: Dictionary, party: Dictionary) -> int:
	for one in ids_of(id, friends, party): if volumes.has(one): return volumes[one]
	return USUAL

# The volumes with someone's changed. Friends keep theirs, and others until one of them leaves.
static func with_volume(id: String, volume: int, volumes: Dictionary, friends: Dictionary, party: Dictionary) -> Dictionary:
	var ids := ids_of(id, friends, party)
	var changed := volumes.duplicate()
	for one in ids: changed.erase(one)
	if volume == USUAL: return changed
	var friend := friend_id_of(id, friends)
	for one in ([friend] if friend else ids): changed[one] = volume
	return changed
