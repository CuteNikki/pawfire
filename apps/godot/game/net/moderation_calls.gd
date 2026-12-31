class_name ModerationCalls
extends RefCounted
# Reporting someone, and what those who look after the whole game can do. What owners and camp
# moderators do at a camp is in CampTeamCalls. All of these can be awaited.

const ADDRESS := "/api/moderation"

const REASON_NAMES := { insults = "Insults", harassment = "Bullying", spam = "Spam", voice = "Voice chat", name = "Bad name", cheating = "Cheating", other = "Other" }
const MEASURE_NAMES := { warn = "Warning", kick = "Kick", chat = "Chat ban", voice = "Voice ban", game = "Ban" }
const DONE := {
	warn = "You warned {name}",
	kick = "You sent {name} out",
	chat = "{name} can't write anymore",
	voice = "{name} can't talk anymore",
	game = "{name} is banned",
}
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var session: Session

func _init(its_session: Session) -> void: session = its_session

# A moment on the calendar's clock, such as Dec 27, 2026, 5:04 PM
static func moment_of(at: float) -> String:
	var date := CampTime.local_date(at)
	var hour: int = (date.hour + 11) % 12 + 1
	return "%s %d, %d, %d:%02d %s" % [MONTHS[date.month - 1], date.day, date.year, hour, date.minute, "PM" if date.hour > 11 else "AM"]

# Since when someone has their account, to tell them from others who are called the same
static func describe_since(at: float) -> String: return "Account since " + moment_of(at)

static func describe_until(until: Variant) -> String: return "for good" if until == null else "until " + moment_of(until)

static func because(reason: String, note: String) -> String:
	if reason == "other": return " Reason: " + note if note else ""
	return " Reason: " + REASON_NAMES[reason] + (", " + note if note else "")

# What was done about the player, in words to them
static func describe_measure(measure: String, until: Variant, lifted: bool, reason: String, note: String) -> String:
	if lifted: return "You can write again" if measure == "chat" else "You can talk again"
	var what := {
		warn = "A game moderator warns you.",
		kick = "A game moderator sent you out. You can come back, if you leave the others in peace.",
		chat = "You can't write %s." % describe_until(until),
		voice = "You can't talk %s." % describe_until(until),
		game = "You can't play %s." % describe_until(until),
	}
	return what[measure] + because(reason, note)

static func describe_event(event: Dictionary) -> String:
	return describe_measure(event.measure, event.until, event.lifted, event.reason, event.note)

# Says that the player can't write ("chat") or talk ("voice"), if that's so
func is_barred(from: String) -> bool:
	var bar: Variant = session.bars.get(from)
	if not bar: return false
	session.chat.fail(describe_measure(from, bar.until, false, bar.reason, bar.note))
	return true

# Everything there is to know for those who look after the game, see Moderation. Empty if that didn't work.
func read() -> Dictionary:
	var answer := await session.api.send("GET", ADDRESS)
	if answer: session.update({ reports = answer.reports.size() })
	return answer

# Does something about someone who plays, or whom a report is about, and tells in the chat how it went. `target` is { player } or
# { report }, and `asked` { measure, reason, note, hours: one of Moderation.BAN_HOURS, only for bans }.
# `look` is that of whoever is nowhere to be seen, for their face next to it.
func take_measure(target: Dictionary, called: String, asked: Dictionary, look: Variant = null) -> bool:
	var who := session.chat.who_is(target.get("player", ""), called, look)
	var answer := await session.api.send("POST", ADDRESS + "/measures", target.merged(asked).merged({ hours = null }))
	if answer.get("result") == "done":
		session.chat.add_about(who, DONE[asked.measure])
		return true
	var problems := {
		gone = "{name} can't be found anymore" if Moderation.is_ban(asked.measure) else "{name} isn't playing anymore",
		staff = "{name} looks after the game too",
		guest = "{name} plays without an account, so nobody hears them",
	}
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")
	return false

func lift_measure(id: String) -> bool: return await session.api.change("DELETE", "%s/measures/%s" % [ADDRESS, id])
func close_report(id: String) -> bool: return await session.api.change("DELETE", "%s/reports/%s" % [ADDRESS, id])

# What someone said around a report, as the bytes of a sound file. Empty if that's gone, or didn't work.
func read_report_sound(id: String) -> PackedByteArray:
	var answer := await session.api.ask("GET", "%s/reports/%s/sound" % [ADDRESS, id])
	return answer.bytes if Api.is_fine(answer) else PackedByteArray()

# Has someone look after the whole game, once a developer has typed their name. The server tells everyone who does so.
func pick_game_moderator(player: String, called: String, typed: String) -> void:
	var who := session.chat.who_is(player, called)
	var answer := await session.api.send("POST", ADDRESS + "/game-moderators", { player = player, name = typed })
	if answer.get("result") == "done": return
	var problems := {
		gone = "{name} isn't playing anymore",
		guest = "{name} needs an account for that",
		name = "That isn't {name}'s name",
		forbidden = "Only developers can do that",
	}
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")

func drop_game_moderator(id: String) -> bool: return await session.api.change("DELETE", "%s/game-moderators/%s" % [ADDRESS, id])

# What those who look after the game did, from the last one on or before another one, see Moderation. Only of a kind, and with a name
# in it, unless they are empty. Empty if that didn't work.
func read_history(kind := "", called := "", before := "") -> Dictionary:
	var asked: Array[String] = []
	for one: Array in [["kind", kind], ["name", called], ["before", before]]: if one[1]: asked.append("%s=%s" % [one[0], one[1].uri_encode()])
	return await session.api.send("GET", ADDRESS + "/history" + ("?" + "&".join(asked) if asked else ""))

# Tells those who look after the game about someone
func report(player: String, called: String, reason: String, note: String) -> void:
	var who := session.chat.who_is(player, called)
	var answer := await session.api.send("POST", "/api/reports", { player = player, reason = reason, note = note }, session.api.as_guest())
	if answer.get("result") == "done":
		# Whoever looks after the game can't be blocked, and only those with an account can block anyone
		var may_block: bool = session.account == "signed-in" and session.players.get(player, {}).get("role") == null and session.friend_calls.relation_to(player) != "blocked"
		session.chat.add_about(who, "Thank you, a game moderator will look at what {name} did" + (". You can also block them" if may_block else ""))
		return
	var problems := { gone = "{name} isn't here anymore", often = "You have just reported {name}" }
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")
