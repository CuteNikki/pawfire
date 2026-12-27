class_name CampTeamCalls
extends RefCounted
# apps/game/src/camp-team.ts: what the owner of a camp and the camp moderators they picked can do there, and what was done. All of
# these can be awaited. `camp` is OWN, or the code of the camp that the player helps with.

const OWN := "mine"

var session: Session

func _init(its_session: Session) -> void: session = its_session

static func _at(camp: String, what: String) -> String: return "/api/camps/%s/%s" % [camp, what]

# The camp they are at, which they look after
func here() -> String:
	var code: Variant = session.camp.about.code if session.camp else null
	return code if code and session.camp_rank() != CampTeam.OWNER else OWN
func _name_here() -> String: return session.camp.about.name if session.camp else "your camp"

# Sends someone out of the camp they are at, and maybe keeps them out
func send_out(player: String, called: String, stays: bool) -> void:
	var who := session.chat.who_is(player, called)
	var camp := _name_here()
	var answer := await session.api.send("POST", _at(here(), "kept-out"), { player = player, stays = stays })
	if answer.get("result") == "done":
		session.chat.add_about(who, "{name} can't come to %s anymore" % camp if stays else "You sent {name} out")
		return
	var problems := { gone = "{name} isn't here anymore", staff = "{name} looks after the game, and can stay", team = "{name} looks after this camp too" }
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")

# Everyone who can't come to a camp. Null if that didn't work.
func read_kept_out(camp: String) -> Variant: return (await session.api.send("GET", _at(camp, "kept-out"))).get("keptOut")
func let_in(camp: String, id: String) -> bool: return await session.api.change("DELETE", _at(camp, "kept-out/" + id))

# Has someone who is there help with the player's camp, and with no other
func pick(player: String, called: String) -> void:
	var who := session.chat.who_is(player, called)
	var camp := _name_here()
	var answer := await session.api.send("POST", _at(OWN, "camp-moderators"), { player = player })
	if answer.get("result") == "done":
		session.chat.add_about(who, "{name} is a camp moderator of %s now" % camp)
		return
	var problems := {
		gone = "{name} isn't here anymore",
		guest = "{name} needs an account for that",
		full = "A camp can have %d camp moderators at most" % CampTeam.MOST,
	}
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")

# Does without someone, by their id on the list, or their id at the camp
func drop(id: String) -> bool: return await session.api.change("DELETE", _at(OWN, "camp-moderators/" + id))

# The same for someone who is there, and says so
func drop_here(player: String, called: String) -> void:
	var who := session.chat.who_is(player, called)
	var camp := _name_here()
	if await drop(player): session.chat.add_about(who, "{name} isn't a camp moderator of %s anymore" % camp)
	else: session.chat.add_about(who, FriendCalls.FAILED, "error")

# The player doesn't help with a camp anymore
func resign(camp: String) -> bool: return await session.api.change("DELETE", _at(camp, "camp-moderators/me"))

# Whom the owner has picked. Null if that didn't work.
func read(camp: String) -> Variant: return (await session.api.send("GET", _at(camp, "camp-moderators"))).get("campModerators")

# What happened at a camp, from the last on or before another one, see CampTeam. Empty if that didn't work.
func read_history(camp: String, before := "") -> Dictionary:
	return await session.api.send("GET", _at(camp, "history" + ("?before=" + before if before else "")))
