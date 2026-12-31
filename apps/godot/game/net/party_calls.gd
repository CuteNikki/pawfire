class_name PartyCalls
extends RefCounted
# The player's party. All of these can be awaited, say whether it worked, and tell in the chat how it went.

const ADDRESS := "/api/party"
const PARTIES := "/api/parties"
const BLOCKED := "You blocked {name}. Unblock them first"

var session: Session

# Which run of the server the player's party is on, or "" without one or on an older server
var run := ""

func _init(its_session: Session) -> void: session = its_session

# Guests can be in parties too, so it says who they are
func send(method: String, address: String, body: Variant = null) -> Dictionary:
	return await session.api.send(method, address, body, session.api.as_guest())

# Whether this server has parties. Tells the player if not.
func has_parties() -> bool:
	if session.account: return true
	session.chat.fail("There are no parties on this server")
	return false

# The others in the player's party
func others() -> Array:
	return session.party.get("members", []).filter(func(member: Dictionary) -> bool: return member.id != session.party.you)

func is_leader() -> bool: return not session.party.is_empty() and session.party.leader == session.party.you

func fail(text := FriendCalls.FAILED, who := {}) -> bool:
	if who: session.chat.add_about(who, text, "error")
	else: session.chat.fail(text)
	return false

# What asking someone at the camp to join the party is called, or "" if that's still to be done
func party_ask(player: String) -> String:
	var is_them := func(one: Dictionary) -> bool: return one.player == player
	if session.party.get("members", []).any(is_them): return "In your party"
	return "Invited" if session.party.get("waiting", []).any(is_them) else ""

# Whether someone at the camp, or a friend by the id of the friendship, is in the player's party
func has_member(id: String) -> bool:
	var ids := others().map(func(one: Dictionary) -> String: return one.id)
	return others().any(func(one: Dictionary) -> bool: return one.player == id) or session.friends.get("friends", []).any(func(one: Dictionary) -> bool: return one.id == id and one.get("member") in ids)

# Where someone in the party is, in words
static func where_is(member: Dictionary) -> String:
	if not member.isOnline: return "Away for a moment"
	if member.inMenu: return "In the menu"
	if member.player: return "Here with you"
	# A private one, or they don't want it seen
	return "At " + member.camp.name if member.camp else "At another camp"

# Invites someone at the camp, or a friend by the id of the friendship
func invite(id: String, called: String, look: Variant = null) -> bool:
	var who := session.chat.who_is(id, called, look)
	if session.ghost.hidden: return fail("You can't invite anyone to your party while nobody can see you")
	if session.friend_calls.relation_to(id) == "blocked": return fail(BLOCKED, who)
	var result: String = (await send("POST", ADDRESS + "/invites", { who = id })).get("result", "")
	if result == "invited":
		session.chat.add_about(who, "You invited {name} to your party")
		return true
	var problems := {
		already = "{name} is in your party already" if has_member(id) else "{name} hasn't answered yet",
		full = "There is no room for more in your party",
		gone = "{name} isn't there right now",
		closed = "{name} doesn't take invites to parties",
	}
	return fail(problems[result], who) if problems.has(result) else fail()

func joined(who: Dictionary, answer: Dictionary) -> bool:
	var result: String = answer.get("result", "")
	if result == "joined":
		session.chat.add_about(who, "You joined the party of {name}")
		# As the others hear it
		session.sound_wanted.emit(&"friendly", 1.0)
		return true
	if not result: return fail()
	return fail("There is no room in that party anymore" if result == "full" else "{name} isn't in a party you can join", who)

# A public one, or one that the player is invited to, by the party's id
func join(id: String, called: String, look: Variant = null) -> bool:
	var who := session.chat.who_is(id, called, look)
	return joined(who, await send("PUT", "%s/%s" % [PARTIES, id]))

# The one that someone at the camp or a friend is in. An invitation goes by its party instead.
func join_party_of(id: String, called: String) -> bool:
	if session.party_invites.any(func(one: Dictionary) -> bool: return one.id == id): return await join(id, called)
	var who := session.chat.who_is(id, called)
	if session.ghost.hidden: return fail("You can't join anyone's party while nobody can see you")
	if session.friend_calls.relation_to(id) == "blocked": return fail(BLOCKED, who)
	if has_member(id): return fail("You are in a party with {name} already", who)
	return joined(who, await send("POST", PARTIES, { who = id }))

# Those that anyone can join, or null if they can't be read
func read_public() -> Variant: return (await send("GET", PARTIES)).get("parties")

func change(method: String, path := "", body: Variant = null) -> bool:
	return await session.api.change(method, ADDRESS + path, body, session.api.as_guest()) or fail()

func create() -> bool:
	if session.party: return fail("You are in a party already")
	var worked := await change("POST")
	if worked: session.chat.add_line("", "You started a party. /party invite @name asks someone to join")
	return worked

# By the party's id
func decline(id: String) -> bool: return await change("DELETE", "/invites/" + id)

func leave() -> bool:
	var worked := await change("DELETE")
	if worked: tell_left()
	return worked
func tell_left() -> void: session.chat.add_line("", "You left the party")

# Blocking someone in the party ends being in it together, by the id they are known by. Only its leader stays, and they go.
func leaves_by_blocking(id: String) -> bool: return has_member(id) and not is_leader()

# Whether the player goes where the leader goes
func set_comes_along(on: bool) -> bool: return await change("PUT", "", { comesAlong = on })

# Only the leader can do these. The ids are those of the members.
func set_public(on: bool) -> bool: return await change("PUT", "", { isPublic = on })
func end() -> bool: return await change("POST", "/end")
func remove(id: String) -> bool: return await change("DELETE", "/members/" + id)
func promote(id: String) -> bool: return await change("POST", "/members/%s/promote" % id)
func call_all() -> bool:
	if session.ghost.hidden: return fail("You can't bring your party while nobody can see you")
	var worked := await change("POST", "/call")
	if worked: session.chat.add_line("", "You called your party to this camp")
	return worked

# The server only keeps parties until it's started anew. Nobody else could tell whoever comes back after that where theirs is.
func keep_track(event: Dictionary) -> void:
	var its_run: String = event.get("run", "")
	if run and its_run and its_run != run and not event.party: session.chat.add_line("", "Your party ended, as the server was started anew")
	run = its_run if event.party else ""

# Goes to the camp where the leader is, or says why not. Whoever leads without being seen is just somewhere else.
func go_to_leader() -> void:
	if is_leader():
		fail("You lead the party. At a camp, /party warp brings the others to you")
		return
	var leader: Dictionary = others().filter(func(one: Dictionary) -> bool: return one.id == session.party.leader)[0]
	var who := session.chat.who_is(leader.id, leader.name, leader.look)
	if not leader.isOnline: fail("{name} is away for a moment", who)
	elif leader.inMenu: fail("{name} is in the menu, and not at a camp", who)
	elif leader.player: session.chat.add_about(who, "{name} is here with you already")
	# The server says no more about it than for the list of the party
	elif not leader.camp: fail("{name} is at another camp. They can bring you there with /party warp", who)
	elif session.is_moving or session.phase == "joining": fail("You're on your way to a camp already")
	else: session.follow({ name = leader.name, look = leader.look, camp = leader.camp }, session.is_in_menu())

# Tells in the chat what happened
func hear(news: Dictionary) -> void:
	var in_menu := session.is_in_menu()
	# There's something to press for it on the screen, but for those who are in a party already
	var answer := ". Answer under Party" if in_menu else ". Answer in the list of players" if session.party else ""
	var lines := {
		invited = "{name} invites you to their party" + answer,
		joined = "{name} joined the party",
		left = "{name} left the party",
		declined = "{name} doesn't want to join the party right now",
		removed = "You aren't in the party anymore",
		promoted = "You lead the party now" if is_leader() else "{name} leads the party now",
		called = "{name} wants everyone at %s. Go there with /party go or under %sParty" % [news.get("camp"), "" if in_menu else "Menu > "],
		public = "Anyone can join the party now",
		private = "The party is only for those with an invite now",
		ended = "{name} ended the party",
	}
	if lines.has(news.kind): session.chat.add_about(session.chat.who_is("", news.name, news.look), lines[news.kind])
