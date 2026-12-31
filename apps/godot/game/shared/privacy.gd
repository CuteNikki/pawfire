class_name Privacy
# packages/shared/src/people/privacy.ts: what others can see of someone and ask of them, as { seen, whispers, partyInvites,
# friendRequests, campInvites }

# What friends and those in the same party get to see: the camp someone is at, only that they are online, or nothing. Those at
# the same camp always see them, and so do those they have invited there.
const SEEN: Array[String] = ["camp", "online", "nothing"]
# From whom someone wants something
const SENDERS: Array[String] = ["everyone", "friends", "nobody"]
const DEFAULT_PRIVACY := { seen = "camp", whispers = "everyone", partyInvites = "everyone", friendRequests = true, campInvites = true }

# Only what is part of it, and makes sense
static func parse_privacy_changes(value: Variant) -> Dictionary:
	var changes := {}
	if not value is Dictionary: return changes
	if Checked.one_of(value.get("seen"), SEEN) != null: changes.seen = value.seen
	for from: String in ["whispers", "partyInvites"]: if Checked.one_of(value.get(from), SENDERS) != null: changes[from] = value[from]
	for switch: String in ["friendRequests", "campInvites"]: if value.get(switch) is bool: changes[switch] = value[switch]
	return changes

# What was saved, which may be from before there was all of it
static func parse_privacy(value: Variant) -> Dictionary: return DEFAULT_PRIVACY.merged(parse_privacy_changes(value), true)
