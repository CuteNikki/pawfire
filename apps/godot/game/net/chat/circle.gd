class_name Circle
# Those the player has something to do with, wherever they are, which is whom a typed command can be about.
#
# Someone is { id, name, friend: the id of the friendship, for writing to them wherever they go, if they are a friend, member: their
# id in the player's party, if they are in it }.
# A circle is:
#   here: the others at the camp
#   friends, asking, blocked
#   elsewhere: friends who are somewhere else
#   invites: those who want the player in their party
#   party: the others in it
#   role: what the player is in their party, "leader", "member" or nothing
#   staff: whether they look after the whole game, "moderator", "developer" or nothing
#   owns: whether the camp they are at is theirs
#   isPublic: whether anyone can join their party
#   inMenu: whether they aren't at a camp yet
#   last: who whispered to them last
#   isPrivate: whether what they write is only for someone, or for the party
#   meant: whom they picked for the line they write, as others may have the same name. Without an id, it isn't clear yet which one.
#   seen: whom they could pick while they wrote it, as some of them may have left

const NOBODY := { here = [], friends = [], asking = [], blocked = [], elsewhere = [], invites = [], party = [], role = "", staff = "", owns = false, isPublic = false, inMenu = false, isPrivate = false, last = {}, meant = {}, seen = [] }

# What someone goes by: at the camp, as a friend, or in a list of the server's
static func ids_of(one: Dictionary) -> Array: return [one.get("id"), one.get("player"), one.get("friend"), one.get("member")].filter(func(id: Variant) -> bool: return id != null and id != "")

# Whether it's the same person, who may be here in one list and a friend or someone who asks in the other
static func same_person(one: Dictionary, other: Dictionary) -> bool: return ids_of(one).any(func(id: String) -> bool: return id in ids_of(other))

# Those listed, and then whoever else is around. Older servers don't say who they are at the camp, only their names.
static func and_around(listed: Array, around: Array) -> Array:
	return listed + around.filter(func(one: Dictionary) -> bool: return not listed.any(func(other: Dictionary) -> bool: return same_person(one, other) or not other.has("player") and one.name == other.name))

# Those whose names begin like that. Whoever is called exactly that comes before those whose names go on.
static func named(part: String, people: Array) -> Array:
	var lower := part.to_lower()
	var found := people.filter(func(one: Dictionary) -> bool: return one.name.to_lower().begins_with(lower))
	var is_whole := func(one: Dictionary) -> bool: return one.name.to_lower() == lower
	return found.filter(is_whole) + found.filter(func(one: Dictionary) -> bool: return not is_whole.call(one))
