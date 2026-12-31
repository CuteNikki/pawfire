class_name WhoIsWho
# Tells those apart who have the same name, by what the server knows about them. Nothing of it can be written by anyone, so nobody looks
# like a friend only for being called the same.

# Up to how far away someone is right next to the player, in metres, how long a step is, and from how many steps on they are rounded
const NEXT_TO := 2.0
const STEP := 0.75
const MANY := 20
const ROUNDED := 5
# How often it's looked at again how far away they are, in seconds
const AGAIN := 1.0

static func _same(one: String, other: String) -> bool: return one.to_lower() == other.to_lower()

# Whether several of them have the name of one of them
static func is_shared(name: String, names: Array) -> bool: return names.filter(_same.bind(name)).size() > 1

# Whether they only have the name of a friend, who may not even be online
static func is_like_friend(one: Dictionary) -> bool:
	var known := _known(one)
	var name: String = UiState.the.players.get(known.id, one).get("name", "")
	return not known.friend and UiState.the.friends.get("friends", []).any(func(friend: Dictionary) -> bool: return _same(friend.name, name))

# Whether anyone else who can be written to is called the same, or any friend
static func has_double(one: Dictionary) -> bool:
	var known := ChatTalk.circle()
	return (known.here + known.friends).any(func(other: Dictionary) -> bool: return _same(other.name, one.name) and not Circle.same_person(other, one)) or _same(UiState.the.players.get(UiState.the.you, {}).get("name", ""), one.name)

# Someone as they are known, by any id they go by: { id: at the camp, or "", friend, member }
static func _known(one: Dictionary) -> Dictionary:
	var state := UiState.the
	var by := func(all: Array) -> Dictionary:
		for other: Dictionary in all: if Circle.same_person(one, other): return other
		return {}
	var friend: Dictionary = by.call(state.friends.get("friends", []))
	var member: Dictionary = by.call(state.party_others())
	var ids: Array = Circle.ids_of(one) + [friend.get("player"), member.get("player")]
	var here := ids.filter(func(id: Variant) -> bool: return id is String and state.players.has(id))
	return { id = here[0] if here else "", friend = friend, member = member }

# Their id at the camp, or "" if they are somewhere else
static func id_here(one: Dictionary) -> String: return _known(one).id

# What the player has to do with them, what they look after if there are no signs for that already, and where they are. How far away they are
# can be somewhere else, where there may be no room for all of it: see `how_far`.
static func words(one: Dictionary, has_signs := false, has_way := true) -> String:
	var known := _known(one)
	var parts := PackedStringArray()
	if known.friend: parts.append("Friend")
	elif is_like_friend(one): parts.append("Not your friend")
	if known.member: parts.append("in your party")
	var there: Dictionary = UiState.the.players.get(known.id, {})
	if there:
		if there.get("role") and not has_signs: parts.append(People.ROLES[there.role].called)
		if there.get("isOwner") and not has_signs: parts.append("owns this camp")
		if there.get("isCampModerator") and not has_signs: parts.append("camp moderator")
		if has_way: parts.append(_how_far(known.id))
	elif known.friend: parts.append(Status.of_friend(known.friend))
	elif known.member: parts.append(Status.of_member(known.member))
	var all := ", ".join(Array(parts).filter(func(part: String) -> bool: return part != "").map(func(part: String) -> String: return part.left(1).to_lower() + part.substr(1)))
	return _begun(all)

static func _begun(words: String) -> String: return words.left(1).to_upper() + words.substr(1)

# How far away someone at the camp is, or ""
static func how_far(one: Dictionary) -> String: return _begun(_how_far(id_here(one)))

static func _how_far(id: String) -> String:
	var there := Ui.game.whereabouts()
	if not there or not there.others.has(id): return ""
	var far := Exact.hypot(there.others[id].x - there.you.x, there.others[id].z - there.you.z)
	if far <= NEXT_TO: return "right next to you"
	var steps := roundi(far / STEP)
	return "%d steps away" % (steps if steps < MANY else snappedi(steps, ROUNDED))

# The icon for the first of that. Nothing for those the player has nothing to do with, unless they could be taken for a friend.
static func sign_of(one: Dictionary) -> StringName:
	var known := _known(one)
	var there: Dictionary = UiState.the.players.get(known.id, {})
	if known.friend: return &"users"
	if known.member: return &"headset"
	if there.get("role"): return People.ROLES[there.role].icon
	return &"crown" if there.get("isOwner") else &"tent" if there.get("isCampModerator") else &"circle-question-mark" if is_like_friend(one) else &""

# Which of those with the same name comes first: friends, then those in the party
static func _closeness(one: Dictionary) -> int:
	var known := _known(one)
	return 0 if known.friend else 1 if known.member else 2

# The same list, in which friends and then those in the party are the first of all who have their name. Everyone else stays where they are.
static func friends_first(found: Array) -> Array:
	var names := found.map(func(one: Dictionary) -> String: return one.name.to_lower())
	if not names.any(func(name: String) -> bool: return names.count(name) > 1): return found
	var sorted := found.duplicate()
	for name: String in names:
		var places := range(names.size()).filter(func(i: int) -> bool: return names[i] == name)
		var those := places.map(func(i: int) -> Dictionary: return found[i])
		for close in 3: for one: Dictionary in those.filter(func(one: Dictionary) -> bool: return _closeness(one) == close): sorted[places.pop_front()] = one
	return sorted
