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
		# No button of a controller is left for these two
		MenuEntries.entry(&"message-circle", "Chat", "Write to others", _open_chat) if (state.has_pad or Ui.game.has_screen_keyboard()) and (not state.is_in_menu() or ChatButton.is_useful()) else null,
		MenuEntries.entry(&"camera", "Photo" if Ui.is_tiny() else "Photo mode", "Hide everything else", func() -> void: state.change({ &"is_photo": true })) if state.has_pad and not state.is_in_menu() else null,
		entry.call(&"character", LookPicture.of(state.look, 24 if Ui.is_small() else 40), "Character", "%s, %s" % [species, state.called()] if state.called() else species),
		entry.call(&"catches", &"fish", "Catches", "%d of %d found" % [found, Collection.FINDS.size()]),
		entry.call(&"settings", &"settings", "Settings", "Graphics and controls"),
	]

static func _open_chat() -> void:
	if not UiState.the.is_in_menu(): Ui.root.menu.close()
	Ui.root.chat.open()

# Only for those who look after the whole game
static func moderation(open: Callable) -> Variant:
	var state := UiState.the
	if not state.my_role(): return null
	return MenuEntries.entry(&"shield", "Game moderation", MenuEntries.count(state.reports, "open report") if state.reports else "Players, bans and tools", open.bind(&"moderation"), { &"mark": &"moderation", &"asks": state.reports > 0 })

# Who they are signed in as
static func account(open: Callable) -> Dictionary:
	var person := AccountPage.name_of()
	return MenuEntries.footer_entry(H.of(PersonPicture, { &"side": 24 if Ui.is_small() else 32 }), ("Sign in" if Ui.game.has_steam() else "Sign in with Discord") if UiState.the.is_guest() else person if person else "Account", open.bind(&"account"), { &"mark": &"account" })

static func quit() -> Variant: return MenuEntries.footer_entry(&"power", "Quit the game", Ui.game.quit) if WindowMode.can_change() else null

# At the end of the menu that the game opens with, on one line
static func account_and_quit(open: Callable) -> Variant:
	const QUIT_WIDE := 104
	var there := UiState.the.account != &""
	if not WindowMode.can_change(): return account(open) if there else null
	if not there: return quit()
	return H.row([account(open), H.button("Quit", &"FooterEntry", Ui.game.quit, { &"icon": &"power", &"least": Vector2(QUIT_WIDE, 44) })], 4, { &"size_flags_horizontal": H.FILL })

static func refresh() -> Array: return [H.every(REFRESH, Ui.game.read_camps), H.every(REFRESH, Ui.game.read_friends)]
