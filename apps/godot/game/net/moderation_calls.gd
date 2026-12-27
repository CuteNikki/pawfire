class_name ModerationCalls
extends RefCounted
# apps/game/src/moderation.ts: reporting someone, looking after a camp of one's own, and what those who look after the game can
# do. All of these can be awaited.

const ADDRESS := "/api/moderation"
const KEPT_OUT := "/api/camps/mine/kept-out"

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

static func describe_until(until: Variant) -> String: return "for good" if until == null else "until " + moment_of(until)

static func because(reason: String, note: String) -> String:
	if reason == "other": return " Reason: " + note if note else ""
	return " Reason: " + REASON_NAMES[reason] + (", " + note if note else "")

# What was done about the player, in words to them
static func describe_measure(measure: String, until: Variant, lifted: bool, reason: String, note: String) -> String:
	if lifted: return "You can write again" if measure == "chat" else "You can talk again"
	var what := {
		warn = "A moderator warns you.",
		kick = "A moderator sent you out. You can come back, if you leave the others in peace.",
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
func take_measure(target: Dictionary, called: String, asked: Dictionary) -> bool:
	var who := session.chat.who_is(target.get("player", ""), called)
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

# Has someone help to look after the game
func appoint(player: String, called: String) -> void:
	var who := session.chat.who_is(player, called)
	var answer := await session.api.send("POST", ADDRESS + "/moderators", { player = player })
	if answer.get("result") == "done": session.chat.add_about(who, "{name} is a moderator now")
	else: session.chat.add_about(who, "{name} needs an account for that" if answer else FriendCalls.FAILED, "error")

func dismiss(id: String) -> bool: return await session.api.change("DELETE", "%s/moderators/%s" % [ADDRESS, id])

# Tells those who look after the game about someone
func report(player: String, called: String, reason: String, note: String) -> void:
	var who := session.chat.who_is(player, called)
	var answer := await session.api.send("POST", "/api/reports", { player = player, reason = reason, note = note }, session.api.as_guest())
	if answer.get("result") == "done":
		session.chat.add_about(who, "Thank you, a moderator will look at what {name} did. You can also block them")
		return
	var problems := { gone = "{name} isn't here anymore", often = "You have just reported {name}" }
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")

# Sends someone out of the player's own camp, and maybe keeps them out
func send_out(player: String, called: String, stays: bool) -> void:
	var who := session.chat.who_is(player, called)
	var answer := await session.api.send("POST", KEPT_OUT, { player = player, stays = stays })
	if answer.get("result") == "done":
		session.chat.add_about(who, "{name} can't come to your camp anymore" if stays else "You sent {name} out")
		return
	var problems := { gone = "{name} isn't here anymore", staff = "{name} looks after the game, and can stay" }
	session.chat.add_about(who, problems.get(answer.get("result"), FriendCalls.FAILED), "error")

# Everyone who can't come to the player's camp. Null if that didn't work.
func read_kept_out() -> Variant: return (await session.api.send("GET", KEPT_OUT)).get("keptOut")
func let_in(id: String) -> bool: return await session.api.change("DELETE", "%s/%s" % [KEPT_OUT, id])
