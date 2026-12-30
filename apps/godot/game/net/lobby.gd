class_name Lobby
extends RefCounted
# The line to the server from the menu that the game opens with, for the player's friends and party. Camps
# have one of their own. Those who haven't said who they are yet have none.

# How long a new name or look has to stay before the others see it, in ms, as finding one takes a few clicks
const SETTLED := 500.0
# Until it's tried again when the server can't be reached, in ms
const RETRY := 5000.0

var session: Session
var connection: Connection
# When to tell the server, or 0
var due_at := 0.0

func _init(its_session: Session) -> void: session = its_session

func called() -> String: return Texts.clean_text(session.my_name, Protocol.MAX_NAME_LENGTH)

func hello(_again := false) -> Dictionary:
	return { type = "menu", name = called(), look = session.look, browser = session.storage.read_browser(), program = not OS.has_feature("web") }

func update_in(wait: float) -> void: due_at = ServerClock.here() + wait

# Has the server know who is in the menu, for as long as someone is
func update() -> void:
	due_at = 0
	# Until they are at a camp, for the party not to lose sight of them in between
	if not session.account or not session.is_in_menu(): close()
	elif called():
		if connection: connection.send(hello())
		else: connect_to_server()

func connect_to_server() -> void:
	var line := session.new_line(hello)
	connection = line
	# By its number, as a line that knows itself would never be freed
	var id := line.get_instance_id()
	line.heard.connect(func(event: Dictionary, _arrived: float) -> void: if Session.is_line(connection, id): hear(event))
	line.sent_back.connect(session.accounts.be_sent_back)
	line.failed.connect(func(reason: String) -> void:
		if not Session.is_line(connection, id): return
		connection = null
		session.update({ party = {}, party_invites = [] })
		if reason == Connection.UNREACHABLE: update_in(RETRY))

func step(now: float) -> void:
	if due_at > 0 and now >= due_at: update()
	if connection: connection.step()

func hear(event: Dictionary) -> void:
	# Older games only show it like that
	if event.type == "party-chat" and not event.id: event = { type = "announcement", text = event.text, failed = true }
	match event.type:
		"follow": if session.phase == "menu": session.follow(event, true)
		"go": session.camp_calls.go(event)
		"party-chat", "friend-chat", "friend-missed", "bars", "announcement":
			session.sounds.play_for(event)
			session.updates.apply(event)
		# Whoever can't play hears that once they try
		"measure": if event.measure != "game":
			session.sounds.play_for(event)
			session.chat.add_line("", ModerationCalls.describe_event(event), "news" if event.lifted else "error")
		"friends":
			session.sounds.play_for(event)
			session.friend_calls.hear(event.news)
		"party":
			session.sounds.play_for(event)
			session.updates.apply(event)
			session.hear_from_party(event)

func close() -> void:
	due_at = 0
	if connection: connection.close()
	connection = null
