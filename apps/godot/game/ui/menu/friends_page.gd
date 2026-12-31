class_name FriendsPage
extends ActingView
# Who the player's friends are and where, and who wants to be one. Props: join(target), write()

func mounted() -> void:
	watch(&"friends", &"account", &"error", &"chat", &"phase")
	watch_screen()

func render() -> Variant:
	var state := UiState.the
	if not state.is_signed_in(): return UiScroll.around(AccountPage.sign_in_first("Sign in to add friends, see who is online and go to the same camp."))
	var refresh := H.every(MenuLists.REFRESH, Ui.game.read_friends)
	if not state.friends: return [H.panel(&"MutedBox", null, { &"custom_minimum_size": Vector2(0, 40), &"size_flags_vertical": 0 }), refresh]
	var friends: Array = state.friends.friends
	var online := friends.filter(func(one: Dictionary) -> bool: return one.isOnline).size()
	return [UiScroll.around([
		problem(),
		People.section("Want to be friends", state.friends.asking.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, H.view(AskingRow, { &"one": one, &"run": run })))),
		People.section("%d of %d online" % [online, friends.size()], friends.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, H.view(FriendRow, { &"friend": one, &"run": run, &"join": props.join, &"write": props.write })))) if friends \
			else H.text("No friends here yet. Walk up to someone at a camp and interact with them to ask, or find them in the list of players.", &"MutedLarge"),
		People.section("Asked", state.friends.asked.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, People.row(one, {
			&"status": "Hasn't answered yet",
			&"buttons": H.button("", &"IconButton", run.bind(Ui.game.drop_friend.bind(one.id)), { &"icon": &"x", &"tooltip_text": "Take it back", &"accessibility_name": "Don't ask %s anymore" % one.name, &"is_rash": true }),
		})))),
		People.section("Blocked", state.friends.blocked.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, People.row(one, {
			&"status": "Guest, for a day" if one.get("isGuest") else "", &"buttons": People.short(&"undo-2", "Unblock", run.bind(Ui.game.unblock.bind(one.id)), false, "Unblock " + one.name, true),
		})))),
	], 24), refresh]
