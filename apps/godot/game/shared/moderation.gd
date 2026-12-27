class_name Moderation
# packages/shared/src/moderation.ts: who looks after the whole game, and what they can do.
# Why something was done is { reason, note: in someone's own words, may be empty }. What someone can't do right now is that with
# `until`, in ms on the calendar's clock or null if it's for good, and `bars` has one of those for each of BANS that is on.
# What the server says to those who look after the game:
#   playing: [{ player: their id at the camp, name, look, role, isGuest, camp: { code, name }, bars }]
#   reports: [{ id, name, look, isGuest, reason, note, by, at, camp, lines: what they had written, player: their id or null,
#       before: how often something was done about them, sound: "soon", "there", "nothing" or null }]
#   measures: [{ id, measure, name, look, isGuest, reason, note, until, by, at, liftedBy, isOn }], the last ones first
#   moderators: [{ id, name, look }], only for developers
# Those who can't come to someone's camp are { id, name, look, isGuest }.

# Besides the owners of camps after theirs. The later ones can do more.
const ROLES: Array[String] = ["moderator", "developer"]
# What keeps someone from something for a while, or for good: writing, talking, or playing at all
const BANS: Array[String] = ["chat", "voice", "game"]
# Everything that can be done about someone, from the mildest on
const MEASURES: Array[String] = ["warn", "kick", "chat", "voice", "game"]
# How long a ban can last, in hours, or null for good
const BAN_HOURS: Array = [1, 24, 24 * 7, 24 * 30, null]
# What a report or a measure can be about
const REASONS: Array[String] = ["insults", "harassment", "spam", "voice", "name", "cheating", "other"]
const MAX_NOTE_LENGTH := 160

# Whether someone can do something about someone else: only about those below them. A role is null for everyone else.
static func outranks(role: Variant, other: Variant) -> bool: return role != null and ROLES.find(role) > (-1 if other == null else ROLES.find(other))

static func is_ban(measure: String) -> bool: return measure in BANS
