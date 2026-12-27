class_name MenuLists
# What the two lists of the menu have in common: the entries for the player's own things, and what's known about them

# How often friends are read again, in seconds. News about them only come by themselves while playing.
const REFRESH := 5.0

static func _friend_status() -> String:
	var state := UiState.the
	if not state.is_signed_in(): return "Play together"
	if not state.friends: return ""
	var asking: int = state.friends.asking.size()
	if asking: return MenuEntries.count(asking, "player wants", "players want") + " to be friends"
	var all: Array = state.friends.friends
	if not all: return "None yet"
	return "%d of %d online" % [all.filter(func(one: Dictionary) -> bool: return one.isOnline).size(), all.size()]

static func _party_status() -> String:
	var party := UiState.the.party
	if party:
		var led := "you lead"
		if party.leader != party.you: for one: Dictionary in party.members: if one.id == party.leader: led = "led by " + one.name
		return "%d of %d, %s" % [party.members.size(), Parties.PARTY_SIZE, led]
	var invites := UiState.the.party_invites.size()
	return MenuEntries.count(invites, "invitation") if invites else "Create or join one"

static func own(open: Callable) -> Array:
	var state := UiState.the
	var entry := func(page: StringName, icon: Variant, title: String, status: String, more := {}) -> Dictionary:
		return MenuEntries.entry(icon, title, status, open.bind(page), more.merged({ &"mark": page }))
	var found := Collection.FINDS.filter(func(find: String) -> bool: return state.catches.has(find)).size()
	var species: String = LookNames.SPECIES[state.look.species]
	return [
		entry.call(&"friends", &"users", "Friends", _friend_status(), { &"asks": state.friends and state.friends.asking.size() > 0 }) if state.account else null,
		entry.call(&"party", &"headset", "Party", _party_status(), { &"asks": state.party_invites.size() > 0 }) if state.account else null,
		entry.call(&"character", H.view(LookPicture, { &"look": state.look, &"side": 24 if Ui.is_small() else 40 }), "Character", "%s, %s" % [state.called(), species] if state.called() else species),
		entry.call(&"catches", &"fish", "Catches", "%d of %d found" % [found, Collection.FINDS.size()]),
		entry.call(&"settings", &"settings", "Settings", "Graphics and controls"),
	]

# Who they are signed in as
static func account(open: Callable) -> Dictionary:
	var person: String = UiState.the.person.get("name", "")
	return MenuEntries.footer_entry(H.view(PersonPicture, { &"side": 24 if Ui.is_small() else 32 }), "Sign in with Discord" if UiState.the.is_guest() else person if person else "Account", open.bind(&"account"), { &"mark": &"account" })

static func refresh() -> Array: return [H.every(REFRESH, Ui.game.read_camps), H.every(REFRESH, Ui.game.read_friends)]
