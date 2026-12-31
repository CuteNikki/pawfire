class_name FriendCalls
extends RefCounted
# Who the player's friends are, and what can be done about them. All of these can be awaited, and tell
# in the chat how it went where that's said.

const ADDRESS := "/api/friends"
const BLOCKS := "/api/blocks"
const FAILED := "That didn't work. Try again in a moment."
const IS_STAFF := "{name} looks after the game, so nobody can block them. If they misuse that, report them"
# What someone is to the player, and where that is in the server's answer
const KINDS := { friend = "friends", asking = "asking", asked = "asked", blocked = "blocked" }
# What asking someone to be friends is called, and whether that's still to be done
const ASKS := {
	friend = { label = "Friends", disabled = true },
	asking = { label = "Be friends", disabled = false },
	asked = { label = "Asked", disabled = true },
	# Not before they are unblocked
	blocked = { label = "Add friend", disabled = true },
}

var session: Session
# The number of the last question, as an older answer may come later
var last_asked := 0
# Those the player just blocked, by all their ids, and the number of the first question whose answer knows about it
var _blocking := {}

func _init(its_session: Session) -> void: session = its_session

# "friend", "asking", "asked" or "blocked", or "" for someone at the camp who is nothing of that
func relation_to(player: String) -> String:
	if _blocking.has(player) or session.friends.get("unheard", {}).has(player): return "blocked"
	for kind: String in KINDS:
		for one: Dictionary in session.friends.get(KINDS[kind], []): if one.player == player: return kind
	return ""

# Whether the server hasn't said yet that it blocked someone. Until then, they may still be in the player's party.
func is_blocking() -> bool: return INF in _blocking.values()

# Everyone at the camp who is a friend, or in the player's party, by their ids
func close_ones() -> Dictionary:
	var found := {}
	for one: Dictionary in session.friends.get("friends", []) + session.party.get("members", []): if one.player: found[one.player] = true
	return found

# Someone at the camp to whisper to, who gets it anywhere if they are a friend
func whispered(id: String, called: String) -> Dictionary:
	for one: Dictionary in session.friends.get("friends", []): if one.player == id: return { id = id, name = called, friend = one.id }
	return { id = id, name = called }

# Where a friend is, in words
static func status_of(friend: Dictionary) -> String:
	if not friend.isOnline: return "Offline"
	if friend.inMenu: return "In the menu"
	if friend.player: return "Here with you"
	# At a private camp, or they don't want it seen
	if not friend.camp: return "Online"
	return ("Invites you to " if friend.invites else "At ") + friend.camp.name

# Finds out who the player's friends are, and where
func read() -> void:
	if session.account != "signed-in": return
	last_asked += 1
	var number := last_asked
	var answer := await session.api.send("GET", ADDRESS)
	if not answer or number != last_asked: return
	var muted := {}
	for id: String in answer.muted: muted[id] = true
	for id: String in _blocking.keys(): if _blocking[id] <= number: _blocking.erase(id)
	session.update({ friends = answer, muted = muted })

# Whenever someone signs in or out
func check() -> void:
	if session.account == "signed-in":
		read()
		return
	last_asked += 1
	_blocking.clear()
	session.update({ friends = {} })

# Does something about a friend, and shows what came of it. False when it didn't work.
func change(method: String, address: String) -> bool:
	var worked := await session.api.change(method, address)
	await read()
	return worked

# The name of someone who is a friend, or may become one
func called(id: String) -> String:
	for kind: String in ["friends", "asking", "asked"]:
		for one: Dictionary in session.friends.get(kind, []): if one.id == id: return one.name
	return ""

# As the other one hears it
func _be_glad() -> void: session.sound_wanted.emit(&"friendly", 1.0)

# These take the id of the friendship
func accept(id: String) -> bool:
	var worked := await change("PUT", "%s/%s" % [ADDRESS, id])
	if worked: _be_glad()
	return worked
# Ends it, says no, or takes asking back
func drop(id: String) -> bool: return await change("DELETE", "%s/%s" % [ADDRESS, id])
# To the camp the player is at
func invite(id: String) -> bool: return await change("POST", "%s/%s/invite" % [ADDRESS, id])
func block(id: String) -> bool:
	var who := session.chat.who_is(id, called(id))
	var ids := _hold_back(id)
	var leaves := session.party_calls.leaves_by_blocking(id)
	var answer := await session.api.ask("POST", "%s/%s/block" % [ADDRESS, id])
	var is_staff: bool = answer.get("body") is Dictionary and answer.body.get("result") == "staff"
	var worked := session.api.is_fine(answer) and not is_staff
	_settle(ids, worked)
	await read()
	if worked and leaves: session.party_calls.tell_left()
	if session.api.is_fine(answer) and is_staff: session.chat.add_about(who, IS_STAFF, "error")
	return worked

# Nothing goes to someone from the moment that the player blocks them, by their id at the camp or that of the friendship. Returns
# all that they go by, for `_settle` once the server has answered, right before it's asked again.
func _hold_back(id: String) -> Array:
	var ids := [id]
	for one: Dictionary in session.friends.get("friends", []): if id in [one.id, one.player]: ids = [one.id, one.player].filter(func(known: Variant) -> bool: return known != null)
	for known: String in ids: _blocking[known] = INF
	return ids

func _settle(ids: Array, is_blocked: bool) -> void:
	for id: String in ids:
		if is_blocked: _blocking[id] = last_asked + 1
		else: _blocking.erase(id)

func unblock(id: String) -> bool: return await change("DELETE", "%s/%s" % [BLOCKS, id])

# Tells in the chat how one of the above went. It's here, as whoever asked may be closed before there's an answer.
func tell_after(change: Callable, who: Dictionary, what: String) -> void:
	if await change.call(): session.chat.add_about(who, what)
	else: session.chat.fail(FAILED)

# Whether the player has an account. Tells them if they need one.
func has_account() -> bool:
	if session.account == "signed-in": return true
	session.chat.fail("Sign in first, from the menu" if session.account else "There are no accounts on this server")
	return false

# Asks someone at the camp to be friends, or says yes if they had asked, and tells in the chat how it went
func ask(player: String, called: String) -> void:
	if not has_account(): return
	if session.ghost.hidden:
		session.chat.fail("You can't ask anyone to be friends while nobody can see you")
		return
	var relation := relation_to(player)
	var who := session.chat.who_is(player, called)
	var answer := await session.api.send("POST", ADDRESS, { player = player })
	read()
	if not answer:
		session.chat.fail(FAILED)
		return
	match answer.result:
		"asked": session.chat.add_about(who, "You asked {name} to be friends")
		"friends":
			session.chat.add_about(who, "You and {name} are friends now")
			_be_glad()
		_:
			var problems := {
				already = "{name} is your friend already" if relation == "friend" else "{name} hasn't answered yet",
				blocked = "You blocked {name}. Unblock them first",
				guest = "{name} plays without an account, and needs one to be friends",
				gone = "{name} isn't here anymore",
				closed = "{name} doesn't take friend requests",
				full = "There is no room for more friends",
			}
			session.chat.add_about(who, problems.get(answer.result, FAILED), "error")

# Blocks someone at the camp, and tells in the chat how it went
func block_player(player: String, called: String) -> void:
	if not has_account(): return
	var who := session.chat.who_is(player, called)
	var ids := _hold_back(player)
	var leaves := session.party_calls.leaves_by_blocking(player)
	var answer := await session.api.send("POST", BLOCKS, { player = player })
	var result: String = answer.get("result", "")
	_settle(ids, result in ["blocked", "guest"])
	read()
	match result:
		"blocked": session.chat.add_about(who, "You blocked {name}")
		"guest": session.chat.add_about(who, "You blocked {name} for a day, as they play without an account")
		"staff": session.chat.add_about(who, IS_STAFF, "error")
		_: session.chat.add_about(who, "{name} isn't here anymore" if result else FAILED, "error")
	if leaves and result in ["blocked", "guest"]: session.party_calls.tell_left()

# Lets someone at the camp again, and tells in the chat how it went
func unblock_player(player: String, called: String) -> void:
	var who := session.chat.who_is(player, called)
	var id: String = session.friends.get("unheard", {}).get(player, "")
	var worked := id != "" and await unblock(id)
	session.chat.add_about(who, "You unblocked {name}" if worked else FAILED, "" if worked else "error")

# The server told about a friend, or that something changed if it's null
func hear(news: Variant) -> void:
	read()
	if not news: return
	var in_menu := session.is_in_menu()
	var lines := {
		asked = "{name} wants to be friends. Answer " + ("under Friends" if in_menu else "in the list of players"),
		accepted = "You and {name} are friends now",
		online = "{name} is online",
		invited = "{name} invites you to %s. Join under %sFriends" % [news.get("camp"), "" if in_menu else "Menu > "],
	}
	if lines.has(news.kind): session.chat.add_about(session.chat.who_is("", news.name, news.look), lines[news.kind])
