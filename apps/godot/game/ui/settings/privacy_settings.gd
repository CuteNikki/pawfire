class_name PrivacySettings
extends UiView
# What others see of the player and can ask them, wherever they are signed in

var _has_failed := false

func mounted() -> void: watch(&"privacy")

func _change(changes: Dictionary) -> void:
	_has_failed = false
	_has_failed = not await Ui.game.change_privacy(changes)
	rerender()

func _senders(label: String, name: String, about: String) -> Dictionary:
	return Rows.pick_row(label, { everyone = "Everyone", friends = "Friends", nobody = "Nobody" }, Privacy.SENDERS, UiState.the.privacy[name], func(picked: String) -> void: _change({ name: picked }), about)

func _switch(label: String, name: String, about: String) -> Dictionary:
	return Rows.switch_row(label, UiState.the.privacy[name], func(on: bool) -> void: _change({ name: on }), about)

func render() -> Variant:
	var privacy := UiState.the.privacy
	if not privacy: return null
	return H.column([
		Rows.group("", [
			Rows.pick_row("What friends see", { camp = "Where I am", online = "I'm online", nothing = "Nothing" }, Privacy.SEEN, privacy.seen, func(picked: String) -> void: _change({ seen = picked })),
			_senders("Who can whisper to you", "whispers", "Whispers are messages that only the two of you see."),
			_senders("Who can invite you to a party", "partyInvites", "In a party you play and talk together, wherever you are."),
			_switch("Friend requests", "friendRequests", "Other players can ask to be your friend."),
			_switch("Invites to camps", "campInvites", "Friends can invite you to the camp they are at."),
		], { &"about": SettingsPage.note("Players at the same camp always see you, and so do friends you invite there. For your party it's the same as for friends, but they always see that you're online.") }),
		H.view(ResetRow, { &"page": "Privacy", &"values": privacy, &"is_usual": Privacy.DEFAULT_PRIVACY.keys().all(func(name: String) -> bool: return privacy[name] == Privacy.DEFAULT_PRIVACY[name]), &"reset": _change.bind(Privacy.DEFAULT_PRIVACY), &"undo": _change }),
		H.text(ChatTalk.FAILED, &"Problem") if _has_failed else null,
	], 24)
