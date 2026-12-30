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

func mounted() -> void:
	watch(&"privacy")
	watch_screen()
	watch_settings()

# Guests have nothing to do with anyone for longer than they play, other than at Discord
static func has_any() -> bool: return not UiState.the.privacy.is_empty() or Ui.game.has_discord()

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
		Rows.button_row("Download your data", about, SettingsPage.small_button(&"download", "Download", _download, { &"least": BUTTON, &"is_off": _is_busy })),
		Rows.inset(People.sure(AccountPage.delete_question(), &"trash-2", "Delete", _delete, _set_deleting.bind(false))) if _is_deleting else
		Rows.button_row("Delete your account", "Your camp and your friends are gone then, too.", H.button("Delete", &"Danger", _set_deleting.bind(true), { &"icon": &"trash-2", &"least": BUTTON, &"size_flags_vertical": H.MIDDLE })),
	])

func _senders(label: String, name: String, about: String) -> Dictionary:
	return Rows.pick_row(label, { everyone = "Everyone", friends = "Friends", nobody = "Nobody" }, Privacy.SENDERS, UiState.the.privacy[name], func(picked: String) -> void: _change({ name: picked }), about)

func _switch(label: String, name: String, about: String) -> Dictionary:
	return Rows.switch_row(label, UiState.the.privacy[name], func(on: bool) -> void: _change({ name: on }), about)

# What their Discord app shows of them, and Steam in its version, which is up to this device
static func _discord() -> Dictionary:
	var is_off: bool = not Settings.of(&"discord")
	var hides_camp: bool = is_off or not Settings.of(&"discord_camp")
	var has_no_button: bool = hides_camp or not Settings.of(&"discord_join")
	var is_on_steam := Ui.game.is_on_steam()
	var about := "Discord shows this in your profile while it runs on this computer."
	if is_on_steam: about = "Discord shows this in your profile, and Steam to your friends. Steam always shows that you play Pawfire, unless you change that there."
	if UiState.the.privacy: about += " The camp stays hidden if your friends can't see where you are."
	return Rows.group("Your Discord and Steam status" if is_on_steam else "Your Discord status", [
		SettingsPage.switch("Show that you play Pawfire", &"discord"),
		SettingsPage.switch("Show your animal", &"discord_animal", "Only at Discord." if is_on_steam else "", is_off),
		SettingsPage.switch("Show the camp", &"discord_camp", "What it's called and how many are there. The names of invite-only camps stay secret.", is_off),
		SettingsPage.switch("Show what you're doing", &"discord_doing", "Such as fishing, or that you're by the lighthouse.", hides_camp),
		SettingsPage.switch("Button to join you", &"discord_join", "At camps that everyone can come to. Only others see it, never you.", hides_camp),
		SettingsPage.switch("Also at your own invite-only camp", &"discord_own", "Everyone who sees your status can come then, and knows its name.", has_no_button),
	], { &"about": SettingsPage.note(about) })

func _reset() -> Dictionary:
	var privacy := UiState.the.privacy
	var is_usual := privacy.keys().all(func(name: String) -> bool: return privacy[name] == Privacy.DEFAULT_PRIVACY[name])
	return H.view(ResetRow, {
		&"page": "Privacy", &"values": { &"account": privacy, &"device": Settings.page_of(&"privacy", Settings.the.values) },
		&"is_usual": is_usual and Settings.is_usual(&"privacy"),
		&"reset": _set_all.bind({ &"account": Privacy.DEFAULT_PRIVACY, &"device": Settings.page_of(&"privacy", Settings.usual) }), &"undo": _set_all,
	})

func _set_all(values: Dictionary) -> void:
	Settings.change(values.device)
	if UiState.the.privacy: _change(values.account)

func render() -> Variant:
	var privacy := UiState.the.privacy
	var discord: Variant = _discord() if Ui.game.has_discord() else null
	if not privacy: return H.column([discord, _reset()], 24) if discord else null
	return H.column([
		Rows.group("", [
			Rows.pick_row("What friends see", { camp = "Where I am", online = "I'm online", nothing = "Nothing" }, Privacy.SEEN, privacy.seen, func(picked: String) -> void: _change({ seen = picked })),
			_senders("Who can whisper to you", "whispers", "Whispers are messages that only the two of you see."),
			_senders("Who can invite you to a party", "partyInvites", "In a party you play and talk together, wherever you are."),
			_switch("Friend requests", "friendRequests", "Other players can ask to be your friend."),
			_switch("Invites to camps", "campInvites", "Friends can invite you to the camp they are at."),
		], { &"about": SettingsPage.note("Players at the same camp always see you, and so do friends you invite there. For your party it's the same as for friends, but they always see that you're online.") }),
		discord,
		_own_data(),
		_reset(),
		H.text(ChatTalk.FAILED, &"Problem") if _has_failed else null,
	], 24)
