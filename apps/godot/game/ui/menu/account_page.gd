class_name AccountPage
extends UiView
# Signing in and out

var _is_deleting := false
var _is_busy := false
var _has_failed := false

func mounted() -> void: watch(&"account", &"person", &"connected", &"takes_steam")

static func delete_question() -> String:
	return "Delete your account? Your camp and your friends are gone then. Your characters and catches stay %s, but are gone from all other devices." % ("in this browser" if OS.has_feature("web") else "on this device")

func _run(action: Callable) -> void:
	_is_busy = true
	_has_failed = false
	rerender()
	var worked: bool = await action.call()
	_is_busy = false
	_has_failed = not worked
	rerender()

func _set_deleting(on: bool) -> void:
	_is_deleting = on
	rerender()

# What signing in means, wherever there's a website that says so
static func terms() -> Variant:
	var website := Ui.game.website()
	if not website: return null
	return H.of(RichTextLabel, {
		&"bbcode_enabled": true, &"fit_content": true, &"theme_type_variation": &"MutedText",
		&"text": "By signing in, you agree to our [url=%s/terms]terms[/url] and [url=%s/privacy]privacy policy[/url]. Voice chat is recorded for reports." % [website, website],
	}, null, { &"meta_clicked": func(address: Variant) -> void: OS.shell_open(str(address)) })

# What they can sign in with
static func ways() -> String:
	var connected := UiState.the.connected
	if not connected.get("steam"): return "Discord"
	return "Discord and Steam" if connected.get("discord") else "Steam"

# Whose picture and name it is comes from Discord. Someone who has only connected Steam is called what they are there.
static func name_of() -> String: return UiState.the.person.get("name", "") if UiState.the.person or ways() == "Discord" else Ui.game.steam_name()

# For what only works with an account
static func sign_in_first(why: String) -> Dictionary: return H.column([H.text(why, &"Large"), H.view(SignInBox), terms()], 16)

func render() -> Variant:
	var failed := H.text("That didn't work. Check your connection and try again.", &"Problem") if _has_failed else {}
	if not UiState.the.is_signed_in():
		return H.column([
			H.text("Sign in to save your characters and catches, and to have them on all your devices.", &"Large"),
			H.view(SignInBox),
			H.text(("Of your Steam account, only the ID is saved. " if Ui.game.has_steam() else "") + "Of your Discord account, only the ID, name and picture are saved. Pawfire can't see your email address, your messages or your servers.", &"Muted"),
			terms(),
		], 16)
	var button := func(words: String, kind: StringName, does: Callable) -> Dictionary: return H.button(words, kind, does, { &"is_off": _is_busy, &"size_flags_horizontal": H.FILL, &"least": Vector2(0, 40) })
	if _is_deleting:
		return H.column([
			H.text(delete_question(), &"Large"),
			# Not where the button before was, for those who click twice
			H.grid(2, [button.call("Delete", &"Danger", _run.bind(Ui.game.delete_account)), button.call("Cancel", &"Outline", _set_deleting.bind(false))]),
			failed if failed else null,
		], 16)
	var name := name_of()
	return H.column([
		H.row([
			H.of(PersonPicture, { &"side": 44 }),
			H.column([H.label(name, &"BoldLarge", { &"size_flags_horizontal": H.FILL }) if name else null, H.label("Signed in with " + ways(), &"Muted" if name else &"Large")], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }),
		], 12),
		H.text("Your name, characters and catches are saved, and come with you to all your devices.", &"Large"),
		H.view(ConnectBox) if ConnectBox.lacks() else null,
		H.grid(2, [button.call("Sign out", &"Outline", _run.bind(Ui.game.sign_out)), button.call("Delete account", &"Danger", _set_deleting.bind(true))]),
		failed if failed else null,
	], 16)
