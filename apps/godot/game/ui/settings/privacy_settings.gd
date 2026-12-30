class_name PrivacySettings
extends UiView
# What others see of the player and can ask them, wherever they are signed in

# Both buttons are as wide
const BUTTON := Vector2(104, 32)

var _has_failed := false
var _is_deleting := false
var _is_busy := false
# The file with everything about them, once it's there
var _saved := ""

func mounted() -> void: watch(&"privacy")

func put_away() -> void:
	_has_failed = false
	_is_deleting = false
	_saved = ""

func _change(changes: Dictionary) -> void:
	_has_failed = false
	_has_failed = not await Ui.game.change_privacy(changes)
	rerender()

func _download() -> void:
	_has_failed = false
	_is_busy = true
	rerender()
	_saved = await Ui.game.download_data()
	_is_busy = false
	_has_failed = not _saved
	if _saved == SavedFile.CANCELED: _saved = ""
	rerender()

func _set_deleting(on: bool) -> void:
	_is_deleting = on
	rerender()

func _delete() -> void:
	_has_failed = false
	_set_deleting(false)
	_has_failed = not await Ui.game.delete_account()
	rerender()

# What's stored about them, to have it or to be rid of it
func _own_data() -> Dictionary:
	var about := "What's stored about you, as a JSON file."
	if _saved and not OS.has_feature("web"): about = "Saved as %s" % _saved
	return Rows.group("Your data", [
		Rows.button_row("Download your data", about, SettingsPage.small_button("Download", _download, { &"least": BUTTON, &"is_off": _is_busy })),
		Rows.inset(People.sure(AccountPage.delete_question(), "Delete", _delete, _set_deleting.bind(false))) if _is_deleting else
		Rows.button_row("Delete your account", "Your camp and your friends are gone then, too.", H.button("Delete", &"Danger", _set_deleting.bind(true), { &"least": BUTTON, &"size_flags_vertical": H.MIDDLE })),
	])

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
		_own_data(),
		H.view(ResetRow, { &"page": "Privacy", &"values": privacy, &"is_usual": Privacy.DEFAULT_PRIVACY.keys().all(func(name: String) -> bool: return privacy[name] == Privacy.DEFAULT_PRIVACY[name]), &"reset": _change.bind(Privacy.DEFAULT_PRIVACY), &"undo": _change }),
		H.text(ChatTalk.FAILED, &"Problem") if _has_failed else null,
	], 24)
